# Upstream issues found while porting

Compiler bugs and gaps hit on the way, each with the smallest repro found.
Spinel `862f66d19` (2026-11-28) unless noted.

Upstream so far: merged matz/spinel#12831 (StringIO gaps), #12859
(English: special-global aliases), #12860 (strscan); #12832 (shared
examples in the rubyspec harness, #15) is closed. Fixed upstream from these reports:
#12855, #12856, #12857, #12858, #12853 and #12854 (both 2026-12-02). Filed with
a re-verified repro: #1 → matz/spinel#12855, #2 → #12856, #5 → #12854,
#10 → #12853, #12 → #12857, #14 → #12858. Not filed: #3, #6, #7, #8 (no
standalone repro yet: they need prime.rb's full context), #9/#11 (gaps,
not bugs), #4 (a PR instead), #13 (unreduced).
#22 → matz/spinel#14870, #23 → #14871, #24 → #14872 (found 2026-12-12 with
the `DelegateClass` experiment in #11).

## 1. A raising base-class stub + an Integer override → C that doesn't compile — matz/spinel#12855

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

## 2. `private_constant` on a builtin class, read from its own reopened method — matz/spinel#12856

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

The special globals are recognised by node name all over codegen
(`codegen_expr.c` checks `"$~"`, `"$$"`; `` $& ``/`` $` ``/`$'`/`$+` are
`BackReferenceReadNode`s). So the least invasive fix is a parse-time
rewrite in `spinel_parse.c`. First collect every `alias $NEW $special`
across the spliced files. Then emit each read of `$NEW` as the node
`$special` would have been (same type and name; a `BackReferenceReadNode`
for the four match globals), and each write as a write of `$special`
(CRuby refuses writes to the match globals the same way).

## 5. Forwarding a block through `method_missing` is refused as recursion — matz/spinel#12854

**Fixed** (closed 2026-12-02); `packages/delegate` runs on it.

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

## 10. A block forwarded through `method_missing` → C that doesn't compile — matz/spinel#12853

**Fixed** by #13421 (closed 2026-12-02). On master 00fe4ed18 the repro below
prints `312` and `[6, 2, 4]`, and `SimpleDelegator.new([3, 1, 2]).max` works.

```ruby
class Delegator < BasicObject
  def initialize(obj) = __setobj__(obj)
  def method_missing(m, *args, &block)
    __getobj__.__send__(m, *args, &block)
  end
  def respond_to_missing?(m, priv) = __getobj__.respond_to?(m, priv)
end
class SimpleDelegator < Delegator
  def __getobj__ = @delegate_sd_obj
  def __setobj__(obj)
    @delegate_sd_obj = obj
  end
end
s = SimpleDelegator.new([3, 1, 2])
s.each { |x| print x }
p s.map { |x| x * 2 }
```

The front end accepts it (unlike #5, no method of a subclass calls a missing
method), and cc fails: `_proc_main_7: error: cannot convert to a pointer
type`. With #5, this is what keeps `delegate` out: SimpleDelegator works
only for calls that take no block.

## 11. `class X < DelegateClass(Y)` (feature)

`unsupported superclass expression (a call other than Struct.new,
Data.define, a Struct subclass's new or a blockless Class.new(Constant))`,
from `refuse_superclass_exprs_at` (src/analyze.c). `DelegateClass(Const)`
builds its class at run time: `define_method` of a delegating block for
each of `Const.public_instance_methods` / `protected_instance_methods`
(less Delegator's public API and `to_s`, `inspect`, `=~`, `!~`, `===`),
plus singleton overrides of `instance_method`, `instance_methods`,
`public_instance_methods`, ... that add Const's. WeakRef (`< Delegator`)
and Tempfile (forwarders written out, as matz/spinel#14323 did) no longer
need it; the 24 `delegate_class/*` examples and user code do.

**What the superclass alone would buy (2026-12-12, master 00fe4ed18).** The
23 fixture-dependent examples, with `DelegateClass(Simple)` written out by
hand as each approach would expand it:

| fixture expansion | CRuby | spinel |
|---|---:|---:|
| A: a `Delegator` subclass with `__getobj__`/`__setobj__` over `@delegate_dc_obj`, forwarding by `method_missing` | 17/23 | 2/23 (6 skew) |
| B: A plus one forwarder per public/protected method of Simple (`def pub(*a, **kw, &b) = __getobj__.__send__(:pub, *a, **kw, &b)`, `prot` protected) | 23/23 | 2/23 |

B is faithful (CRuby passes all 23); A loses the reflection examples even
on CRuby. On spinel (B) both stop at reflection, not delegation: 16 of the 23
call `instance_methods` / `public_instance_methods` /
`protected_instance_methods` / `private_instance_methods` on a class below
`BasicObject` (#22), and 5 bind an `instance_method` taken through
`@klass`, an instance variable (#23: 2 as a missing `bind`, 3 as a C
error). So the order is #22 and #23 first; the superclass feature then
gets the examples.

**Implemented** (2026-12-13) as approach 2, matz/spinel#15047, merged as 2105cef523: branch `delegate-class-superclass`
(desugar_delegate_class_superclass), forwarders passing `...`. ruby/spec
delegate 43/54 on master + the branch, 45/54 on master bd2862f41c after the merge; the delegate_class/* examples all pass
but respond_to_missing_spec. matz fixed #22/#23 on master (c4534ebb5f,
2e069dfdd6), then landed matz/spinel#14959 as f7a379a711 (a blank slate that
includes Kernel lists Kernel's methods). matz/spinel#15016 (bind of a block-taking method of a class held in a
variable by its proc form) was closed: master has it as ceddc43e27 (not
needed by DelegateClass, whose delegating methods pass `...`). Earlier, with the hand-written B expansion: **With both fixes** (#14959 + #14971, merged locally on 943f8fdba7) the
hand-written B expansion passes **23/23** on spinel, as on CRuby: approach 2
needs nothing else for these examples.

**Approaches**, cheapest first:

1. *Superclass rewrite to a method_missing delegator (A).* In
   `refuse_superclass_exprs_at`, a receiverless `DelegateClass(<constant>)`
   becomes a hidden class `< Delegator` (one per Const, spliced with
   `sp_parse_snippet` as `desugar_include_math_methods` splices its defs),
   with 0.6.1's `__getobj__` / `__setobj__`. Every call goes
   through `method_missing`, which works since #5/#10. Reflection on the
   class lists none of Const's methods, so it isn't 0.6.1.
2. *Compile-time expansion (B), in the registration walk.* As 1, plus a
   forwarder per public and protected method of Const *at the call's
   point* (CRuby snapshots the list when `DelegateClass` runs): the walk's
   record answers `elab_method_at(Const, name, point)` for each name the
   program defines (`elab_text_names`); a builtin Const (File, Hash, Array)
   reads its names from the builtin tables. Forwarders are real methods, so
   the built-in reflection lists them and calls dispatch statically; the
   singleton overrides 0.6.1 adds are then unneeded. `DelegateClass(X) do
   ... end` merges the block into the class; `X = DelegateClass(Y)` reuses
   `struct_new_write_class`'s path. Excluded: Delegator's own public
   methods, the five above, `method_missing` / `respond_to_missing?`.
3. *Run 0.6.1's `DelegateClass` in the compile-time evaluator* (ct_eval.c,
   the class-body macros of analyze_ct.c). Most general (any class-making
   call in superclass position), most work: the evaluator would need a
   class-valued call in superclass position, `Class.new(Delegator) do ... end`,
   `Const.public_instance_methods` answered from the record, and a
   `define_method` loop inside a macro. Today a macro with one
   `define_method(m) { |*a| __getobj__.__send__(m, *a) }` expands, but
   `ms.each { |m| define_method(m) { ... } }` inside the macro is refused
   ("define_method with a non-literal name"), as is an interpolated
   `class_eval` text.

Out of reach for all three: `respond_to_missing_spec` (`DelegateClass` of a
`Class.new` local, then a method added to it at run time by `class_eval`).

## 12. `NativeStructClass.allocate` → `sp_<Class>_pool_head` undeclared — matz/spinel#12857

```ruby
require "stringio"
io = StringIO.allocate
io.send(:initialize, +"example", "r")
```

cc: `error: 'sp_StringIO_pool_head' undeclared`: `allocate` on a
`native_struct` class takes the user-class pool path. 14 of ruby/spec's
`StringIO#initialize` examples are written this way.

## 13. Analysis of unmodified `matrix` 0.4.3 doesn't finish — matz/spinel#13249, fixed by #13250

Resolved: the time went into codegen, not analysis. A declined operand
ordering was retried at every nesting level, exponential in the depth of
nested mixed-type arithmetic. #13250 memoizes the decline.


`spinel -I .../matrix-0.4.3/lib mx.rb -c` (a 16-line program using
`Matrix[]`, `*`, `determinant`, `inverse`, `eigen`, `lup`) was still in the
front end (no cc) after 7 minutes on one 1.8 GHz core, and I stopped it. Not
reduced yet. It may be the analysis fixpoint over Matrix's numeric unions
(Integer/Rational/Float/Complex elements).

## 14. A poly call of an IO method name that a StringIO Ruby method also answers is mistyped — matz/spinel#12858

```ruby
require "stringio"
class StringIO
  def binmode = self
end
[0, 1].each do |i|
  x = [STDOUT, StringIO.new][i]
  p x.binmode.class      # CRuby: IO, StringIO
end
```

The call is typed by the IO arm (`sp_File *`), and the StringIO arm's
`sp_StringIO *` is assigned to it: `error: assignment to 'sp_File *' from
incompatible pointer type 'sp_StringIO *'`. The corpus test
`nonblock_io_no_args_on_mixed_value` hits it as soon as StringIO gets a
`binmode` (its computed `method(n)` over [Res, StringIO] wraps every zero-arg
method). A `native_method ... :self` (as `#flush`) is not affected, so
patch 0001's `#binmode` is one.

## 15. The rubyspec harness never extracts shared examples (filed: matz/spinel#12832)

`it_behaves_like` lines are dropped, and `shared/*.rb` is never globbed.
Inlining them (`tools/expand_shared.rb`) takes the 21 measured core suites
from 6,992 to 11,561 examples, and library/stringio from 353 to 522.

## 16. A yielding `class << self` method is a NoMethodError through a Class value — matz/spinel#12861

`class K; class << self; def each; yield 1; end; end; end; @k = K; @k.each { }`
raises NoMethodError. `K.each { }` works, and so does `def self.each` through
a local. The same goes for a singleton class's `include Enumerable`
(`@k.to_a`). All 13 failing examples of ruby/spec `library/prime` hit it;
packages/prime now writes its forwarders as `def self.m`.

## 17. `File.world_readable?` / `world_writable?` returned from a method: nil raises TypeError (fix: branch `file-world-pred-nil`)

`def ww(path) = File.world_writable?(path); p ww("/etc/passwd")` raises "no
implicit conversion from nil to integer". `file_stat_nil_call` knew only
`File.size?`'s class form leaves nil in its Integer slot. Found through
`Pathname#world_writable?`. The fix adds the two names there.

## 18. A top-level def is unreachable from a method of a reopened Integer or Float — fix: matz/spinel#12904

`def helper(v) = v + 1; class Integer; def bumped = helper(self); end;
3.bumped` raises NoMethodError, where CRuby answers 4. The concrete-receiver
copy of a reopen's method (`__int_bumped`, analyze_desugar.c
`bi_self_to_local`) gives every receiverless call `__self` as its receiver
unless the name is a Kernel/Object method, so `helper(self)` became
`3.helper(3)`. The class's ordinary compilation (and a String reopen, which
has no such copy) calls the top-level def. Found through bigdecimal/util's
`Integer#to_d` (`BigDecimal(self)`); the package calls a class method instead
until the fix lands.

## 19. `x.round(half: :even)` on a poly of a program class with `round` and a Float: undeclared `_t0` — matz/spinel#12898

The user-class dispatch's round-family fallback (codegen_poly_plan.c,
`argc == 1`) counts the keyword hash as the digit count and emits
`sp_poly_round_n(_tN, (sp_int)_t0)`. Found when the bigdecimal package's
`BigDecimal()` answered nil for `exception: false`, which made every result
nilable, hence poly. The package now refuses `exception: false` instead.

## 20. Maybe-unset Symbol/Boolean/Range locals lose their nil (found 2026-12-11, not filed)

```ruby
y = :s unless ARGV.empty?
p(y.is_a?(Symbol) ? :sym : :nil)   # CRuby :nil, spinel :sym
r = (1..2) unless ARGV.empty?
p(r.is_a?(Range) ? :r : :nil)      # CRuby :nil, spinel :r
```

A Symbol local starts at the nil sentinel `(sp_sym)-1`, but `is_a?(Symbol)`
is folded to true; a Boolean or Range local (`sp_Range lv_r = {0}`) has no
nil at all, so `case b when nil` misses. Maybe-unset tracking covers only
Integer/Float locals. Present before the type clones; queued as a task.

## 21. `Range#end` of a mixed Range raises NotImplementedError (found 2026-12-11)

`(1..2.5).end` → "this Range's end is a Float, which spinel reads here as
an Integer". Blocks `SecureRandom.random_number(1..2.5)`.

## 22. `instance_methods` and its visibility forms refused on a class below `BasicObject` — matz/spinel#14870

**Fixed** on master: c4534ebb5f, then matz/spinel#14959 landed as f7a379a711
(Kernel's methods where the blank slate includes Kernel).

```ruby
class B < BasicObject
  def a = 1
end
p B.instance_methods.include?(:a)   # CRuby: true
```

`unsupported call: ... instance_methods recv=ConstantReadNode/ty48 argc=0`.
Same for `public_instance_methods`, `protected_instance_methods` and
`private_instance_methods` with ancestors; `public_instance_methods(false)`
works. Every `Delegator` subclass is one, so this gates 16 of the
`delegate_class/*` examples whatever `DelegateClass` becomes (#11).

## 23. `instance_method` of a class held in a variable has no `bind` — matz/spinel#14871

**Fixed** on master: 2e069dfdd6 (matz/spinel#14971 closed as superseded). The
block-taking proc form (our matz/spinel#15016) landed as ceddc43e27; #15016 closed.

```ruby
module NS
  module Extra
    def extra = :cheese
  end
  class Foo
    include Extra
  end
end
@klass = NS::Foo
m = @klass.instance_method(:extra)
p m.bind(NS::Foo.new).call   # CRuby: :cheese
```

`undefined method 'bind' for an instance of UnboundMethod (NoMethodError)`;
through a constant receiver it works. In the `delegate_class` spec's
context (a Delegator subclass, an `Extra` method of each visibility) the
same shape is a C error instead: `'sp_Extra_extra' undeclared`.

## 24. `instance_method(...).instance_of?(UnboundMethod)` is false — matz/spinel#14872

```ruby
class Foo
  def a = 1
end
p Foo.instance_method(:a).instance_of?(UnboundMethod)   # CRuby: true
```

## 25. A send with a splat and `**{}` misses an attr reader — matz/spinel#15049

**Fixed** upstream, matz/spinel#15049 closed 2026-12-13.

```ruby
class T
  attr_accessor :size
  def initialize = (@size = 3)
end
o = [T.new, 1][0]
args = []
p o.__send__(:size, *args)         # 3
p o.__send__(:size, *args, **{})   # CRuby: 3; spinel: NoMethodError
```

A `def` method takes the same send. Hit by delegating methods written
`(*args, **kw, &block)`; `DelegateClass`'s pass `...` instead, which works.

## 26. `SimpleDelegator` over a Hash: `s[:k] = v` raises TypeError — matz/spinel#15050

**Fixed** upstream, matz/spinel#15050 closed 2026-12-13.

```ruby
require "delegate"
s = SimpleDelegator.new({ a: 1 })
s[:c] = 4   # spinel: no implicit conversion of Symbol into Integer (TypeError)
```

The index assignment forwarded through `Delegator#method_missing`; a
delegating method `def []=(...) = __getobj__.__send__(:"[]=", ...)` takes it.

## Test-harness observations (not bugs)

* Per example, `cc` takes about 18 s even at `-O0` on a 1.8 GHz core: each
  translation unit carries about 1,900 static functions (the program-specific
  `sp_poly_*` dispatch and runtime helpers). Spinel's own parse and analysis
  take about 1 s. ruby/spec measurement on a small machine runs at about
  8 examples a minute on 2 cores.

## 27. `x[i] += v` is refused when `[]` and `[]=` go through `method_missing` — matz/spinel#15133

**Fixed** upstream by 3f7e247feb (issue closed); delegate 51/54 on master 5e46f98322.

`w[0] += 2` on an object whose `[]` / `[]=` come from `method_missing`
(SimpleDelegator, or any hand-written forwarder) is refused at compile time
("unsupported index operator assignment"). `w[0] = w[0] + 2` and real
`[]`/`[]=` methods both work. Holds back ruby/spec delegate
`delegator/frozen_spec` "can be modified" (`@delegate[0] += 2`).

## 28. `h&.a` on a Hash or an Array does not build where the program's reopening defines `a` with an Integer answer — matz/spinel#17681

**Fixed** upstream (issue closed 2026-12-23); checked on master 5f5c767218.

```ruby
class Hash
  def a = 1
end
h = {b: 1}
x = h&.a
p x          # error: incompatible types when assigning to 'sp_oint' from 'sp_int'
```

## 29. A type clone whose dead arm is `(t = o; c ? t.a : t.b)`, beside an Array arm, does not build — matz/spinel#17682

**Fixed** upstream (issue closed 2026-12-23); checked on master 5f5c767218.

```ruby
class Hash
  def cx = size
  def hi = 0
end
def f(o) = (o.is_a?(String) || o.is_a?(Hash)) ? (t = o; t.frozen? ? t.cx : t.hi) : [o]
p f({a: 1}), f(3)
```

## 30. With `require "ostruct"`, a `public_send` of a computed name does not find Object's methods on a boxed Hash, Array or String — matz/spinel#17686

**Fixed** upstream (issue closed 2026-12-23); checked on master 5f5c767218.

```ruby
require "ostruct"
def ap(v, m) = p(v.public_send(m))
ap [{}, 1][ARGV.size], :frozen?   # NoMethodError; CRuby: false
```

31 to 36 were found with the Herb gem (`experiments/herb`) and checked on
master 6ca411d8f0 (2026-12-24). 31 to 35 are fixed on master `efeaf47fdb`, 36 in
part (2026-12-26); the repros were not run again here.

## 31. A block that reads an outer variable is refused when a class of the program has a `fetch` that takes no block — matz/spinel#18898

**Fixed** upstream (issue closed 2026-12-26): d3ae28e423, test in da043e84bf.

```ruby
class S
  def fetch(k) = k
end
def pick(o) = o.fetch(:a) { o.fetch(:b) }   # refused: uncaptured outer variable `o`
p pick([{a: 1}, S.new][ARGV.size])
p pick([S.new, {a: 1}][ARGV.size])
```

## 32. The path of `require_relative "load_all"` counts as a call of a method `load_all` — matz/spinel#18899

**Fixed** upstream (issue closed 2026-12-24): 0746a4c857.

```ruby
# main.rb
require_relative "load_all"   # def load_all(name) = require(name), never called
require_relative "opts"       # module Opts, whose included hook does base.extend(ClassMethods)
class A
  include Opts
end
p A.opts                      # refused: undefined method 'opts' for a Class
```

Compiles once the file or the method is renamed.

## 33. `public_send` of a run-time name on a boxed `Kernel` or `Math` does not find its singleton methods — matz/spinel#18900

**Fixed** upstream (issue closed 2026-12-26): d277d545ca, test in b201281468.

```ruby
def call(o, m, *a) = o.public_send(m, *a)
p call([Kernel, 1][ARGV.size], :sprintf, "v%s", 1)   # NoMethodError (private); CRuby: "v1"
p call([Math, 1][ARGV.size], :sqrt, 4.0)             # NoMethodError; CRuby: 2.0
```

## 34. cext: `rb_obj_alloc` of an ordinary class raises — matz/spinel#18901

**Fixed** upstream by matz/spinel#19414 (merged 2026-12-24).

```c
VALUE point = rb_obj_alloc(cPoint);   /* TypeError: no C extension allocation hook */
rb_ivar_set(point, rb_intern("@x"), x);
```

`rb_class_new_instance` works.

## 35. cext: names missing from `ruby.h` — matz/spinel#18902

**Fixed** upstream by matz/spinel#19412 (merged 2026-12-24).

`rb_utf8_str_new`, `rb_utf8_str_new_cstr` (only in `ruby/encoding.h`),
`rb_sprintf`, `rb_mKernel`, `OBJ_FREEZE`, `rb_class_new_instance_kw`,
`RB_PASS_KEYWORDS`.

## 36. A `SimpleDelegator` subclass triples the generated C — matz/spinel#18903

**Open**, a first part is on master (55b8091cbb). matz's figures for the issue's
generator with 10 classes: 2368 KB of C before, 1774 KB now, 853 KB with a
hand-written forwarder. The rest is analysis time: a value from a C extension may
be of any class, so every such receiver counts as a possible delegator. The
issue asked for Herb's figures on today's master.

Posted 2026-12-27 for a38672b2d5 (`-O 0 -c`, C not compiled): 51.7 MB and 184 s
CPU without the delegator, 79.4 MB and 591 s with it (28.3 and 50.4 MB without
`#line` lines). The longest lines now come from `Delegator#methods` and
`#public_methods`, which write out every class's method list. With the
unmodified json package the delegator version is refused (`json.rb:987`, a typed
Hash passed to `__load`'s `defaults`); copying the defaults into a `Hash.new` in
`JSON.load` and `JSON.unsafe_load` gets past it.

Posted 2026-12-28 for 650b2a0969, after 2f25f306f0 (the refusal) and a011da2146
(the method lists): Herb is still refused at `json.rb:987`; with the same edit
73.6 MB and 543 s CPU (44.8 MB without `#line` lines), longest line 551 KB. What is
left there are the names of methods that depend on a run-time flag, still pushed
one by one. No small program reproduces the refusal so far.

Posted 2026-12-28 for c0a794dfc4: the refusal is gone (0c00bb8b68). Herb compiles
with the delegator and `json.rb` unmodified, 71.7 MB of C, and the parse is 10/10.
`Herb.lex`, which does use the delegator, was 0/10; matz/spinel#20237 fixes it.

With sqlite3 and ten small classes: 1.27 MB of C with a hand-written
forwarder, 3.97 MB with `class W < SimpleDelegator; end`. In Herb's parser,
20.8 MB against 102.8 MB. The issue has the generator script.
