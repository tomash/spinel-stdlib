# Upstream issues found while porting

Compiler bugs and gaps hit on the way, each with the smallest repro found.
Spinel `862f66d19` (2026-11-28) unless noted. None filed yet.

## 1. A raising base-class stub + an Integer override → C that doesn't compile

```ruby
class Base
  def initialize(ubound = nil) = @ubound = ubound
  def succ
    raise NotImplementedError, "need to define `succ'"
  end
  def each
    if @ubound
      loop do
        prime = succ
        break if prime > @ubound
        yield prime
      end
    else
      loop { yield succ }
    end
  end
end
class Gen < Base
  def initialize
    @n = 1
    super
  end
  def succ = @n += 1
end
r = []
Gen.new.each { |x| r << x; break if x >= 5 }
p r   # CRuby: [2, 3, 4, 5]
```

```
vd.rb:11: error: incompatible types when assigning to type 'sp_oint' from type 'sp_int'
```

`Base#succ` only raises, so it is typed nil; the union with `Gen#succ`'s
Integer is `sp_oint` (optional int), and the subclass arm's `sp_int` is
assigned without `sp_oint_of(...)`. In prime.rb's full context the same
shape compiled but segfaulted in `sp_raise_cls` (`strcmp` on NULL) at
`loop do yield succ end`. **Workaround in packages/prime**: the abstract
stubs (`PseudoPrimeGenerator#succ/next/rewind`) are left out.

## 2. `private_constant` on a builtin class, read from its own reopened method

```ruby
class Integer
  TABLE = [10, 20, 30]
  private_constant :TABLE
  def lookup = TABLE[self]
end
p 1.lookup   # CRuby: 20; spinel: private constant Integer::TABLE referenced (NameError)
```

The same on a user class works. **Workaround in packages/prime**:
`MILLER_RABIN_BASES` is not made private.

## 3. Captured `self` of an Integer method typed `sp_Integer *` in a block proc

`require "prime"; p 1_000_000_007.prime?` (prime 0.1.4's
`Integer#miller_rabin_test`, a `bases.each do |a| ... return false if
r.times do ... end end`) generates

```c
sp_Integer *self = (sp_Integer *)((_proc_cap_Integer_miller_rabin_test_1 *)_cap)->__self;
```

and cc fails (`unknown type name 'sp_Integer'`). It needs the rest of
prime.rb: the method alone compiles. The block-level reducer took it down to
68 lines (Integer#prime?/miller_rabin_test + Prime#each(&block) + a generator
`succ` calling `TrialDivision.instance[@index += 1]`); further reductions
lost it. **Workaround**: an index loop and a `witness` flag in place of
`return false if r.times do ... end`.

## 4. `alias $NEW $special` compiles but reads nil

```ruby
alias $ERROR_INFO $!
begin; raise "boom"; rescue; p $ERROR_INFO; end   # CRuby: #<RuntimeError: boom>; spinel: nil
```

`register_globals_consts` (src/analyze_scope.c) only records an alias whose
both names are C identifiers, so `$!`, `$~`, `$&`, `` $` ``, `$'`, `$+`,
`$0`, `$$`, `$?`, `$;`, `$,`, `$/`, `$\`, `$_`, `$<`, `$>`, `$.` are
silently not aliased. This blocks `require "English"` (english 0.8.1 is only
such aliases). Fix direction: resolve the special names in the same alias
table (they are compile-time names), or refuse the alias rather than
reading nil.

## 5. Forwarding a block through `method_missing` is refused as recursion

```ruby
class Delegator < BasicObject
  def method_missing(m, *args, &block)
    __getobj__.__send__(m, *args, &block)
  end
end
```

```
a method that uses its block (yield or block.call) and calls itself recursively
(inlining cannot terminate; no standalone function to fall back to)
```

Without `&block` it compiles and works (SimpleDelegator over
`method_missing` runs). Blocks `delegate`'s `Delegator#method_missing`.

## 6. A `break` out of a caller's block crashes in `loop`'s StopIteration rescue

prime.rb, `require "prime"; p 360.prime_division`: `Prime#prime_division`
calls `generator.each do |prime| ... break if value1 <= prime end`, and
`PseudoPrimeGenerator#each` (a proc-taking method: three subclasses) runs
`loop do yield succ end`. The generated rescue of `loop`
re-raises what isn't StopIteration with
`sp_raise_cls(sp_exc_cls[sp_exc_top], ...)`. The break's unwind arrives
there with a NULL class, and `strcmp` segfaults (ASan:
`sp_raise_cls` ← `sp_PseudoPrimeGenerator_each`). A smaller two-subclass
version of the same shape works, so the trigger is still unknown.
**Workaround**: `while true`.

## 7. A method whose last expression is `initialize` → "void value not ignored"

```ruby
class Gen
  def initialize = @i = 0
  def rewind
    initialize        # rewind's value is initialize's
  end
end
```

(prime.rb's generators). `initialize` is emitted as a `void` C function,
and `rewind` returns its value: `error: void value not ignored as it ought
to be`. **Workaround**: `initialize; nil`.

## 8. A block forwarded by a singleton method of Integer can't capture its caller's local

```ruby
class Integer
  def Integer.each_prime(ubound, &block) = Prime.each(ubound, &block)
end
def upto(n)
  primes = []
  Integer.each_prime(n) { |x| primes << x }   # refused
  primes
end
```

`unsupported proc referencing an uncaptured outer variable 'primes' (later
slice)`. `Prime.each(n) { |x| primes << x }` called directly is fine.
**Workaround**: `Prime.each(ubound) { |prime| yield prime }`.

## 9. `enum_for(:m, arg) { size }` is refused

`unsupported call: CallNode 'enum_for' ... argc=2`. Common in stdlib
(`with_index(offset)`, `each_slice(n)`-style methods).
`Enumerator.new(size) { |y| m(arg) { |*v| y.yield(*v) } }` compiles,
but `#size` of an Enumerator whose size is `Float::INFINITY` raises
NotImplementedError ("Infinity on a boxed Enumerator is not an Integer").

## Test-harness observations (not bugs)

* Per example, `cc` takes about 18 s even at `-O0` on a 1.8 GHz core: each
  translation unit carries about 1,900 static functions (the program-specific
  `sp_poly_*` dispatch and runtime helpers). Spinel's own parse and analysis
  take about 1 s. ruby/spec measurement on a small machine runs at about
  8 examples a minute on 2 cores.
