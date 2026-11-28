#!/usr/bin/env ruby
# extract.rb -- split test-unit / minitest files into single-test programs
# that vendor/spinel/tools/rubyspec/run.sh can classify.
#
# Usage: ruby tools/unit_lite/extract.rb SUITE_PRELUDE OUT_DIR TEST_FILE...
#
# Per `def test_*` in a class that holds tests, one program:
#   the unit_lite.rb chunks it names + SUITE_PRELUDE (the suite's requires and
#   its own TestCase helpers, hand-written to compile) + the test file with
#   `require`s dropped, other test classes dropped, and the test's own class
#   cut down to its non-def statements, setup/teardown, the helper methods the
#   kept code reaches (by name, to a fixpoint) and that one test + a runner.
#
# Spinel compiles every method a program defines, so pruning is the point:
# one test that needs eval must not cost its neighbours their measurement.
# A test that omits/pends itself raises UnitLiteSkip and reports fail=1, so
# the CRuby oracle run marks it HARNESS-SKEW and it leaves the score.
Encoding.default_external = Encoding::UTF_8
require "prism"
require "fileutils"

prelude_path, out_dir, *files = ARGV
abort "usage: extract.rb SUITE_PRELUDE OUT_DIR TEST_FILE..." if files.empty?
FileUtils.mkdir_p(out_dir)

LITE = File.read(File.join(__dir__, "unit_lite.rb"))
SUITE = File.read(prelude_path)
TESTCASE_BASES = %w[Test::Unit::TestCase Minitest::Test MiniTest::Test MiniTest::Unit::TestCase].freeze

# unit_lite.rb as [always-kept head, {name => [deps, text]}, tail]
def lite_chunks
  lines = LITE.lines
  head = +""
  chunks = {}
  cur = nil
  body_end = lines.rindex { |l| l.start_with?("end") } # the class's own `end`
  lines.each_with_index do |l, i|
    if i >= body_end
      break
    elsif l =~ /^\s*# @def (\S+)(.*)$/
      cur = $1
      chunks[cur] = [$2.split, +""]
    elsif cur
      chunks[cur][1] << l
    else
      head << l
    end
  end
  [head, chunks, lines[body_end..].join]
end
LITE_HEAD, LITE_CHUNKS, LITE_TAIL = lite_chunks

def lite_for(program)
  want = LITE_CHUNKS.keys.select { |k| program =~ /\b#{Regexp.escape(k)}\b/ }
  loop do
    more = want.flat_map { |k| LITE_CHUNKS[k][0] }.select { |d| LITE_CHUNKS.key?(d) } - want
    break if more.empty?
    want.concat(more)
  end
  LITE_HEAD + LITE_CHUNKS.keys.select { |k| want.include?(k) }.map { |k| LITE_CHUNKS[k][1] }.join + LITE_TAIL
end

def call_names(node, acc = Set.new)
  return acc unless node
  acc << node.name.to_s if node.is_a?(Prism::CallNode)
  acc << node.unescaped if node.is_a?(Prism::SymbolNode) && node.unescaped
  node.compact_child_nodes.each { |c| call_names(c, acc) }
  acc
end

def body_statements(cls)
  b = cls.body
  b = b.statements if b.is_a?(Prism::BeginNode)
  b ? b.body : []
end

# A class-body statement as an item: what it defines, what it names, and the
# text to emit. A def under an `if`/`unless` guard (`def test_x ... end if
# defined?(::BigDecimal)`) is its own item, emitted inside its guard.
Item = Struct.new(:kind, :name, :refs, :text, :offset)

def refs_of(node, acc = Set.new)
  return acc unless node
  case node
  when Prism::CallNode then acc << node.name.to_s
  when Prism::SymbolNode then acc << node.unescaped.to_s
  when Prism::ConstantReadNode then acc << node.name.to_s
  when Prism::ConstantPathNode then acc << node.name.to_s if node.name
  end
  node.compact_child_nodes.each { |c| refs_of(c, acc) }
  acc
end

def guarded_defs(s)
  return nil unless s.is_a?(Prism::IfNode) || s.is_a?(Prism::UnlessNode)
  return nil if s.respond_to?(:subsequent) && s.subsequent
  return nil if s.respond_to?(:else_clause) && s.else_clause
  inner = s.statements&.body || []
  ok = [Prism::DefNode, Prism::ClassNode, Prism::ModuleNode, Prism::ConstantWriteNode]
  return nil if inner.empty? || !inner.all? { |d| ok.any? { |k| d.is_a?(k) } }
  kw = s.is_a?(Prism::IfNode) ? "if" : "unless"
  inner.map { |d| [d, "#{kw} #{s.predicate.slice}"] }
end

def items_of(cls)
  body_statements(cls).flat_map do |s|
    if (g = guarded_defs(s))
      g.map do |d, guard|
        text = "#{guard}\n  #{d.slice}\n  end"
        if d.is_a?(Prism::DefNode) then def_item(d, text, s.location.start_offset)
        else
          nm = d.is_a?(Prism::ConstantWriteNode) ? d.name.to_s : d.constant_path.slice.split("::").last
          Item.new(:const, nm, refs_of(d), text, s.location.start_offset)
        end
      end
    elsif s.is_a?(Prism::DefNode)
      [def_item(s, s.slice, s.location.start_offset)]
    elsif require_call?(s) || s.slice.include?("define_method")
      []
    elsif s.is_a?(Prism::ClassNode) || s.is_a?(Prism::ModuleNode)
      [Item.new(:const, s.constant_path.slice.split("::").last, refs_of(s), s.slice, s.location.start_offset)]
    elsif s.is_a?(Prism::ConstantWriteNode)
      [Item.new(:const, s.name.to_s, refs_of(s), s.slice, s.location.start_offset)]
    else
      [Item.new(:other, nil, refs_of(s), s.slice, s.location.start_offset)]
    end
  end
end

def def_item(d, text, offset)
  n = d.name.to_s
  kind = if d.receiver then :sdef
         elsif n.start_with?("test_") then :test
         elsif %w[setup teardown].include?(n) then :fixed
         else :helper
         end
  Item.new(kind, n, refs_of(d), text, offset)
end

def test_class?(node)
  node.is_a?(Prism::ClassNode) && items_of(node).any? { |i| i.kind == :test }
end

def require_call?(s)
  s.is_a?(Prism::CallNode) && s.receiver.nil? && %i[require require_relative].include?(s.name)
end

def contains?(node, target)
  return true if node.equal?(target)
  return false unless node.is_a?(Prism::ModuleNode) || node.is_a?(Prism::ClassNode)
  body_statements(node).any? { |c| contains?(c, target) }
end

# The program text for one test, a level at a time: the module/class chain
# down to the test's class is always emitted; at each level, other classes,
# modules, constants and defs are kept only when the kept code names them
# (to a fixpoint); other test classes are dropped; anything else is kept.
# `refs` collects the names the kept code uses.
def emit(stmts, target_cls, test_item, refs)
  entries = stmts.reject { |s| require_call?(s) }.map do |s|
    if contains?(s, target_cls) then [:path, s]
    elsif test_class?(s) then [:drop, s]
    elsif s.is_a?(Prism::ClassNode) || s.is_a?(Prism::ModuleNode)
      [:named, s, s.constant_path.slice.split("::").last]
    elsif s.is_a?(Prism::ConstantWriteNode) then [:named, s, s.name.to_s]
    elsif s.is_a?(Prism::DefNode) then [:named, s, s.name.to_s]
    else [:keep, s]
    end
  end
  texts = {}
  entries.each do |kind, s|
    case kind
    when :path
      if s.equal?(target_cls)
        sup = s.superclass&.slice
        refs.merge(refs_of(s.superclass)) if s.superclass
        sup = "UnitLiteTestCase" if sup.nil? || TESTCASE_BASES.include?(sup.delete_prefix("::"))
        body, names = class_body(s, test_item)
        refs.merge(names)
        texts[s] = "class #{s.constant_path.slice} < #{sup}\n#{body}end\n"
      else
        kw = s.is_a?(Prism::ClassNode) ? "class" : "module"
        sup = s.is_a?(Prism::ClassNode) && s.superclass ? " < #{s.superclass.slice}" : ""
        texts[s] = "#{kw} #{s.constant_path.slice}#{sup}\n#{emit(body_statements(s), target_cls, test_item, refs)}end\n"
      end
    when :keep
      refs.merge(refs_of(s))
      texts[s] = "#{s.slice}\n"
    end
  end
  loop do
    add = entries.select { |k, s, n| k == :named && !texts.key?(s) && refs.include?(n) }
    break if add.empty?
    add.each { |_, s, _| texts[s] = "#{s.slice}\n"; refs.merge(refs_of(s)) }
  end
  entries.map { |_, s| texts[s] }.compact.join
end

def class_body(cls, test_item)
  items = items_of(cls)
  keep = items.select { |i| (i.kind == :test && i.name == test_item.name && i.offset == test_item.offset) || i.kind == :fixed || i.kind == :other }
  names = Set.new
  keep.each { |i| names.merge(i.refs) }
  pool = items.select { |i| %i[helper sdef const].include?(i.kind) }
  loop do
    add = pool.select { |i| !keep.include?(i) && names.include?(i.name) }
    break if add.empty?
    add.each { |i| keep << i; names.merge(i.refs) }
  end
  [keep.sort_by(&:offset).map { |i| "  #{i.text}\n" }.join, names]
end

count = 0
files.each do |file|
  res = Prism.parse_file(file)
  unless res.success?
    warn "unit_lite: parse errors in #{file}, skipped"
    next
  end
  top = res.value.statements.body
  base = File.basename(file, ".rb")
  # every test class at any module depth, with its constant path
  walk = lambda do |stmts, path, &blk|
    stmts.each do |s|
      case s
      when Prism::ModuleNode then walk.call(body_statements(s), path + [s.constant_path.slice], &blk)
      when Prism::ClassNode then blk.call(s, path) if test_class?(s)
      end
    end
  end
  walk.call(top, []) do |cls, path|
    full = (path + [cls.constant_path.slice]).join("::")
    items_of(cls).each do |d|
      next unless d.kind == :test
      prog = emit(top, cls, d, Set.new)
      runner = <<~RUBY
        __t = #{full}.new
        begin
          __t.setup
          __t.#{d.name}
        rescue UnitLiteSkip => e
          $spec_fail += 1
          puts "UNIT-SKIP: \#{e.message}"
        ensure
          __t.teardown
        end
        puts "MSPEC-DONE pass=\#{$spec_pass} fail=\#{$spec_fail}"
      RUBY
      body = "# from #{file}: #{full}##{d.name}\n#{SUITE}\n#{prog}\n#{runner}"
      name = "#{base}__#{d.name.to_s.gsub(/[^A-Za-z0-9_]/) { |c| format("_%02x", c.ord) }}"
      File.write(File.join(out_dir, "#{name}.rb"), lite_for(body) + "\n" + body)
      count += 1
    end
  end
end
puts "unit_lite: #{count} test programs in #{out_dir}"
