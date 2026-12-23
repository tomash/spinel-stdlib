# Plan

Goal: make more of Ruby's stdlib work under spinel, measured against CRuby,
in a form upstream can take. See [RESEARCH.md](RESEARCH.md) for why the plan
looks like this: upstream already bundles ~50 packages, so the work is
measuring, adding what's missing, and completing what's partial. It is not
a parallel core.

## Principles

1. **Measure first, against CRuby.** Every library gets a scoreboard row
   from ruby/spec's `library/` specs (`tools/libspec.sh`) and/or its own
   upstream test-unit/minitest suite (`tools/unitspec.sh`, via
   `tools/unit_lite`). CRuby 4.0 is the oracle; an extraction CRuby itself
   fails is HARNESS-SKEW and leaves the score.
2. **Source order: CRuby's own pure-Ruby code first** (the version CRuby
   4.0.9 ships, the same pin upstream uses), Rubinius (BSD-3 pre-2016 /
   MPL-2.0) and TruffleRuby (reference only, licence) for things CRuby does
   in C, fresh code last.
3. **Upstream's package format, exactly**: `packages/<name>/spin.toml`, the
   Ruby source, `README.md` naming source/commit/licence and listing each
   change made for spinel (the "Changes" list in `packages/date/README.md` is
   the model), `test/*.rb` + `.rb.expected`. A finished package is a PR to
   matz/spinel, not a fork.
4. **Rewrite the dynamic bits at the source, not in the compiler**, the way
   upstream does: `method_added` + `def_delegator` → written-out forwarders;
   `instance_variable_get` → protected readers; `__send__(sym)` over a
   known set → `case`. Every rewrite is listed in the package README.
5. **A compiler bug found on the way gets a minimal repro** (in
   `docs/upstream-issues.md`) and an issue/PR upstream; the package works
   around it only if the workaround stays readable.
6. Thermal limits: runs are pinned to 2 cores (`taskset -c 0-1`, `-j2`).

## Tiers

### Tier 0 — infrastructure (this session)

- [x] repo, `vendor/spinel` submodule pinned to upstream master, built
- [x] `tools/libspec.sh`: ruby/spec `library/<lib>` through spinel's own
      harness, with the library's requires put back
- [x] `tools/unit_lite`: test-unit/minitest files → one program per test,
      pruned so one bad test doesn't sink its neighbours
- [x] `tools/spinel`: spinel with this repo's `packages/*` on `-I`
- [x] `tools/status.rb` → `docs/STATUS.md`: the scoreboard (Extensions tier first)
- [x] `patches/spinel/`: changes to bundled packages/the compiler, as
      format-patch files on the pinned submodule (pushing to a spinel fork
      is left to the user)

### Tier 1 — the basics (what higher-level libraries stand on)

Extensions tier (CRuby C extensions; spinel has packages, scored first):
json, psych/yaml, date, digest, zlib, openssl, stringio, strscan, etc,
bigdecimal. Fixes go upstream (many are compiler intrinsics: JSON's
generate/parse options are codegen, not Ruby).

- [x] stringio: 141/319 → patch 0001 adds the 14 missing methods (re-measured in STATUS.md)
- [x] stringio: `set_encoding`/`binmode` that re-tag (in matz/spinel#12831)
- [x] stringio: `reopen` (matz/spinel#12890); `StringIO.allocate` is refused by design
- [x] strscan: pointer, bol?, size, scan_full, search_full, scan_integer, fixed_anchor?, inspect (matz/spinel#12860): 149/163
- [ ] json: 110/154 of its own suite; State, Parser and Coder are in upstream's package. `Object#extend` on a Hash is merged (matz/spinel#17674). Left: UTF-16/32, `JSON::GenericObject`, `create_id=`
- [x] digest: 117/117 (matz/spinel#14314)
- [x] securerandom: 36/39 (#14324, #14745 on the type clones #14657/#14727/#14741; see PROGRESS.md)
- [x] tempfile: 39/43 (matz/spinel#14323, #14863); the rest is non-UTF-8 encodings

Missing basics, as new packages:

| package | source | size | notes |
|---|---|---|---|
| `prime` | prime 0.1.4 | 580 | **upstream** (`packages/prime`), 63/64; 8 rewrites (README); 7 compiler bugs found |
| `delegate` | delegate 0.6.1 | 460 | **upstream** (`packages/delegate`, Delegator + SimpleDelegator), 51/54; `DelegateClass(X)`, the method lists and index op-assign via method_missing merged (#11, matz/spinel#15047, #15124, #15130, #15133). Left: harness gaps (`complain`) and run-time class_eval |
| `mutex_m` | mutex_m 0.3.0 | 120 | **upstream** (matz/spinel#12889): the `include` form; `extend Mutex_m` on objects is by-design out |
| `fcntl` | fcntl 1.3.0 (C) | — | **upstream** (`packages/fcntl`) |
| `io/nonblock` | io-nonblock 0.3.2 (C) | — | **upstream** (`packages/io`) |
| `English` | english 0.8.1 | 160 | **upstream** (matz/spinel#12859): aliases of special globals resolved at parse time + packages/English |
| `bigdecimal` (complete) | bigdecimal 4.0.1 is C; Ruby over Integer | big | **upstream** (`packages/bigdecimal`), 258/271 |

### Tier 2 — missing pure-Ruby libraries

Upstream now: `matrix` (0.4.3, 337/340) and `open-uri`. Left: `pstore`
(Marshal + flock), `un`, `ostruct` completeness,
`json/add/*`, `resolv-replace`, `net-pop`, `rss` (over rexml).

### Tier 3 — partial packages

`psych` object (de)serialisation and `Psych.parse`; `erb` with code in
tags (compile-time template compilation: the template is a literal, so the
compiler can splice its Ruby); `json` State/Parser/Coder; `uri` scheme
registry; `net/http` redirects/proxy. (`tempfile` and `weakref` are
upstream packages now: WeakRef is a `Delegator` subclass, and Tempfile
writes out its File forwarders instead of `DelegateClass(File)`.)

### Tier 4 — test frameworks

`minitest`/`test-unit` need runtime method discovery (`instance_methods.grep
(/^test_/)`), which spinel refuses by design. A compile-time discovery
variant (the compiler knows every `def test_*` of every subclass) would let
gems' own suites run under spinel — `tools/unit_lite` is a prototype of the
same idea done by extraction.

### Out of scope

`coverage`, `objspace`, `ripper`, `irb`, `debug`, `rake`, `bundler`,
`rdoc`, `drb`/`rinda` (runtime dispatch over the wire), `win32*`.
