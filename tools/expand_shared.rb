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
# predicates (`x.should.eos?`) are rewritten too (rewrite_predicates), and so
# are the blocks extract.rb does not track (rewrite_blocks): a loop around
# examples is unrolled.
require "prism"
require "fileutils"
require "pathname"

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

# extract.rb reads a spec line by line and knows the blocks of describe, the
# version and platform guards, before/after and `it "..." do`. What it does
# not know it drops, with these results, all of them harness skew:
#
# - a loop around examples lost its variable, and its `end` closed the
#   describe around it. A loop over an Array written out (or a local holding
#   one), and socket's each_ip_protocol, becomes one describe for each
#   element, with the element in the variable's place. A loop over values only
#   the run time knows becomes a describe, which keeps the blocks paired.
# - so did the `end` of any other wrapper (with_feature, as_user). It becomes
#   a describe: CRuby, run first, tells whether this machine has the feature.
#   A version_is that does not hold goes, with its examples.
# - a platform_is in an example, a helper or a guard's condition was a
#   NoMethodError. It is answered here, for Linux.
# - a `require` that is not at the start of a line was dropped. In an example
#   it is put in parentheses, which libspec.sh takes off again; one around the
#   examples goes to the top of the file, as does a fixture a shared file loads.
# - a before or after stopped at the first `end` inside it. Those become
#   `end;`, which extract.rb does not take for the block's own.
# - an example's own rescue or ensure was left without a block. Its body is
#   put in a begin.
IP_PROTOCOLS = [%w[Socket::AF_INET '127.0.0.1' 'AF_INET'], %w[Socket::AF_INET6 '::1' 'AF_INET6']].freeze
ATOMS = [Prism::SymbolNode, Prism::StringNode, Prism::IntegerNode, Prism::FloatNode, Prism::ConstantReadNode,
         Prism::ConstantPathNode, Prism::TrueNode, Prism::FalseNode, Prism::NilNode].freeze

def bare_call?(node, *names) = node.is_a?(Prism::CallNode) && node.receiver.nil? && names.include?(node.name)

def any_node?(node, &blk) = !node.nil? && (blk.call(node) || node.compact_child_nodes.any? { |c| any_node?(c, &blk) })

def apply_edits(src, edits)
  out = src.b
  edits.sort_by { |s, _, _| -s }.each { |s, e, t| out[s...e] = t.b }
  out.force_encoding(Encoding::UTF_8)
end

# an element as source to read in the variable's place
def element_source(node)
  return node.unescaped.dump if node.is_a?(Prism::StringNode)
  return node.unescaped.to_sym.inspect if node.is_a?(Prism::SymbolNode)
  ATOMS.include?(node.class) ? node.slice : "(#{node.slice})"
end

# the values each pass of the loop gives its `n` parameters, or nil when the
# source does not tell
def loop_rows(call, n, arrays)
  return IP_PROTOCOLS.map { |row| row.first(n) } if call.name == :each_ip_protocol && n <= 3
  return nil unless call.name == :each && call.arguments.nil?
  list = call.receiver
  list = arrays[list.name] if list.is_a?(Prism::LocalVariableReadNode)
  return nil unless list.is_a?(Prism::ArrayNode) && list.elements.none? { |e| e.is_a?(Prism::SplatNode) }
  return list.elements.map { |e| [element_source(e)] } if n == 1
  return nil unless list.elements.all? { |e| e.is_a?(Prism::ArrayNode) && e.elements.size >= n }
  list.elements.map { |e| e.elements.first(n).map { |x| element_source(x) } }
end

# the block's body with each parameter read replaced, or nil when a name is
# written or taken by a block inside, whose reads are not the loop's
def substitute(src, body, names, row)
  taken = any_node?(body) do |x|
    (x.is_a?(Prism::RequiredParameterNode) || x.class.name.match?(/LocalVariable\w*(Write|Target)Node/)) && names.include?(x.name)
  end
  return nil if taken
  base = body.location.start_offset
  edits = []
  walk = lambda do |x|
    if x.is_a?(Prism::EmbeddedStatementsNode) && x.statements&.body&.size == 1
      only = x.statements.body[0]
      i = only.is_a?(Prism::LocalVariableReadNode) ? names.index(only.name) : nil
      text = i && row[i][/\A[:"']?([\w:. ]+)["']?\z/, 1]
      if text
        edits << [x.location.start_offset - base, x.location.end_offset - base, text]
        next
      end
    end
    if x.is_a?(Prism::LocalVariableReadNode) && (i = names.index(x.name))
      edits << [x.location.start_offset - base, x.location.end_offset - base, row[i]]
    end
    x.compact_child_nodes.each { |c| walk.call(c) }
  end
  walk.call(body)
  apply_edits(src.byteslice(base...body.location.end_offset), edits)
end

TRACKED = %i[describe context ruby_version_is ruby_bug platform_is platform_is_not guard guard_not it before after].freeze

# platform_is's answer on Linux, or nil when it asks for more than names
def platform_answer(node)
  args = node.arguments&.arguments
  return nil unless args&.all? { |a| a.is_a?(Prism::SymbolNode) }
  args.any? { |a| a.unescaped == "linux" } == (node.name == :platform_is)
end

# every platform_is but the ones around examples, which extract.rb reads
def rewrite_platforms(src)
  edits = []
  walk = lambda do |node, in_code|
    if bare_call?(node, :platform_is, :platform_is_not) && !(answer = platform_answer(node)).nil?
      if node.block.nil?
        edits << [node.location.start_offset, node.location.end_offset, answer.to_s]
      elsif node.block.is_a?(Prism::BlockNode) && !any_node?(node.block.body) { |x| bare_call?(x, :it, :describe, :context, :before, :after, :it_behaves_like) }
        if in_code
          edits << [node.location.start_offset, node.block.opening_loc.end_offset, "if #{answer}\n"]
        else
          # extract.rb drops an `end` out here: the body stands alone, or goes
          edits << [node.location.start_offset, node.location.end_offset, answer ? node.block.body&.slice.to_s : ""]
          next
        end
      end
    end
    inside = in_code || bare_call?(node, :it, :before, :after) || node.is_a?(Prism::DefNode)
    node.compact_child_nodes.each { |c| walk.call(c, inside) }
  end
  walk.call(Prism.parse(src).value, false)
  [apply_edits(src, edits), edits.size]
end

def version_active?(node, arg = node.arguments&.arguments&.first, version = RUBY_VERSION)
  return true unless arg
  lo, hi = arg.is_a?(Prism::RangeNode) ? [arg.left, arg.right] : [arg, nil]
  now = Gem::Version.new(version)
  text = ->(x) { x.is_a?(Prism::StringNode) && !x.unescaped.empty? ? Gem::Version.new(x.unescaped) : nil }
  return false if text.(lo) && now < text.(lo)
  return true unless text.(hi)
  arg.exclude_end? ? now < text.(hi) : now <= text.(hi)
end

# version_is(StringScanner::Version, "3.1.1"), asked of the Ruby this runs on,
# which is the reference one; true when it cannot tell
def library_version_active?(node, src)
  subject, range = node.arguments&.arguments
  return true unless subject && range
  src.scan(/^\s*require ["']([^"']+)["']/).flatten.each { |lib| require lib }
  version_active?(node, range, Object.const_get(subject.slice))
rescue NameError, LoadError
  true
end

# extract.rb prunes a fixture to what an example names, and takes a heredoc's
# lines for code. Each becomes a plain String.
def rewrite_heredocs(src)
  edits = []
  walk = lambda do |node|
    if (node.is_a?(Prism::StringNode) || node.is_a?(Prism::InterpolatedStringNode)) && node.opening_loc&.slice&.start_with?("<<")
      parts = node.is_a?(Prism::StringNode) ? [node] : node.parts
      if parts.all?(Prism::StringNode)
        from = node.is_a?(Prism::StringNode) ? node.content_loc.start_offset : (parts.first&.location || node.closing_loc).start_offset
        from = src.b.rindex("\n", from - 1) + 1
        edits << [node.opening_loc.start_offset, node.opening_loc.end_offset, parts.map(&:unescaped).join.dump]
        edits << [from, node.closing_loc.end_offset, ""]
      end
      next
    end
    node.compact_child_nodes.each { |c| walk.call(c) }
  end
  walk.call(Prism.parse(src).value)
  [apply_edits(src, edits), edits.size]
end

# the requires that are not at the start of a line: [src, lines for the top]
def rewrite_requires(src)
  edits = []
  top = []
  walk = lambda do |node, in_example|
    next if bare_call?(node, :ruby_version_is) && !version_active?(node)
    next if bare_call?(node, :platform_is, :platform_is_not) && platform_answer(node) == false
    if bare_call?(node, :require) && node.location.start_column.positive? && node.arguments&.arguments&.first.is_a?(Prism::StringNode)
      if in_example
        edits << [node.location.start_offset, node.location.end_offset, "(#{node.slice})"]
      else
        top << "(#{node.slice})"
      end
    elsif bare_call?(node, :require_relative) && node.location.start_column.positive? && node.slice.include?("fixtures/")
      top << node.slice
    end
    inside = in_example || bare_call?(node, :it, :before, :after) || node.is_a?(Prism::DefNode)
    node.compact_child_nodes.each { |c| walk.call(c, inside) }
  end
  walk.call(Prism.parse(src).value, false)
  [apply_edits(src, edits), top]
end

# the fixtures the shared files a spec loads require, from the spec's own dir
def shared_fixtures(path, from = File.dirname(path), seen = {})
  return [] if seen[path] || !File.file?(path)
  seen[path] = true
  File.read(path).scan(/^require_relative\s+["']([^"']+)["']/).flatten.flat_map do |rel|
    target = File.expand_path(rel.delete_suffix(".rb") + ".rb", File.dirname(path))
    next shared_fixtures(target, from, seen) if rel.include?("shared/")
    next [] unless rel.include?("fixtures/") && seen.size > 1 && File.file?(target)
    ["require_relative '#{Pathname.new(target).relative_path_from(from).to_s.delete_suffix(".rb")}'"]
  end
end

# the outermost loops and wrappers around examples, once
def rewrite_wrappers(src)
  edits = []
  arrays = {}
  walk = lambda do |node|
    next if bare_call?(node, :it, :before, :after)
    arrays[node.name] = node.value if node.is_a?(Prism::LocalVariableWriteNode)
    if node.is_a?(Prism::CallNode) && node.block.is_a?(Prism::BlockNode) && node.block.body &&
       (node.receiver || !TRACKED.include?(node.name)) && any_node?(node.block.body) { |x| bare_call?(x, :it) }
      if bare_call?(node, :version_is) && !library_version_active?(node, src)
        edits << [node.location.start_offset, node.location.end_offset, ""]
        next
      end
      body = node.block.body
      params = node.block.parameters
      params = params.parameters if params.is_a?(Prism::BlockParametersNode)
      names = params.respond_to?(:requireds) ? params.requireds.map { |x| x.respond_to?(:name) ? x.name : nil } : []
      rows = names.empty? || names.include?(nil) ? nil : loop_rows(node, names.size, arrays)
      bodies = rows&.map { |row| substitute(src, body, names, row) }
      if bodies && bodies.none?(&:nil?)
        text = rows.zip(bodies).map { |row, b| "describe #{"with #{row.join(", ")}".delete("\"'").dump} do\n#{b}\nend" }.join("\n")
      else
        text = "describe #{node.name.to_s.dump} do\n#{src.byteslice(body.location.start_offset...body.location.end_offset)}\nend"
      end
      edits << [node.location.start_offset, node.location.end_offset, text]
      next
    end
    node.compact_child_nodes.each { |c| walk.call(c) }
  end
  walk.call(Prism.parse(src).value)
  edits.empty? ? nil : [apply_edits(src, edits), edits.size]
end

def rewrite_blocks(src)
  src, n = rewrite_platforms(src)
  while (res = rewrite_wrappers(src))
    src = res[0]
    n += res[1]
  end
  edits = []
  walk = lambda do |node|
    if bare_call?(node, :before, :after) && node.block.is_a?(Prism::BlockNode)
      first = node.block.location.start_line
      last = node.block.location.end_line
      at = 0
      src.each_line.with_index(1) do |l, ln|
        edits << [at, at + l.bytesize, l.sub("end", "end;")] if ln > first && ln < last && l.strip == "end"
        at += l.bytesize
      end
      next
    end
    if bare_call?(node, :it) && node.block.is_a?(Prism::BlockNode) && node.block.body.is_a?(Prism::BeginNode)
      open = node.block.opening_loc.end_offset
      close = node.block.closing_loc.start_offset
      edits << [open, open, "\nbegin"] << [close, close, "end\n"]
      next
    end
    node.compact_child_nodes.each { |c| walk.call(c) }
  end
  walk.call(Prism.parse(src).value)
  [apply_edits(src, edits), n + edits.size]
end

n_files = n_calls = n_blocks = 0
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
Dir[File.join(out_dir, "**", "*_spec.rb")].sort.each do |path|
  src = File.read(path, encoding: "UTF-8")
  next unless Prism.parse(src).success?
  out, n = rewrite_blocks(src)
  # mspec's block_caller, whose method tools/mspec_block_caller.rb has
  out = out.gsub(/^(\s*)(->.*)\.should block_caller\s*$/) { n += 1; "#{$1}blocks_caller?(#{$2}).should == true\n" }
  out, top = rewrite_requires(out)
  top = (top + shared_fixtures(path)).uniq.reject { |l| out.match?(/^#{Regexp.escape(l).gsub(/['"]/, "['\"]")}\s*$/) }
  out = "#{top.join("\n")}\n#{out}" unless top.empty?
  next if out == src
  res = Prism.parse(out)
  unless res.success?
    warn "expand_shared: #{path}: blocks left as they were: #{res.errors.first.message}"
    next
  end
  File.write(path, out)
  n_blocks += n
end
Dir[File.join(out_dir, "**", "fixtures", "**", "*.rb")].sort.each do |path|
  src = File.read(path, encoding: "UTF-8")
  next unless src.match?(/platform_is|<<[~-]?["'A-Z]/) && Prism.parse(src).success?
  out, n = rewrite_platforms(src)
  out, m = rewrite_heredocs(out)
  File.write(path, out) if (n + m).positive? && Prism.parse(out).success?
end
puts "expand_shared: #{n_calls} it_behaves_like in #{n_files} files, #{n_preds} chained predicates rewritten, #{n_fixreqs} plain require_relative files inlined as fixtures, #{n_blocks} blocks rewritten"
