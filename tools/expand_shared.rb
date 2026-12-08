#!/usr/bin/env ruby
# expand_shared.rb -- inline ruby/spec's shared examples before extraction.
#
# Usage: ruby tools/expand_shared.rb SPEC_DIR OUT_DIR
#
# spinel's tools/rubyspec/extract.rb has no notion of shared examples: an
# `it_behaves_like :name, :meth, obj` line sits outside every `it` and is
# dropped, the `describe :name, shared: true` bodies live in shared/*.rb
# files that are not *_spec.rb, and an inline shared describe is extracted
# with @method and @object unset (so CRuby fails it: harness skew). Most of
# a library's surface is specified that way (library/stringio: read, gets,
# write, each... are all shared).
#
# This copies SPEC_DIR to OUT_DIR with each *_spec.rb rewritten: every
# `it_behaves_like :name[, meth[, obj]]` becomes
#
#   describe "<name>" do
#     before :each do
#       @method = meth
#       @object = obj
#     end
#     <the shared describe's body, @method replaced by meth>
#   end
#
# at the indentation it had (the extractor tracks structure by indent), as
# mspec's it_behaves_like does (it sets @method/@object in a before :all).
# The shared describe is found in the spec file or a file it
# require_relative's (shared/*.rb, ../shared/*.rb), and nested
# it_behaves_like inside a shared body expand too (depth 4). Inline shared
# describes are then removed from the spec file. `@method` is substituted
# with the literal so `obj.send(@method, ...)` is a literal send. Chained
# predicates (`x.should.eos?`) are rewritten too (rewrite_predicates).
require "prism"
require "fileutils"

src_dir, out_dir = ARGV
abort "usage: expand_shared.rb SPEC_DIR OUT_DIR" unless src_dir && out_dir
src_dir = File.expand_path(src_dir)
out_dir = File.expand_path(out_dir)
FileUtils.rm_rf(out_dir)
FileUtils.mkdir_p(File.dirname(out_dir))
FileUtils.cp_r(src_dir, out_dir)

def shared_describes(path, seen = {})
  return {} if seen[path] || !File.file?(path)
  seen[path] = true
  src = File.read(path)
  res = Prism.parse(src)
  found = {}
  walk = lambda do |node|
    return unless node
    if node.is_a?(Prism::CallNode) && node.receiver.nil? && node.name == :describe && node.block &&
       node.arguments && node.arguments.arguments.first.is_a?(Prism::SymbolNode) &&
       node.arguments.arguments.any? { |a| a.is_a?(Prism::KeywordHashNode) && a.slice.match?(/shared:\s*true/) }
      name = node.arguments.arguments.first.unescaped
      body = node.block.body
      found[name] = body ? src.byteslice(body.location.start_offset...body.location.end_offset) : ""
      found[name] = (" " * body.location.start_column) + found[name] if body
    end
    if node.is_a?(Prism::CallNode) && node.receiver.nil? && node.name == :require_relative &&
       node.arguments&.arguments&.first.is_a?(Prism::StringNode)
      rel = node.arguments.arguments.first.unescaped
      rel += ".rb" unless rel.end_with?(".rb")
      found = shared_describes(File.expand_path(rel, File.dirname(path)), seen).merge(found)
    end
    node.compact_child_nodes.each { |c| walk.call(c) }
  end
  walk.call(res.value)
  found
end

def reindent(text, indent)
  lines = text.lines
  min = lines.reject { |l| l.strip.empty? }.map { |l| l[/\A */].size }.min || 0
  lines.map { |l| l.strip.empty? ? "\n" : (" " * indent) + l[min..] }.join.chomp + "\n"
end

# expand it_behaves_like calls in `src` (a whole file, or a shared body)
def expand(src, shared, depth)
  return src if depth > 4
  res = Prism.parse(src)
  edits = []
  walk = lambda do |node|
    return unless node
    if node.is_a?(Prism::CallNode) && node.receiver.nil? && node.name == :it_behaves_like && node.arguments
      args = node.arguments.arguments
      name = args[0].is_a?(Prism::SymbolNode) ? args[0].unescaped : nil
      if name && shared.key?(name)
        meth = args[1]&.slice
        obj = args[2]&.slice
        ind = node.location.start_column
        body = shared[name]
        body = body.gsub(/@method\b(?!\s*=[^=])/, meth) if meth
        body = expand(body, shared, depth + 1)
        out = +"describe #{name.dump} do\n"
        if meth || obj
          out << (" " * (ind + 2)) << "before :each do\n"
          out << (" " * (ind + 4)) << "@method = #{meth}\n" if meth
          out << (" " * (ind + 4)) << "@object = #{obj}\n" if obj
          out << (" " * (ind + 2)) << "end\n"
        end
        out << reindent(body, ind + 2)
        out << (" " * ind) << "end"
        edits << [node.location.start_offset, node.location.end_offset, out]
        return
      end
    end
    # inline shared describes leave the file: their examples run where used
    if depth.zero? && node.is_a?(Prism::CallNode) && node.receiver.nil? && node.name == :describe &&
       node.arguments&.arguments&.first.is_a?(Prism::SymbolNode) && node.block
      edits << [node.location.start_offset, node.location.end_offset, "# (shared describe :#{node.arguments.arguments.first.unescaped} inlined where used)"]
      return
    end
    node.compact_child_nodes.each { |c| walk.call(c) }
  end
  walk.call(res.value)
  out = src.b
  edits.sort_by { |s, _, _| -s }.each { |s, e, t| out[s...e] = t.b }
  out.force_encoding(Encoding::UTF_8)
end

# `x.should.pred?(args)` -> `(!!(x.pred?(args))).should == true` (should_not: false).
# mspec_lite answers a fixed list of chained predicates (it can't have a
# method_missing spinel compiles), so `@s.should.eos?` was a NoMethodError
# under CRuby too and the example harness skew. mspec passes on a truthy
# answer, hence the `!!`. Single-line forms only.
PRED_RE = /^(\s*)(\S.*?)\.should(_not)?\.([a-z_][a-z0-9_]*\?)(\(.*\))?\s*$/
def rewrite_predicates(src)
  n = 0
  out = src.lines.map do |l|
    m = PRED_RE.match(l)
    next l unless m && !m[2].start_with?("#") && !m[2].include?(".should")
    n += 1
    "#{m[1]}(!!(#{m[2]}.#{m[4]}#{m[5]})).should == #{m[3] ? "false" : "true"}\n"
  end.join
  [out, n]
end

# the SPEC_DIR file OUT_DIR's path is a copy of: a require_relative that
# leaves the library's dir (library/digest/md5/file_spec.rb loads
# core/file/shared/read) resolves only from there
def src_path(path, src_dir, out_dir) = File.join(src_dir, path.delete_prefix(out_dir))

# A top-level `require_relative 'shared/constants'` (library/digest's
# per-algorithm constants) names a file of plain definitions, no shared
# describe in it. extract.rb inlines only fixtures/ files and drops other
# require_relative lines, so every example naming a constant there was a
# NameError under CRuby too (harness skew). Such a file is copied under the
# spec's fixtures/ and the require pointed at the copy. A file that loads
# others relatively is left alone (the copy's paths would move).
def fixture_requires(src, path, src_dir, out_dir)
  n = 0
  out = src.gsub(/^require_relative\s+(["'])([^"']+)\1[ \t]*$/) do
    whole, rel = $&, $2
    next whole if rel.include?("fixtures/") || rel.include?("spec_helper")
    target = File.expand_path(rel.delete_suffix(".rb") + ".rb", File.dirname(src_path(path, src_dir, out_dir)))
    next whole unless File.file?(target)
    text = File.binread(target)
    next whole if text.match?(/^\s*(describe|it|context|it_behaves_like|require_relative)\b/)
    # inlined, the file's `# encoding: binary` is lost and its "\324\035"
    # constants turn UTF-8; `.b` keeps each such literal what it was
    if text.match?(/\A#.*coding[:=]\s*(binary|ascii-8bit)\b/in)
      text = text.gsub(/^(\s*[A-Z]\w*\s*=\s*"(?:\\.|[^"\\])*")[ \t]*$/n, '\1.b')
    end
    name = "inlined_" + rel.delete_suffix(".rb").gsub(/[^A-Za-z0-9]+/, "_") + ".rb"
    dir = File.join(File.dirname(path), "fixtures")
    FileUtils.mkdir_p(dir)
    File.binwrite(File.join(dir, name), text)
    n += 1
    "require_relative 'fixtures/#{name.delete_suffix(".rb")}'"
  end
  [out, n]
end

n_files = n_calls = 0
n_preds = n_fixreqs = 0
Dir[File.join(out_dir, "**", "*_spec.rb")].sort.each do |path|
  src = File.read(path, encoding: "UTF-8")
  out, n = fixture_requires(src, path, src_dir, out_dir)
  next if n.zero?
  File.write(path, out)
  n_fixreqs += n
end
Dir[File.join(out_dir, "**", "*_spec.rb")].sort.each do |path|
  src = File.read(path, encoding: "UTF-8")
  next unless src.include?("it_behaves_like") || src.include?("shared: true")
  shared = shared_describes(path).merge(shared_describes(src_path(path, src_dir, out_dir))) { |_, mine, _| mine }
  next if shared.empty?
  calls = src.scan(/^\s*it_behaves_like\b/).size
  File.write(path, expand(src, shared, 0))
  n_files += 1
  n_calls += calls
end
Dir[File.join(out_dir, "**", "*_spec.rb")].sort.each do |path|
  src = File.read(path, encoding: "UTF-8")
  out, n = rewrite_predicates(src)
  next if n.zero?
  File.write(path, out)
  n_preds += n
end
puts "expand_shared: #{n_calls} it_behaves_like in #{n_files} files, #{n_preds} chained predicates rewritten, #{n_fixreqs} plain require_relative files inlined as fixtures"
