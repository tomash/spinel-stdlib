# Progress log, state and ideas

The running record of what has been done, where things stand and what to
try next. STATUS.md is the scoreboard (numbers); PLAN.md the tiers;
upstream-issues.md the compiler bugs found. This file ties them together
and keeps the reasoning that the commits don't.

## State (2026-12-11)

- Spinel upstream master `0d263cc65`-and-later carries everything below;
  all PRs listed here are merged unless marked open.
- This repo's work lives on branch `digest/measure` (49 commits ahead of
  `main`; `main` still holds only the first seed commit).
- Measurement: `tools/libspec.sh <lib>` with
  `REF_RUBY=~/.asdf/installs/ruby/4.0.9/bin/ruby`,
  `SPINEL_DIR=<spinel checkout, built>`,
  `RUBYSPEC_DIR=<a spinel checkout's build/rubyspec>`.
  Update STATUS.md by targeted edits: `tools/status.rb` regenerates it and
  drops hand-written notes.

## Done, 2026-12-08 .. 12-11

| lib | PR(s) | ruby/spec |
|---|---|---|
| digest | matz/spinel#14314 (bubblebabble, hexencode, `<<` alias, private to_str) | 117/117 |
| tempfile | matz/spinel#14323 | 37/43 |
| securerandom | #14324 (nil count), #14745 (random_number/rand in CRuby's forms) | 28/39 → 36/39 |

### The union-return problem and the type clones

SecureRandom.random_number answers an Integer or a Float depending on its
argument. Spinel types a method's return as the union of all its arms, so
one method with every form boxed `random_number(10**6)` for every caller
and linked the Float code into Integer-only (MCU) programs. That conflicts
with spinel's rule against unions that cascade (docs/limitations.md).

1. PoC matz/spinel#14587 (rename a decided class-`case` call to the arm's
   method after the fixpoint) -- review (FrancescoK) found three
   miscompiles and steered to two general mechanisms; PoC to be closed.
2. matz/spinel#14600: `case v when Integer` narrows `v` in the arm (as
   `is_a?` already did).
3. matz/spinel#14657: **type clones** -- a small method whose body tests a
   parameter's class is copied per settled argument type at the calls
   (`make_type_clones` in src/analyze.c, `ts_site` lookup in
   `call_target`). Each copy's dead arms fold away, so each call gets its
   arm's own type.
4. matz/spinel#14727: follow-up to #14657's review -- keys only nil-free
   arguments (a maybe-unset local was taking a typed copy), decides nil
   only for a copy's unwritten parameter, `super`/copy-cap census fixes,
   `when nil` vs Bool/Symbol/Range codegen.
5. matz/spinel#14741: #14727 had lost the "no instance" decision for
   locals (unboxing gone, output unchanged); `decisions-test` now checks
   the copies' C signatures.
6. matz/spinel#14745: the package -- plain Ruby, one `case` with inline
   arms. `random_number(10**6)` is an unboxed `sp_int` (master had
   `sp_oint`), the Float forms `sp_float`, no Float code linked in an
   Integer-only program. An Integer Range stays boxed (empty → Float).

**Lesson for package authors:** a method answering different classes per
argument is fine now *if* its body is a class test on that parameter
(`case n when Integer ... when Float ...`, or `is_a?`) and it is small
(TS_MAX_BODY). Check with `spinel -c` that the call sites' locals are
`sp_int`/`sp_float`, not `sp_RbVal`. Output-only tests don't catch boxing.

**Lesson for compiler work:** after touching clone/fold code, compare
`spinel -c test/type_clone_by_arg.rb` signatures, not only outputs.

## Known gaps found on the way (not fixed)

- Maybe-unset Symbol/Boolean/Range locals lose their nil on master:
  `y = :s unless cond; y.is_a?(Symbol)` folds to true; Bool and Range have
  no nil representation (upstream-issues.md #20; queued as its own task).
- A mixed Range (`1..2.5`): `Range#end` raises NotImplementedError (the
  end is read as an Integer) -- blocks random_number's mixed-Range form
  (upstream-issues.md #21).
- securerandom remaining: Integer bound <= 0 (documented divergence:
  CRuby answers a Float, which would re-box every Integer call), a Bignum
  bound under the default int mode, one unbuildable example.
- `make gate` once failed with `bin/spinel is missing` mid-run (benchmarks
  and boxed-arms-check ERR); a re-run passed -- a race between legs.

## Ideas / next

- **Next library**: chosen from the 2026-12-11 measurement of unmeasured
  suites (below).
- Integer bound <= 0 for random_number: would need the type clone to key
  on the *value* sign of a literal, or a separate entry point; probably
  not worth it.
- The type clones can serve other stdlib methods with class-dependent
  answers (e.g. `Integer#**` with a negative exponent → Rational,
  `Kernel#rand`, `Array#sum` with Float elements, BigDecimal/Rational
  mixed arithmetic): look for package methods whose answer boxes today.
- tempfile 6 failures and stringio 27 failures (STATUS.md top reasons) are
  the cheapest remaining points in already-started suites.
- `delegate` (13%) stays blocked on `DelegateClass(X)` superclass support
  and block forwarding through `method_missing`; weakref/tempfile's
  `Tempfile.new` hang on it too -- a compiler feature worth proposing.

## Measurement of unmeasured suites, 2026-12-11

(pending -- filled in when the run on master finishes)
