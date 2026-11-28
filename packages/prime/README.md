# prime

`require "prime"`: `Prime`, `Integer#prime?`, `#prime_division`,
`Integer.from_prime_division`, `Integer.each_prime` and the pseudo-prime
generators, from ruby/prime, with the changes below.

- Source: the `prime` bundled gem as CRuby 4.0.7 ships it, version 0.1.4
  (<https://github.com/ruby/prime>, `lib/prime.rb`)
- Files: `lib/prime.rb` is `prime.rb` here
- License: Ruby's (`COPYING`) or the 2-clause BSD license (`BSDL`), both
  copied from the gem

Changes from 0.1.4, each giving CRuby's answer unless it says otherwise:

- **Class-level forwarding written out.** CRuby forwards every instance
  method of `Prime` to `Prime.instance` from a `method_added` hook that calls
  `def_delegator :instance, method` on the singleton class. Here `class <<
  self` defines `each`, `include?`, `prime?`, `int_from_prime_division` and
  `prime_division` as one-line forwarders. It still includes `Enumerable`,
  so `Prime.first(5)` and `Prime.lazy` work.
- `Prime#include?` of a Module answers `Prime.ancestors.include?(obj)` in
  place of `Module.instance_method(:include?).bind(Prime).call(obj)`.
- `Integer::MILLER_RABIN_BASES` is not a `private_constant`: a private
  constant of a builtin class read from its own reopened method raised
  NameError ([upstream-issues #2](../../docs/upstream-issues.md)). It is
  readable from outside here.
- `Integer#miller_rabin_test` walks `bases` with an index and a `witness`
  flag where 0.1.4 has `bases.each do |a| ... return false if r.times do ...
  end end`, which generated invalid C in this file's context (#3).
- `PseudoPrimeGenerator` has no `succ` / `next` / `rewind` stubs (0.1.4's
  raise NotImplementedError for subclasses to override). With the stubs, a
  call a subclass answered with an Integer was miscompiled (#1). Calling
  one on a bare `PseudoPrimeGenerator` is a NoMethodError here.
- `PseudoPrimeGenerator#each` loops with `while true` where 0.1.4 has `loop
  do`. The generators' `succ` never raises StopIteration, and a `break` out
  of the caller's block crashed in `loop`'s rescue (#6).
- `#with_index` / `#with_object` without a block return
  `Enumerator.new(Float::INFINITY) { ... }` where 0.1.4 has `enum_for(:m,
  arg) { Float::INFINITY }` (refused: `enum_for` with arguments). They give
  the same values; `#size` of one raises NotImplementedError here, where
  CRuby gives Infinity.
- The generators' `rewind` returns `nil` explicitly (it returned
  `initialize`'s value, nil in CRuby too, used as void in the C, #7).
- `Integer.each_prime` yields where 0.1.4 passes `&block` on to
  `Prime.each`. The forwarded block was refused when it captured a local
  of its caller (#8).

Tests: `test/*.rb`, with snapshots taken from CRuby 4.0.7 running this
file. Each snapshot is also identical to CRuby running its own prime 0.1.4.
