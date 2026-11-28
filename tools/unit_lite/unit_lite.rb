# unit_lite.rb -- a spinel-compilable subset of test-unit / minitest.
#
# tools/unit_lite/extract.rb prepends the parts of this file a test names to
# each extracted single-test program. Each `# @def name dep...` line opens a
# chunk; a chunk is kept when its name occurs in the program (or a kept chunk
# lists it as a dependency), because spinel compiles every method a program
# defines and one uncompilable, unused assertion would reject them all.
# Chunks before the first `# @def` are always kept.
#
# Contract with vendor/spinel/tools/rubyspec/run.sh: the program's last line
# is `MSPEC-DONE pass=N fail=M`; a failed assertion prints one MSPEC-FAIL line
# and counts, it does not stop the test (as test-unit would) -- the score is
# per test, and fail=0 is all that counts.

$spec_pass = 0
$spec_fail = 0

class UnitLiteSkip < StandardError
end

module UnitLite
  def self.report(ok, msg)
    if ok
      $spec_pass += 1
    else
      $spec_fail += 1
      puts "MSPEC-FAIL: #{msg}"
    end
    ok
  end
end

class UnitLiteTestCase
  def setup
  end

  def teardown
  end

  # @def assert
  def assert(v, msg = nil)
    UnitLite.report(v ? true : false, msg || "expected truthy, got #{v.inspect}")
  end

  # @def assert_true
  def assert_true(v, msg = nil)
    UnitLite.report(v == true, msg || "expected true, got #{v.inspect}")
  end

  # @def assert_false
  def assert_false(v, msg = nil)
    UnitLite.report(v == false, msg || "expected false, got #{v.inspect}")
  end

  # @def refute
  def refute(v, msg = nil)
    UnitLite.report(v ? false : true, msg || "expected falsy, got #{v.inspect}")
  end

  # @def assert_not
  def assert_not(v, msg = nil)
    UnitLite.report(v ? false : true, msg || "expected falsy, got #{v.inspect}")
  end

  # @def assert_equal
  def assert_equal(exp, act, msg = nil)
    UnitLite.report(exp == act, "expected #{exp.inspect}, got #{act.inspect}#{msg ? " (#{msg})" : ""}")
  end

  # @def assert_not_equal
  def assert_not_equal(exp, act, msg = nil)
    UnitLite.report(exp != act, "expected not #{exp.inspect}#{msg ? " (#{msg})" : ""}")
  end

  # @def refute_equal
  def refute_equal(exp, act, msg = nil)
    UnitLite.report(exp != act, "expected not #{exp.inspect}#{msg ? " (#{msg})" : ""}")
  end

  # @def assert_nil
  def assert_nil(v, msg = nil)
    UnitLite.report(v.nil?, msg || "expected nil, got #{v.inspect}")
  end

  # @def assert_not_nil
  def assert_not_nil(v, msg = nil)
    UnitLite.report(!v.nil?, msg || "expected non-nil")
  end

  # @def refute_nil
  def refute_nil(v, msg = nil)
    UnitLite.report(!v.nil?, msg || "expected non-nil")
  end

  # @def assert_same
  def assert_same(exp, act, msg = nil)
    UnitLite.report(exp.equal?(act), msg || "expected the same object as #{exp.inspect}, got #{act.inspect}")
  end

  # @def assert_not_same
  def assert_not_same(exp, act, msg = nil)
    UnitLite.report(!exp.equal?(act), msg || "expected a different object than #{exp.inspect}")
  end

  # @def refute_same
  def refute_same(exp, act, msg = nil)
    UnitLite.report(!exp.equal?(act), msg || "expected a different object than #{exp.inspect}")
  end

  # @def assert_kind_of
  def assert_kind_of(cls, v, msg = nil)
    UnitLite.report(v.is_a?(cls), msg || "expected a kind of #{cls}, got #{v.class}")
  end

  # @def assert_instance_of
  def assert_instance_of(cls, v, msg = nil)
    UnitLite.report(v.instance_of?(cls), msg || "expected an instance of #{cls}, got #{v.class}")
  end

  # @def assert_match
  def assert_match(pat, str, msg = nil)
    re = pat.is_a?(Regexp) ? pat : Regexp.new(Regexp.escape(pat.to_s))
    UnitLite.report(!(re =~ str).nil?, msg || "expected #{str.inspect} to match #{pat.inspect}")
  end

  # @def assert_no_match
  def assert_no_match(pat, str, msg = nil)
    re = pat.is_a?(Regexp) ? pat : Regexp.new(Regexp.escape(pat.to_s))
    UnitLite.report((re =~ str).nil?, msg || "expected #{str.inspect} not to match #{pat.inspect}")
  end

  # @def assert_not_match
  def assert_not_match(pat, str, msg = nil)
    re = pat.is_a?(Regexp) ? pat : Regexp.new(Regexp.escape(pat.to_s))
    UnitLite.report((re =~ str).nil?, msg || "expected #{str.inspect} not to match #{pat.inspect}")
  end

  # @def refute_match
  def refute_match(pat, str, msg = nil)
    re = pat.is_a?(Regexp) ? pat : Regexp.new(Regexp.escape(pat.to_s))
    UnitLite.report((re =~ str).nil?, msg || "expected #{str.inspect} not to match #{pat.inspect}")
  end

  # @def assert_empty
  def assert_empty(v, msg = nil)
    UnitLite.report(v.empty?, msg || "expected #{v.inspect} to be empty")
  end

  # @def assert_not_empty
  def assert_not_empty(v, msg = nil)
    UnitLite.report(!v.empty?, msg || "expected #{v.inspect} not to be empty")
  end

  # @def assert_include
  def assert_include(coll, v, msg = nil)
    UnitLite.report(coll.include?(v), msg || "expected #{coll.inspect} to include #{v.inspect}")
  end

  # @def assert_includes
  def assert_includes(coll, v, msg = nil)
    UnitLite.report(coll.include?(v), msg || "expected #{coll.inspect} to include #{v.inspect}")
  end

  # @def assert_not_include
  def assert_not_include(coll, v, msg = nil)
    UnitLite.report(!coll.include?(v), msg || "expected #{coll.inspect} not to include #{v.inspect}")
  end

  # @def refute_includes
  def refute_includes(coll, v, msg = nil)
    UnitLite.report(!coll.include?(v), msg || "expected #{coll.inspect} not to include #{v.inspect}")
  end

  # @def assert_in_delta
  def assert_in_delta(exp, act, delta = 0.001, msg = nil)
    UnitLite.report((exp - act).abs <= delta, msg || "expected #{act.inspect} within #{delta} of #{exp.inspect}")
  end

  # @def assert_predicate
  def assert_predicate(v, pred, msg = nil)
    UnitLite.report(v.public_send(pred) ? true : false, msg || "expected #{v.inspect}.#{pred}")
  end

  # @def refute_predicate
  def refute_predicate(v, pred, msg = nil)
    UnitLite.report(v.public_send(pred) ? false : true, msg || "expected not #{v.inspect}.#{pred}")
  end

  # @def assert_not_predicate
  def assert_not_predicate(v, pred, msg = nil)
    UnitLite.report(v.public_send(pred) ? false : true, msg || "expected not #{v.inspect}.#{pred}")
  end

  # @def assert_respond_to
  def assert_respond_to(v, m, msg = nil)
    UnitLite.report(v.respond_to?(m), msg || "expected #{v.inspect} to respond to #{m}")
  end

  # @def assert_operator
  def assert_operator(a, op, b, msg = nil)
    UnitLite.report(a.public_send(op, b) ? true : false, msg || "expected #{a.inspect} #{op} #{b.inspect}")
  end

  # @def assert_raise UnitLiteSkip
  def assert_raise(*klasses)
    begin
      yield
    rescue UnitLiteSkip => e
      raise e
    rescue Exception => e
      ok = klasses.empty?
      klasses.each { |k| ok = true if k.is_a?(Module) && e.is_a?(k) }
      UnitLite.report(ok, "expected #{klasses.inspect} to be raised, got #{e.class}: #{e.message}")
      return e
    end
    UnitLite.report(false, "expected #{klasses.inspect} to be raised, nothing was")
    nil
  end

  # @def assert_raises UnitLiteSkip
  def assert_raises(*klasses)
    begin
      yield
    rescue UnitLiteSkip => e
      raise e
    rescue Exception => e
      ok = klasses.empty?
      klasses.each { |k| ok = true if k.is_a?(Module) && e.is_a?(k) }
      UnitLite.report(ok, "expected #{klasses.inspect} to be raised, got #{e.class}: #{e.message}")
      return e
    end
    UnitLite.report(false, "expected #{klasses.inspect} to be raised, nothing was")
    nil
  end

  # @def assert_raise_with_message UnitLiteSkip
  def assert_raise_with_message(klass, msg_pat, msg = nil)
    begin
      yield
    rescue UnitLiteSkip => e
      raise e
    rescue Exception => e
      ok = e.is_a?(klass)
      ok &&= msg_pat.is_a?(Regexp) ? !(msg_pat =~ e.message).nil? : e.message == msg_pat
      UnitLite.report(ok, "expected #{klass} with #{msg_pat.inspect}, got #{e.class}: #{e.message}")
      return e
    end
    UnitLite.report(false, "expected #{klass} to be raised, nothing was")
    nil
  end

  # @def assert_nothing_raised
  def assert_nothing_raised(*args)
    yield
    UnitLite.report(true, "")
  end

  # @def flunk
  def flunk(msg = "flunked")
    UnitLite.report(false, msg)
  end

  # @def omit UnitLiteSkip
  def omit(msg = "omitted")
    raise UnitLiteSkip, msg.to_s
  end

  # @def omit_if UnitLiteSkip
  def omit_if(cond, msg = "omitted")
    raise UnitLiteSkip, msg.to_s if cond
  end

  # @def omit_unless UnitLiteSkip
  def omit_unless(cond, msg = "omitted")
    raise UnitLiteSkip, msg.to_s unless cond
  end

  # @def pend UnitLiteSkip
  def pend(msg = "pending")
    raise UnitLiteSkip, msg.to_s
  end

  # @def skip UnitLiteSkip
  def skip(msg = "skipped")
    raise UnitLiteSkip, msg.to_s
  end
end
