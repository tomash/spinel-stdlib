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

n_files = n_calls = 0
n_preds = 0
Dir[File.join(out_dir, "**", "*_spec.rb")].sort.each do |path|
  src = File.read(path, encoding: "UTF-8")
  next unless src.include?("it_behaves_like") || src.include?("shared: true")
  shared = shared_describes(path)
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
puts "expand_shared: #{n_calls} it_behaves_like in #{n_files} files, #{n_preds} chained predicates rewritten"
