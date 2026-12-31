# Progress log, state and ideas

The running record of what has been done, where things stand and what to
try next. STATUS.md is the scoreboard (numbers); PLAN.md the tiers;
upstream-issues.md the compiler bugs found. This file ties them together
and keeps the reasoning that the commits don't.

## State (2026-12-28)

- Spinel upstream master `80763cbdea` carries everything below: every PR
  listed here is merged, or was closed without merging (#14587, which
  became #14657; #14959, #14971 and #15016; #18567, whose commits are on
  master; #18897, a duplicate of #18568).
- socket (1524/1651) was measured on that master (2026-12-28, CRuby 4.0.9).
- stringio (567/599) and net-http (359/364) were measured on master `a38672b2d5`
  (2026-12-27, CRuby 4.0.7); STATUS.md says which master each other suite is from.
- 4970/5347 (92.9%) across the 44 scored suites (STATUS.md). It was 3562/3949
  (90.2%) before the extraction took in more examples (2026-12-23, below).
- This repo's work is on `main` (fast-forwarded from `digest/measure`
  on 2026-12-11; commit further work to `main`).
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
   miscompiles and steered to two general mechanisms; PoC closed.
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

- **Next library**: ipaddr, then csv -- in progress, see "ipaddr and csv,
  2026-12-12" below.
- Integer bound <= 0 for random_number: would need the type clone to key
  on the *value* sign of a literal, or a separate entry point; probably
  not worth it.
- The type clones can serve other stdlib methods with class-dependent
  answers (e.g. `Integer#**` with a negative exponent → Rational,
  `Kernel#rand`, `Array#sum` with Float elements, BigDecimal/Rational
  mixed arithmetic): look for package methods whose answer boxes today.
- tempfile 6 failures and stringio 27 failures (STATUS.md top reasons) are
  the cheapest remaining points in already-started suites.
- `delegate` is 94% (51/54) on master 5e46f98322, no failures: DelegateClass
  (#15047), the method lists (#15124, #15130) and index op-assign through
  method_missing (matz/spinel#15133, fixed by 3f7e247feb) are upstream. Left:
  refusals only (`complain` x2, harness; run-time class_eval).

## Measurement of unmeasured suites, 2026-12-11

On spinel master `00fe4ed18`, `tools/libspec.sh` (rows in status/*.tsv):

| lib | pass/scored | main cause of the rest |
|---|---|---|
| date | 243/259 | 13 FAIL, 3 REJECT (spread) |
| uri | 89/91 | 2 ERROR |
| cgi | 6/18 | 41 harness-skew crashes; escapeElement/unescapeElement missing; arity |
| csv | 22/33 | `liberal_parsing:` unknown (5), private `readlines` (3) |
| erb | 22/48 | `binding`/eval by design (ERB#result needs eval) -- mostly out of reach |
| etc | 19/29 | 8 skew crashes; uname, CS_PATH missing |
| getoptlong | 9/9 | -- |
| ipaddr | 9/29 | **19 × `integer overflow in <<`**: IPv6's 128-bit values under the default int mode |
| time | 4/6 | 2 REJECT |
| open3 | 0/0 | all 4 harness-skew |

Candidates: **ipaddr** (one root cause holds 19 of 20 failures; widely
used), then **csv** (small package gaps: liberal_parsing, public
readlines), then cgi's escapeElement after its skew crashes are
understood. erb is mostly bound by the no-eval design.

## ipaddr and csv, 2026-12-12 -- both merged (matz/spinel#14819, #14820)

**ipaddr** (branch `stdlib/ipaddr`, worktree ~/worktrees/spinel-ipaddr):
the 19 `integer overflow in <<` errors are by design. The overflow mode is
global (`--int-overflow`, not settable from spin.toml), and in the default
`raise` mode a boxed Integer that fits is demoted to a machine int, so the
next `<<` of an IPv6 accumulator raises however the package is written.
The package README already says IPv6 needs `--int-overflow=promote`.
Under promote the suite was 27/29; the other 2 were a compiler bug:
`x.to_i` dispatched by class (user object vs builtin) boxed the sp_int
`sp_poly_to_i_meth`, raising RangeError for a Bignum (IPAddr#| / #& with a
128-bit mask). Fix in src/codegen_poly_plan.c (D0_TO_IF uses
`sp_poly_to_i_meth_v` for a boxed answer) + test/promote_poly_to_i_bignum.rb
-> **29/29 under promote**. Measure with a SPINEL wrapper adding the flag
(`exec tools/spinel --int-overflow=promote "$@"`).

**csv** (branch `stdlib/csv`, worktree ~/worktrees/spinel-csv), package only:
CRuby's MalformedCSVError for a quote inside an unquoted field / text after a
closing quote (were parsed silently), `liberal_parsing:` on every entry
point + `#liberal_parsing?`, public `CSV#readlines`, `CSV.generate(str)`
appends to and answers `str`. foreach under liberal reads the whole file
(the quote-count record split assumes strict quoting).
Test packages/csv/test/csv_quoting_liberal.rb -> **33/33** (was 22/33).

Idea: default-mode IPv6 would need either a per-package overflow mode or
promote leaving Bignum-typed accumulators un-demoted -- a compiler design
question, not a package change.

## stringio, 2026-12-12

Master `08c250630` measures **359/466** (+185 skew; the scored set grew since
the old 392/455 row). Two compiler bugs, two PRs, independent of each other:

- matz/spinel#14861 (branch `stdlib/stringio-send`): `io.send(:gets, ...)`
  answered nil -- `send_blind_recv_owns` (analyze_util.c) asked only
  `call_answers`, blind to a package's `native_method` bindings, so the send
  was taken for Kernel's private gets and the value dropped (`(call,
  sp_box_nil())`). ruby/spec's shared gets/readline examples call through
  `@io.send(@method, ...)`: **+30** (389).
- matz/spinel#14862 (branch `stdlib/stringio-splat-def`, worktree
  ~/worktrees/spinel-sio2): `io.printf(fmt, *args)` refused -- printf is a
  Ruby def on the native class, but `native_splat_call` took every splat
  call on a native class. **+17** (376).
- Together expected ~406/466. Remaining clusters: `Class#allocate` on a
  native struct (14 REJECT, initialize_spec -- design limit), `instance_method`
  (4 REJECT), set_encoding UTF-16/EUC-JP (by design), open/initialize mode
  details, `ungetbyte` on a frozen string (IOError), scattered seek/print.

Note: the `spinel-ipaddr` worktree now holds branch `stdlib/stringio-send`
(ipaddr's branch is pushed, #14819).

## tempfile and stringio leftovers, 2026-12-12

- matz/spinel#14863 (branch `stdlib/tempfile-rest`, worktree spinel-tf):
  `File.new(fd [, mode] [, path:, autoclose:])` (was TypeError) via
  `sp_File_for_fd_path`; `Tempfile.create(anonymous: true)` rewraps the
  unlinked fd as `File.new(fd, "w+", path: "#{tmpdir}/")` after
  `autoclose = false` on the first handle (else its GC finalizer fcloses the
  shared fd). tempfile **37 -> 39/43**; the other 4 are non-UTF-8 external
  encodings (Shift_JIS/IBM037/IBM437) -- by design, as IO#set_encoding.
  Gap: File.new(fd) without path: reads as IO (runtime tells File from IO
  by the path).
- matz/spinel#14868 (branch `stdlib/stringio-leftovers`, worktree
  spinel-ipaddr): fileno/pid nil, fcntl NotImplementedError, open's block
  closes, seek whence/closed checks, readpartial closed check, `$/` default
  for gets/readlines/each_line (`sp_rs_default`), recursive puts `[...]`.
  stringio **359 -> 370** alone; with #14861 (+30) and #14862 (+17) ~417/466.
- Left in stringio: `Class#allocate` on a native struct (14, design),
  non-UTF-8 encodings (~15, design), `print` with `$_`/`$\` (sp_ors is
  static in the program TU -- would need runtime change), StringIO.open's
  `#string` -> nil after the block (would make #string nilable), ungetbyte
  on a literal (frozen-literal semantics), instance_method (4 REJECT).

## All merged, measured on master 5345bd0106 (2026-12-12)

#14861, #14862, #14863 and #14868 are all merged (#14863 after CodeRabbit
fixes: dup closed on fdopen failure, path: snapshot via sp_str_keep, is_file
when named, mode: keyword, autoclose: via emit_kw_flag, mode rooted across
the path copy). Measured on upstream master:

- stringio **419/466** (18 FAIL / 18 REJECT / 11 ERROR; was 359 before this
  round). Remaining: Class#allocate on a native struct, non-UTF-8 encodings,
  print with `$_`/`$\`, StringIO.open's #string -> nil, instance_method.
- tempfile **39/43**; the 4 left are non-UTF-8 encodings (by design).

Follow-up ideas: release the first anonymous-tempfile handle's FILE* without
closing the shared fd (needs a runtime primitive); emit_kw_flag drops side
effects of an always-true literal; encoding: on File.new(fd).

## zlib and cgi, 2026-12-13 (both merged)

- matz/spinel#14986 zlib **87 -> 100/107**: Inflate/Deflate#set_dictionary
  (deflate names the dict in the header, does not match into it), #params,
  ZStream adler/avail_in/avail_out/data_type/flush_next_out, crc_table,
  RangeError past unsigned long, block forms of Deflate.deflate /
  Inflate.inflate, GzipReader#read(0) "", stored fallback in sp_zlib.c
  (16383-byte blocks, as zlib). Left: 6 byte/size-exact vs libz's dynamic
  Huffman + lazy matching (a project: dynamic Huffman encoder), 1 UTF-16.
- matz/spinel#14990 cgi **6 -> 14/18**: escapeElement/unescapeElement as
  CRuby's (dynamic regexp compiles), unescape encoding arg via
  Encoding.find, implicit to_str / nil TypeError. Left: 4 non-UTF-8.
- Random.new(0).bytes differs from CRuby: by design, not a bug -- spinel's
  PRNG is PCG-XSH-RR, not MT19937 (lib/sp_random.h, docs/limitations.md:
  seeded draws are reproducible within spinel but never CRuby's sequence).
  Specs that compare seeded output with CRuby's can only pass on lengths.

## zlib exact deflate, 2026-12-13 (merged)

- matz/spinel#15053 (branch `stdlib/zlib-exact`, worktree spinel-zexact):
  sp_zlib.c's encoder replaced by a separate implementation of zlib's
  deflate (Gailly/Adler credited): config table, deflate_fast (1-3) and
  lazy deflate_slow (4-9), longest_match, window slide, 16383-symbol
  blocks, trees.c's heap/overflow repair/code-length RLE, stored/fixed/
  dynamic choice, zlib FLG level bits. One-shot output byte-identical to
  libz 1.4 on 224 inputs x levels 1-9 + gzip (first try). zlib **100 ->
  106/107** (left: UTF-16). 12-18% smaller output, libz speed (L6 ~2x old).
- Method that worked: same Ruby program (size + crc32 per level) under
  CRuby and spinel, diffed -- no libz harness needed. Committed test uses
  an LCG (high bits) since spinel's Random is PCG, not CRuby's MT.
- Next if wanted: byte-exact streams with flushes (C-side encoder state
  kept across calls via a native object); level 0 as libz's stored.

Review round on #15053 (CodeRabbit, all answered): CRuby has two gzip
header rules -- Zlib.gzip = GzipWriter's (mtime now, XFL 4 only at level
1, 2 at 9, OS 3), gzip-wrapped Deflate = libz's (mtime 0, XFL 4 below
level 2, 2 at 9, OS 3); window_bits validated as CRuby (8..15, -9..-15,
25..31); piecewise deflate now uses the stream's window. Found: spinel's
inflater accepts distances past the declared window (libz rejects "invalid
distance too far back") -- a follow-up candidate, dropped 2026-12-14: libz's
check depends on CRuby's output-buffer chunks (see the handover).

See docs/handover-zlib-followups.md for the zlib follow-ups (strict inflate
window -- dropped, byte-exact flushed streams -- matz/spinel#15365, level 0 -- matz/spinel#15400) and the verification method.

## zlib streams merged; delegate re-measured, 2026-12-15

- matz/spinel#15365 (byte-exact streams with flushes) and #15400 (level 0
  as libz writes it) are merged. #15365 merged one commit short: its last
  review fix (a `to_int` that does not return an Integer is a TypeError;
  an owed IO flush survives toggling `sync`) is in matz/spinel#15541 (merged 2026-12-18).
  That PR also adds:
  - `data_type`: Deflate's is libz's `detect_data_type`; Inflate's is 0
    before the stream and 64 at its end;
  - CRuby's remaining ZStream accessors: `total_out`, `avail_out` and
    `avail_out=` (on the modelled output buffer), `avail_in` and
    `flush_next_in`, `stream_end?`, `ended?` and `end`;
  - Inflate passing input after the end of the stream through to its
    output buffer.
  With it, `Zlib::Deflate` has all of CRuby's methods. `Zlib::Inflate`
  lacks `add_dictionary`, `sync` and `sync_point?`.
- zlib is **106/107**, unchanged on master f034a994f9 + #15541: no spec
  compares flushed or level-0 bytes. The one failure is a UTF-16LE external
  encoding (by design). The 55 skews are the harness's: the extractor drops
  nested `before` blocks (inflate/finish, deflate/deflate), and some
  gzipreader ungetc/ungetbyte examples fail under CRuby as extracted.
- CodeRabbit asks closed without a change, after comparing with CRuby 4.0.9:
  - a committed native fault-injection test (no package has a test-only
    allocation-failure hook);
  - a retried `GzipWriter#flush` raising BufError (CRuby raises it too and
    loses the bytes, which Spinel keeps);
  - an IO that accepts some bytes and then raises (unrecoverable in both,
    since the exception does not say how many were taken).
- delegate is **50/54** on master f034a994f9, each example as on
  866cbbd527. The STATUS row read 43/54: commit 4fb1c46 in PR #2 updated
  the tsv and the prose but not the table row. Left: 4 refusals (`complain`
  ×2, a `Class.new` superclass, index op-assign through method_missing,
  matz/spinel#15133, since fixed: 51/54).
- ruby/json 2.18.0's suite (`unit-json`) re-measured: **94/154** on master
  f034a994f9 (the row read 6/152, from before spinel's json package; 92 at
  matz/spinel#13368). `tools/unitspec.sh` now honours `SPINEL_DIR` like
  libspec.sh (it always used vendor/spinel, which is empty here).

## socket and net-http merged, 2026-12-18

- matz/spinel#15810 (socket: `Socket::Option`, `ip_address_list`,
  `getnameinfo`, `inspect_sockaddr`) and #15683 (net/http: `Net::HTTPHeader`
  as a module, WebDAV requests, compatibility methods) are merged. On master
  58dd1bce61: socket **571/708** (was 508), net-http **193/287** (was 72;
  the PR said 194).
- Across the 42 scored suites: **3362/3880 (86.6%)**, was 3178 (81.9%).
- matz/spinel#15541 (zlib follow-ups) is merged (baf57dfad7), after its
  data_type test stopped asking Inflate right after `#reset`, whose answer
  depends on the libz version (zlib 1.4: 0, older: 64). zlib is 106/107 on
  master b76a07a32d, unchanged: no spec reaches what it adds.
- ruby/spec is no longer at ~/src/ref/ruby-spec here; spinel's own checkout
  (`build/rubyspec`, at RUBYSPEC_REV 79e2dee) serves as `RUBYSPEC_DIR`.

## Everything merged, all suites re-measured, 2026-12-22

- Merged since the last entry: matz/spinel#16366 (net/http proxies, request
  constants, `HTTPGenericRequest#exec`), #16367 (cli-opts-test logging) and
  #16368 (`rbconfig/sizeof`). No PR of this repo's libraries is open.
- All 47 suites on master 47cf6d477d: **3514/3949 (89.0%)**, was 3362/3880 (86.6%).
  Biggest: net-http 193 -> 267/287, rbconfig 0 -> 25/26. STATUS.md lists the
  rest, and the four examples that went down.
- `Object#extend` on a Hash or an Array (matz/spinel#16373): the narrow form
  was accepted and is matz/spinel#17674. It is what refused 20 of json's
  `common_interface_test`; 16 of them pass with it.
- Compiler bugs found: matz/spinel#17681, #17682, #17686
  (upstream-issues.md 28 to 30).
- Cheapest next: `OpenSSL::KDF.scrypt` (23 examples); `valid_date?` as an
  alias in packages/date (1).

## `Object#extend` merged, 2026-12-23

- matz/spinel#17674 is merged (8aa9369c81) and the issue, #16373, closed.
- unit-json and singleton re-measured on master 5f5c767218: unit-json
  93 -> **110/154**, 16 of them by #17674 and one by the fix of #17686;
  singleton unchanged, 12/14. Total **3531/3949 (89.4%)**.
- matz/spinel#17681, #17682 and #17686 are fixed on master; their examples
  in upstream-issues.md print what CRuby prints.

## `OpenSSL::KDF.scrypt` merged, 2026-12-23

- matz/spinel#17835 is merged (e006c75b2c): `KDF.scrypt` over libcrypto's
  `EVP_PBE_scrypt`, and `OPENSSL_VERSION` / `OPENSSL_VERSION_NUMBER`, which
  the scrypt specs' guard reads first. scrypt alone moved the 23 examples only
  from REJECT to ERROR.
- openssl re-measured on master 9271acaa9c: 94 -> **117/129**, all 23 of them
  scrypt's. Total **3554/3949 (90.0%)**.
- `N:` cannot be a parameter (a constant's name), so the method takes `**opts`
  and raises the missing and unknown keyword errors itself.
- `make gate` stops at `no-bigint-test` on this machine (gcc 16.2.1) on a
  master older than e75ce79073 (matz/spinel#17929): there, run `make -k gate`, then
  `tools/plan_check.sh --from-results build/test-results`, which it skips.
- Cheapest next: `OpenSSL::Digest.new` of a Digest object (5 examples);
  `valid_date?` as an alias in packages/date (1).

## `OpenSSL::Digest.new` of a Digest merged, 2026-12-23

- matz/spinel#17889 is merged (a8b548aaa9). The algorithm argument went
  through `to_s`, so a Digest object was read as its own hex digest. `Digest.new`
  and `HMAC` now share `Digest.algorithm`: a Digest object, or a String by
  `to_str`; a Symbol, a class or nil raises TypeError.
- openssl re-measured on master a8b548aaa9: 117 -> **125/129**, the 8 of
  `digest/initialize`. Total **3562/3949 (90.2%)**.
- Not done: `Digest.new("sha-256")` is refused where CRuby takes it, and `PKey`
  signing still takes its digest through `to_s`. No spec covers them.
- `no-bigint-test`'s failure on this machine is gcc 16, and is
  fixed by matz/spinel#17929 (merged, e75ce79073). At -O2 `-fspeculatively-call-stored-functions`
  makes a call through a stored pointer a direct reference, which keeps unused
  runtime code in the link: the 75 benchmark binaries are 46.6 MB with it and
  30.6 MB without. CI has gcc 15.2, which has no such option. A branch cut
  before the merge still needs the note above on `make -k gate`.
- CI's environment can be had without Docker or root: the Ubuntu base image
  unpacked, and entered with `bwrap --unshare-user --uid 0 --gid 0`.
- Cheapest next: `valid_date?` as an alias in packages/date (1);
  `X509::Store#verify` (2).

## More of each spec extracted, 2026-12-23

- 640 of socket's examples were skew because spinel's `extract.rb` reads a spec
  line by line and drops a block it does not know: `SocketSpecs.each_ip_protocol`
  and other loops around examples, `with_feature`, a `guard` naming
  `platform_is`, an indented `require`. A `before` ended at the first `end` in
  it, and an example's own `ensure` lost its block. `tools/expand_shared.rb` now
  rewrites these first (`rewrite_blocks`), and `tools/mspec_block_caller.rb` has
  mspec's `block_caller`.
- socket 586/719 -> **1038/1651**, stringio 426/478 -> **533/599**, stringscanner
  149/163 -> **219/235**, zlib 106/107 -> **144/147**, syslog 0/0 -> **46/51**.
  Total **4336/5347 (81.1%)**: lower, for the gaps were there and not counted.
- delegate has 2 fewer passes: their `before`, now whole, opens an object's
  singleton class, which spinel refuses.
- `libspec.sh` runs on two cores unless told: `JOBS=20 CORES=0-19` does socket in
  three minutes.
- Next: `TCPSocket.open` with a block (net-http's server), then `recvmsg` and its
  kin, then `Socket::AncillaryData`.

## Sockets, net-http and three small libraries, 2026-12-24

| lib | PR(s) | ruby/spec |
|---|---|---|
| openssl | matz/spinel#18204 (`const_defined?` on a path) | 133/134 -> 134/134 |
| net-http | #18348 (`TCPSocket.open` with a block, which the specs' server calls), #18363 (`Net::HTTP.start` without one), #18390 (small gaps) | 267/364 -> 351/364 |
| socket | #18257 (`Addrinfo`'s sockets), #18348 | 1038/1651 -> 1096/1651 |
| logger | #18426 (`Logger::LogDevice`) | 43/50 -> 50/50 |
| io-wait | #18428 (`IO#wait` in all its forms) | 12/23 -> 23/23 |
| stringio | #18425 (`getch`, `VERSION`) | 533/599 -> 543/599 |

- Total **4510/5347 (84.3%)** on master `98d39ab558`.
- Open: #18427 (`gethostbyname` and `gethostbyaddr`), #18567
  (`recvfrom_nonblock`), #18569 (`recvmsg`, `sendmsg`).
- matz/spinel#18340 (an `instance_method` of a module whose method calls another
  of the module's did not build) is fixed on that master.
- Check a branch as a merge onto master with `ruby tools/gate.rb check-range
  HEAD^1 HEAD`: `make gate` does not run it, and CI does. Build Fluxpinel too,
  which calls some runtime functions itself: `make fluxpinel`.
- Next: `Socket::AncillaryData`, on top of #18569.
- A summary of 23 and 24 December: [2026-12-24-update.md](2026-12-24-update.md).

## Upstream since then, checked 2026-12-26

Read from GitHub and from master `efeaf47fdb`; only socket was measured again since,
on `80763cbdea`.

| PR | what | state |
|---|---|---|
| matz/spinel#18427 | `TCPSocket.gethostbyname`, `Socket.gethostbyaddr` | merged 2026-12-24 |
| #18569 | `recvmsg`, `sendmsg` and their `_nonblock` forms | merged 2026-12-24 |
| #18567 | `recvfrom_nonblock` | closed 2026-12-25 as landed: the method is on master (5a2d64089c), and matz's 376ab432d2 covers the abstract UNIX name case of the test |
| #19382 | `StringIO.allocate` and `initialize`, option conflicts, `print`'s `$_` and `$\` | merged 2026-12-25; stringio 565/599 on the branch, 4 of the 22 new ones from master |
| #18897 | setjmp in a spliced method | closed 2026-12-24, duplicate of #18568 |
| #18896 | `Socket::AncillaryData` | merged 2026-12-28 (786c96ce06) |
| #19231 | `Addrinfo#marshal_dump`, `Marshal` of an `Addrinfo`, `Socket.const_get` | merged 2026-12-28 (eb3838143e) |
| #19346 | `sysaccept`, any `setsockopt` value, an `Addrinfo` as an address | merged 2026-12-27 (b45a4e5f06) |
| #20295 | sockets' `#inspect`, `ENOTCONN` from a socket with no peer, `recvfrom`'s host name | merged 2026-12-29 (1c0ecef82e); socket not re-measured since |

- socket on the branches, each against 1096/1651 on the master of its day:
  #18896 with #18567 and #18569 under it 1392, #19231 1126, #19346 1140. They
  were measured apart, so the gains are not a total. On master with all of them
  it is 1524.
- `Addrinfo` is still no class value (`k = Addrinfo` raises NameError), so a
  program's own `is_a?` is not asked about it.
- #19231 at its last head, a654d6aeba: 343 tests that use sockets, Marshal or
  `const_get` pass, and CI is green. `make gate` and `make wasm-test` were not
  rerun.
- `UDPSocket#recvfrom` and `recvfrom_nonblock` ignored
  `do_not_reverse_lookup = false`: the sender's host was the address, where CRuby
  gives the name. Two examples; fixed by #20295.
- Found on the way, reported as matz/spinel#19905: `K.const_get(:X)` of any class misses an Object
  constant written as `Object::X = 1`, `X, Y = 1, 2` or `X ||= 1`. Fixed on master
  (2b20b18785). Reported and fixed 2026-12-28: `Socket.const_defined?` is false for a constant of
  Object (matz/spinel#20101, 494f97517b), and the NameError of a run-time
  `const_get` has no `receiver` (#20102, efd945f33c).
- Issues: matz/spinel#17682, #17686, #17943 (by #18024) and #18340 (416f2cfea1)
  are fixed. Of the six found with Herb (branch `herb-experiment`), #18898 to
  #18902 are fixed and #18903 is open. Herb's figures for 650b2a0969 are posted
  there (2026-12-28): 73.6 MB of C with the delegator (79.4 MB on a38672b2d5),
  and its version is still refused in `json.rb` without an edit.
- Next: the host name in `recvfrom`'s sender, then the block forms of `Addrinfo`'s
  `connect`, `listen` and `bind` (13 examples).

## random/formatter, pstore, io/console, special globals, 2026-12-30

Four local branches of spinel, each on master 970c08b157 and each gated
(`make -k gate`), pushed to tomash/spinel and opened as matz/spinel#21304
(random-formatter), #21305 (pstore), #21331 (io-console-gaps) and #21310
(globals-lineno-errpos). The one gate failure,
`rbs-test` (`test/rbs/non_ascii_names.rbs`), fails on clean master here too.

| branch | what | measured |
|---|---|---|
| `random-formatter` | package `random`: CRuby 4.0.9's `random/formatter.rb`, included in Random, with forwarders on the class. Compiler: a module written under a path (`module Random::Formatter`) finds its builtin host, and a class of the program's own that includes it too no longer counts as a second host (rbself_module_host_indexed) | 23445 tests pass; ruby/spec `library/random` stays 0/6 (every example `extend`s an Object) |
| `pstore` | package `pstore` (ruby/pstore 0.2.1) and `yaml/store` in the yaml package; package-only, no compiler change | store files go both ways between CRuby and spinel, program objects included |
| `io-console-gaps` | `packages/io/io/console.rb`: echo?, echo=, getpass, iflush/oflush/ioflush (three termios calls in lib/sp_io.c), beep, goto, cursor and its moves, erase_line/screen, clear_screen, scroll_* | tested on a pty against CRuby |
| `globals-lineno-errpos` | `$.` (the runtime's sp_last_lineno, and ARGF's count for Kernel#gets), `$@` (`$!&.backtrace`), `$<` (ARGF), `$>` (`$stdout`, so `$> = $stderr` now redirects) | English 15 -> 21/25 (left: `$;`, `$,`) |

- New in upstream-issues.md: #32 (`File.new` / `File.open` with `**h` takes
  none of its keywords; pstore writes them out at the call) and #33
  (`ARGF.equal?` refused). #31 still reproduces on 970c08b157.
- A package's helper named like an IO method (`def self.mode`, a native
  `flush`) changed what a boxed IO's `respond_to?` answered
  (boxed-arms-check); the io/console helpers take other names.

### 2026-12-31: two of the four merged

- matz/spinel#21305 (pstore, yaml/store) merged 87fc053c45, and #21310
  (`$.`, `$@`, `$<`, `$>`) merged 12b1245dbf, each with its CodeRabbit
  review fixes (#21310: `$. = n` sets ARGF's count and has a value,
  ARGF.read keeps `$.`, `$<` is not shadowed by a program's ARGF, chained
  aliases of a special). Their branches are deleted.
- #21304 (random/formatter) and #21331 (io/console) are open, every review
  thread answered; #21304 gained fixes for rooted (`::Random::X`) and
  nested (`Outer::Random::X`) paths, #21331 for echo=, cursor=, cursor,
  getpass and beep, each checked against CRuby 4.0.9.
- When #21237 (an open File where a path goes) merges, pstore.rb's
  `File.unlink(temp_filename)` hunk can go.
