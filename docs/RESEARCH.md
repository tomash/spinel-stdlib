# Research: plugging spinel's core/stdlib gaps with Ruby-written code

Date: 2026-11-28. Spinel at upstream `862f66d19` (master, same day).

## 1. The premise, checked against today's spinel

The starting idea was: *spinel lacks a lot of core classes and stdlib by
design (even JSON); since spinel compiles Ruby to C, Ruby-written
implementations of core/stdlib (as Rubinius had) could be compiled in and
fill the gaps.*

The second half holds — spinel already works this way. The first half is
mostly out of date: between July and November 2026 upstream spinel grew a
package system (`spin`) and **~50 bundled packages** under
`vendor/spinel/packages/`, most of them CRuby's own pure-Ruby code vendored
with small edits, a few with a carried C file:

| group | bundled in spinel today |
|---|---|
| "Extensions" (C ext default gems in CRuby) | date (ruby/date's pure-Ruby port), digest, etc, json (C), openssl (C over libssl), psych + yaml (Ruby), stringio (Ruby + C), strscan (Ruby + C), zlib (own DEFLATE in C), pty, io (IO::Buffer), syslog, fiddle (over ffi) |
| default-gem libraries | erb, fileutils, find, forwardable, ipaddr, logger, net/http, open3, optparse, pp, prettyprint, resolv, securerandom, shellwords, singleton, tempfile, time, timeout, tmpdir, uri, weakref, did_you_mean, pathname, set, cgi (escape) |
| bundled gems | abbrev, base64, benchmark, bigdecimal (minimal), csv, getoptlong, observer, racc, rexml, sqlite3, syslog, tsort, ffi |
| compiler built-ins | OpenStruct (`require "ostruct"`), Monitor, socket (`TCPServer`…, `Addrinfo`), `IO#wait_readable`/`fcntl`, io/console's `winsize` |

How a core method can be "Ruby compiled in" in spinel:

* **`builtins/*.rb`** (in the compiler): Enumerable, Comparable, Enumerator
  walks, parts of Integer, Monitor, ObjectSpace… are written in Ruby, spliced
  ahead of the program when it names one of their methods, desugared to
  top-level functions and inlined per receiver type. Never-called methods
  never reach the C.
* **packages** (`packages/<name>/`): a `spin.toml`, Ruby sources, optional
  carried C declared with `native_func` (typed C calls, no FFI boxing), and
  snapshot tests `test/*.rb` + `.rb.expected` (CRuby is the oracle).
* Third-party packages are git repos: `spin add x --git URL` or the
  spin-index (today: pg, redis, spinel_kit).

So the real question is not "how do we get Ruby-implemented stdlib into
spinel" (solved) but **"where are the remaining gaps, and are they gaps
Ruby-written code can fill?"**

## 2. What is actually missing

### 2a. Libraries with no spinel package (from docs.ruby-lang.org's list)

* default gems: `delegate` (Delegator / SimpleDelegator / DelegateClass),
  `English`, `open-uri`, `un`, `fcntl`, `io/nonblock`
  (`io/wait` partially built in); `coverage`, `objspace`, `ripper` are
  refused by design (need the interpreter).
* bundled gems: `prime`, `matrix`, `pstore`, `mutex_m`, `minitest`,
  `test-unit`, `power_assert`, `net-smtp`, `net-imap`, `net-pop`,
  `rss`, `rinda`/`drb` (need runtime dispatch over the wire — likely out),
  `nkf`, `reline`/`readline`, `resolv-replace`, `rake` (eval-heavy: out).

### 2b. Packages that exist but are partial

* `bigdecimal` — "a minimal subset" (640 lines).
* `psych`/`yaml` — scalars/arrays/hashes only; no object (de)serialisation,
  no `Psych.parse` AST.
* `erb` — templates with Ruby code in tags unsupported (needs eval;
  compile-time template compilation is the AOT answer).
* `json` — C generator/parser; `json/pure`, `JSON::State` options,
  `object_class`/`create_additions` partially.
* the rest: unmeasured. **Nobody measures spinel's packages against
  ruby/spec's `library/` specs** — spinel's harness (`tools/rubyspec`)
  runs `language` + 21 `core/*` suites only.

### 2c. Core classes

Measured by spinel's ruby/spec harness (`tools/rubyspec/expectations`):
Array 819 pass / 72 fail / 59 error+reject; String 858 / 193 / 446;
Range 210 / 43 / 97; Hash 297 / 31 / 71; Time 232 / 27 / 68; …
The failures are a long tail of edge cases inside existing C emitters
(coercion protocols, frozen checks, encodings), not missing methods — fixing
them is compiler work upstream is doing at a pace of dozens of commits a
day. Not a good target for an outside Ruby layer.

Core classes not in that harness at all: Kernel, Comparable, Enumerable,
Enumerator, Module/Class, Object/BasicObject, Dir, File, IO, Marshal,
Process, Signal, Encoding, Method/UnboundMethod, Data, Thread/Mutex/Queue,
Fiber, ObjectSpace, GC, ENV, Warning. (Measuring them is cheap with the same
harness — a possible contribution.)

## 3. Rubinius as a source

* `rubinius/rubinius` master (last commit 2023-05) has **no stdlib any more**:
  `library/` holds only rubygems/ffi glue; the stdlib was split into
  `rubysl-*` gems (rubysl-stringio, rubysl-strscan, rubysl-zlib (FFI),
  rubysl-digest (C), rubysl-bigdecimal (C), rubysl-socket (FFI)…), which
  were themselves mostly verbatim copies of MRI 2.x's pure-Ruby stdlib.
* `core/*.rb` (42 kLOC) is Ruby written against VM primitives:
  `Rubinius.primitive :string_dup`, `Rubinius::Tuple`, `Rubinius::ByteArray`,
  `Rubinius::Type.coerce_to`, `@num_bytes`/`@data` ivars. Porting a method
  means rewriting it onto spinel's operations; it is a *reference design*,
  not drop-in code. Semantics are Ruby 2.3-era (spinel targets 4.0).
* Licensing: MPL-2.0 since 2016 (file-level copyleft; OK to carry per file,
  must keep MPL headers), BSD-3 for 2007–2015 code. TruffleRuby's
  `src/main/ruby/truffleruby/core` is the maintained descendant (Ruby 3.x
  semantics) but its own changes are EPL/GPL/LGPL — use as reference only.
* Where Rubinius-style Ruby code *is* the right answer for spinel: things
  CRuby implements in C and spinel lacks, where a Ruby version compiles to
  good C anyway — e.g. a full BigDecimal over Integer, `pack`/`unpack`
  edge directives, `Marshal` corners, `String#unpack1` formats, `sprintf`
  corners, `Integer#digits`/`pow(mod)` style numerics, Prime/Matrix.

For the pure-Ruby libraries in 2a, **CRuby's own current gems are the better
source** than Rubinius (same code, newer, BSD-2/Ruby licence, matches the
4.0 behaviour CRuby-as-oracle tests check). That is also exactly what
upstream spinel does for its bundled packages.

## 4. Conclusions

1. Don't fork the core: spinel's core is C emitters inside a 450 kLOC
   compiler, maintained upstream at high velocity. Contribute fixes there
   when we hit them.
2. The gaps worth a project: (a) **measure** packages against ruby/spec
   `library/` specs; (b) **add** the missing pure-Ruby libraries as
   spinel-format packages (CRuby source first, Rubinius/TruffleRuby as
   reference for C-backed pieces); (c) **complete** the partial ones
   (bigdecimal first — it gates money math, JSON `decimal_class`, YAML
   floats).
3. Write packages in upstream's exact format (`packages/<name>/spin.toml`,
   README with source/commit/licence/changes, `test/*.rb` + `.expected`), so
   each can go upstream as a PR when ready.

## 5. What the first day of doing it showed

* **StringIO: the gaps were missing methods.** ruby/spec `library/stringio`
  scored 141 of 319. Most of the 119 errors were NoMethodErrors (`ungetc`,
  `close_read`, `set_encoding_by_bom`, `reopen`, `printf`, …). That is the
  case Ruby-written stdlib fills well: the missing surface sits on top of a
  few primitives. Spinel's StringIO is a C struct with a Ruby layer, so the
  fix (patches/spinel/0001) is a few C entry points that need struct state
  (`ungetc` following CRuby's `strio_unget_bytes`, the read/write-closed
  bits, `lineno=`) plus Ruby for the rest. I implemented them from CRuby's
  C semantics rather than porting rubysl-stringio, because CRuby is the
  oracle the tests compare against.
* **JSON is a compiler intrinsic.** `JSON.generate`/`parse` and their
  options are recognised in codegen (`codegen_call_class.c`), and
  `packages/json/json.rb` is 35 lines of `native_func`. The gaps the json
  suite shows (`JSON::State`, `JSON::Parser`, `JSON::Coder`, generate/parse
  options) are compiler work, not a package.
* **CRuby's pure-Ruby gems port with source rewrites.** prime 0.1.4 needed
  eight local rewrites (packages/prime/README.md), and five of them work
  around compiler bugs rather than language limits. Porting a library
  works as a bug finder: 13 issues in docs/upstream-issues.md, most with a
  repro of 30 lines or fewer.
* **Some basics are blocked on the compiler, not on code:** `English` (an
  alias of a special global reads nil), `delegate` (`DelegateClass(X)` as a
  superclass isn't accepted; block forwarding through `method_missing`
  was fixed upstream in December), `matrix` (the front end doesn't finish).
* **Measuring is slow on a small machine:** about 18 s of `cc` per
  extracted example (each translation unit carries about 1,900 static
  functions of program-specific dispatch). A full library pass is hours on
  2 cores.
