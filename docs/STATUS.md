# Status

Every row is one run on upstream spinel master `47cf6d477d` (2026-12-22), with
this repo's `packages/` on the require path; ipaddr runs under
`--int-overflow=promote` (9/29 in the default mode, by design). matrix ran with
`RUBYSPEC_OPT=-O0`, and so did bigdecimal: at -O2 gcc takes over a minute on
each matrix example. unit-json and singleton are from master `5f5c767218`
(2026-12-23), after matz/spinel#17674. The suites the wider extraction changed
(bigdecimal, cgi, delegate, erb, etc, find, matrix, random, rbconfig,
stringscanner, syslog, tempfile, uri, yaml, zlib) are from master `0f1c7227bf` (2026-12-23), and count examples the rows
before that date left out as skew, so the two do not compare. openssl,
logger and io-wait are from master `98d39ab558`
(2026-12-24), after matz/spinel#18204, #18257, #18348, #18363, #18390, #18425,
#18426 and #18428. socket is from master `80763cbdea` (2026-12-28), after
#18427, #18569, #18567's `recvfrom_nonblock`, #18896, #19346 and #19231, and before
#20295 (merged 2026-12-29). stringio and net-http are from master `a38672b2d5`
(2026-12-27), with CRuby 4.0.7 as the oracle. CRuby 4.0.9 is the oracle elsewhere; ruby/spec at spinel's `RUBYSPEC_REV` (79e2dee), shared
examples inlined (`tools/expand_shared.rb`). unit-json is ruby/json 2.18.0's
own suite through `tools/unit_lite`. Every pull request from this repo to
matz/spinel is merged, or was closed without merging, but for #20334 (2026-12-29).

Score = pass / (pass + fail + reject + error). Harness skew (CRuby itself
fails the extracted program) is left out. Regenerate the table with
`ruby tools/status.rb`. The per-example rows are in `status/*.tsv`.

## Scoreboard

<!-- generated: ruby tools/status.rb -->
| suite | scored | pass | fail | reject | error | skew | pass % |
|---|---:|---:|---:|---:|---:|---:|---:|
| English | 25 | 15 | 4 | 6 | 0 | 1 | 60% |
| abbrev | 0 | 0 | 0 | 0 | 0 | 2 | - |
| base64 | 26 | 24 | 2 | 0 | 0 | 0 | 92% |
| bigdecimal | 316 | 285 | 5 | 20 | 6 | 47 | 90% |
| cgi | 20 | 15 | 1 | 0 | 4 | 40 | 75% |
| csv | 33 | 33 | 0 | 0 | 0 | 0 | 100% |
| date | 259 | 256 | 2 | 1 | 0 | 1 | 99% |
| datetime | 144 | 141 | 1 | 0 | 2 | 33 | 98% |
| delegate | 57 | 49 | 0 | 8 | 0 | 17 | 86% |
| digest | 117 | 117 | 0 | 0 | 0 | 12 | 100% |
| erb | 50 | 22 | 2 | 14 | 12 | 5 | 44% |
| etc | 43 | 42 | 0 | 1 | 0 | 7 | 98% |
| find | 1 | 1 | 0 | 0 | 0 | 2 | 100% |
| getoptlong | 9 | 9 | 0 | 0 | 0 | 18 | 100% |
| io-wait | 23 | 23 | 0 | 0 | 0 | 5 | 100% |
| ipaddr | 29 | 29 | 0 | 0 | 0 | 0 | 100% |
| logger | 50 | 50 | 0 | 0 | 0 | 5 | 100% |
| matrix | 342 | 339 | 3 | 0 | 0 | 7 | 99% |
| monitor | 12 | 11 | 0 | 1 | 0 | 0 | 92% |
| net-http | 364 | 359 | 3 | 2 | 0 | 15 | 99% |
| observer | 8 | 8 | 0 | 0 | 0 | 0 | 100% |
| open3 | 0 | 0 | 0 | 0 | 0 | 4 | - |
| openssl | 134 | 134 | 0 | 0 | 0 | 39 | 100% |
| openstruct | 30 | 18 | 5 | 7 | 0 | 2 | 60% |
| optionparser | 4 | 4 | 0 | 0 | 0 | 0 | 100% |
| pathname | 58 | 54 | 1 | 2 | 1 | 13 | 93% |
| pp | 0 | 0 | 0 | 0 | 0 | 3 | - |
| prime | 64 | 63 | 1 | 0 | 0 | 4 | 98% |
| random | 6 | 0 | 0 | 6 | 0 | 2 | 0% |
| rbconfig | 28 | 28 | 0 | 0 | 0 | 3 | 100% |
| resolv | 2 | 0 | 0 | 0 | 2 | 4 | 0% |
| securerandom | 39 | 36 | 0 | 1 | 2 | 3 | 92% |
| shellwords | 7 | 7 | 0 | 0 | 0 | 0 | 100% |
| singleton | 14 | 12 | 0 | 2 | 0 | 0 | 86% |
| socket | 1651 | 1524 | 29 | 35 | 63 | 56 | 92% |
| stringio | 599 | 567 | 19 | 3 | 10 | 73 | 95% |
| stringscanner | 235 | 219 | 3 | 12 | 1 | 5 | 93% |
| syslog | 51 | 46 | 2 | 1 | 2 | 27 | 90% |
| tempfile | 45 | 41 | 4 | 0 | 0 | 0 | 91% |
| time | 6 | 4 | 0 | 0 | 2 | 1 | 67% |
| timeout | 7 | 7 | 0 | 0 | 0 | 0 | 100% |
| tmpdir | 2 | 2 | 0 | 0 | 0 | 8 | 100% |
| unit-json | 154 | 110 | 7 | 13 | 24 | 19 | 71% |
| uri | 91 | 89 | 0 | 0 | 2 | 10 | 98% |
| weakref | 9 | 3 | 2 | 3 | 1 | 0 | 33% |
| yaml | 36 | 30 | 0 | 2 | 4 | 30 | 83% |
| zlib | 147 | 144 | 3 | 0 | 0 | 15 | 98% |

<details><summary><b>English</b>: top reasons</summary>

- 6 × `REJECT: unsupported global variable read`
- 4 × `FAIL: assertion failed`

</details>

<details><summary><b>base64</b>: top reasons</summary>

- 2 × `FAIL: assertion failed`

</details>

<details><summary><b>bigdecimal</b>: top reasons</summary>

- 18 × `REJECT: unsupported eval of a runtime string is not supported by AOT compilation (define the code `
- 5 × `FAIL: assertion failed`
- 3 × `ERROR: N`
- 1 × `ERROR: integer overflow parsing "N`
- 1 × `ERROR: integer overflow parsing "N" (RangeError)`
- 1 × `ERROR: undefined method 'coerce' for an instance of Rational (NoMethodError)`
- 1 × `REJECT: unsupported arithmetic`
- 1 × `REJECT: unsupported call 'instance_method'`

</details>

<details><summary><b>cgi</b>: top reasons</summary>

- 1 × `ERROR: MSPEC-FAIL: expected #<Encoding:ISO-N-N>, got #<Encoding:BINARY (ASCII-NBIT)>`
- 1 × `ERROR: MSPEC-FAIL: expected #<Encoding:Shift_JIS>, got #<Encoding:UTF-N>`
- 1 × `ERROR: String#encode from UTF-N to ISO-N-N: spinel has UTF-N, ASCII-NBIT and US-ASCII only (NotIm`
- 1 × `ERROR: uninitialized class variable @@accept_charset in CGI (NameError)`
- 1 × `FAIL: assertion failed`

</details>

<details><summary><b>date</b>: top reasons</summary>

- 2 × `FAIL: assertion failed`
- 1 × `REJECT: Class.new(String) without a block is not supported yet (the call makes its class at run ti`

</details>

<details><summary><b>datetime</b>: top reasons</summary>

- 1 × `ERROR: Rational out of sp_int range (RangeError)`
- 1 × `ERROR: integer overflow in * (RangeError)`
- 1 × `FAIL: assertion failed`

</details>

<details><summary><b>delegate</b>: top reasons</summary>

- 5 × `REJECT: unsupported singleton class on arbitrary object`
- 2 × `REJECT: unsupported call 'complain'`
- 1 × `REJECT: Class.new with a non-constant superclass is not supported; use a constant superclass`

</details>

<details><summary><b>erb</b>: top reasons</summary>

- 11 × `ERROR: /tmp/claude-N/-home-tomek-Vaults-personal-projects/cNeNc-N-NedN-Nea-NeNcaNcNeNde/scratchpa`
- 8 × `REJECT: undefined local variable or method 'binding' for main (NameError)`
- 3 × `REJECT: unsupported eval of a runtime string is not supported by AOT compilation (define the code `
- 2 × `FAIL: assertion failed`
- 2 × `REJECT: unsupported method_defined? (needs a compile-time-known class and literal method name)`
- 1 × `ERROR: undefined method 'def_method' for an instance of ERB (NoMethodError)`
- 1 × `REJECT: singleton method that needs a self, on a receiver that is not one user-class instance`

</details>

<details><summary><b>etc</b>: top reasons</summary>

- 1 × `REJECT: unsupported multiple assignment index target non-array/hash`

</details>

<details><summary><b>matrix</b>: top reasons</summary>

- 3 × `FAIL: assertion failed`

</details>

<details><summary><b>monitor</b>: top reasons</summary>

- 1 × `REJECT: unsupported call 'synchronize'`

</details>

<details><summary><b>net-http</b>: top reasons</summary>

- 3 × `FAIL: assertion failed`
- 2 × `REJECT: unsupported call 'instance_method'`

</details>

<details><summary><b>openstruct</b>: top reasons</summary>

- 5 × `FAIL: assertion failed`
- 2 × `REJECT: class OpenStructSub < OpenStruct`
- 2 × `REJECT: unsupported call 'test'`
- 1 × `REJECT: unsupported call 'instance_method'`
- 1 × `REJECT: unsupported call 'marshal_load'`
- 1 × `REJECT: unsupported call 'private_instance_methods'`

</details>

<details><summary><b>pathname</b>: top reasons</summary>

- 2 × `REJECT: error: incompatible type for argument N of ‘sp_String_append_bin’`
- 1 × `ERROR: spinel: Kernel#public_methods is not supported (NotImplementedError)`
- 1 × `FAIL: assertion failed`

</details>

<details><summary><b>prime</b>: top reasons</summary>

- 1 × `FAIL: assertion failed`

</details>

<details><summary><b>random</b>: top reasons</summary>

- 6 × `REJECT: cannot load such file `

</details>

<details><summary><b>resolv</b>: top reasons</summary>

- 2 × `ERROR: wrong number of arguments (given N, expected N) (ArgumentError)`

</details>

<details><summary><b>securerandom</b>: top reasons</summary>

- 1 × `ERROR: /home/tomek/worktrees/spinel-measure/packages/securerandom/securerandom.rb:N:in 'SecureRan`
- 1 × `ERROR: integer overflow in << (RangeError)`
- 1 × `REJECT: cannot be built`

</details>

<details><summary><b>singleton</b>: top reasons</summary>

- 2 × `REJECT: dup or clone of a Class or Module (a new anonymous copy of it)`

</details>

<details><summary><b>socket</b>: top reasons</summary>

- 29 × `FAIL: assertion failed`
- 8 × `ERROR: no implicit conversion of nil into String (TypeError)`
- 6 × `ERROR: IO#set_encoding to ISO-N-N: spinel's Strings are UTF-N or ASCII-NBIT (NotImplementedError)`
- 6 × `REJECT: Socket.tcp with a block, a local address or options; use TCPSocket.new(host, port)`
- 5 × `ERROR: undefined method 'connect' for an instance of Addrinfo (NoMethodError)`
- 4 × `ERROR: undefined method 'recv_nonblock' for an instance of Socket (NoMethodError)`
- 4 × `ERROR: undefined method 'send_io' for an instance of UNIXSocket (NoMethodError)`
- 4 × `REJECT: a String operand given a value of another class, which no conversion keeps in its const ch`
- 4 × `REJECT: unsupported call 'connect_from'`
- 4 × `REJECT: unsupported call 'connect_to'`
- 3 × `ERROR: MSPEC-DONE pass=N fail=N`
- 3 × `ERROR: no implicit conversion from nil to integer (TypeError)`

</details>

<details><summary><b>stringio</b>: top reasons</summary>

- 19 × `FAIL: assertion failed`
- 8 × `ERROR: /home/tomek/projects-builds/spinel-stdlib/build/wt-master/packages/stringio/stringio.rb:N:`
- 3 × `REJECT: cannot trace to one `
- 2 × `ERROR: not modifiable string (IOError)`

</details>

<details><summary><b>stringscanner</b>: top reasons</summary>

- 6 × `REJECT: Class.new(String) without a block is not supported yet (the call makes its class at run ti`
- 4 × `REJECT: unsupported call 'instance_method'`
- 3 × `FAIL: assertion failed`
- 1 × `ERROR: String#encode from UTF-N to UTF-NBE: spinel has UTF-N, ASCII-NBIT and US-ASCII only (NotIm`
- 1 × `REJECT: undefined method 'must_C_version' for a Class`
- 1 × `REJECT: unsupported native method 'sp_StringScanner_concat' argument N (declared  '<<'`

</details>

<details><summary><b>syslog</b>: top reasons</summary>

- 2 × `FAIL: assertion failed`
- 1 × `ERROR: undefined method 'LOG_MASK' for module Syslog::Constants (NoMethodError)`
- 1 × `ERROR: undefined method 'LOG_UPTO' for module Syslog::Constants (NoMethodError)`
- 1 × `REJECT: unsupported call 'const_defined?'`

</details>

<details><summary><b>tempfile</b>: top reasons</summary>

- 4 × `FAIL: assertion failed`

</details>

<details><summary><b>time</b>: top reasons</summary>

- 1 × `ERROR: undefined method 'isoN' for class '#<Class:Time>' (NameError)`
- 1 × `ERROR: undefined method 'rfcN' for class '#<Class:Time>' (NameError)`

</details>

<details><summary><b>unit-json</b>: top reasons</summary>

- 14 × `ERROR: String#encode from UTF-N to UTF-NBE: spinel has UTF-N, ASCII-NBIT and US-ASCII only (NotIm`
- 7 × `FAIL: assertion failed`
- 3 × `REJECT: cannot trace to one `
- 2 × `REJECT: undefined method 'stress' for a Class`
- 2 × `REJECT: unsupported eval of a runtime string is not supported by AOT compilation (define the code `
- 1 × `ERROR: MSPEC-FAIL: expected N, got N`
- 1 × `ERROR: MSPEC-FAIL: expected a kind of EncodingError, got NilClass`
- 1 × `ERROR: String#encode from UTF-N to UTF-N: spinel has UTF-N, ASCII-NBIT and US-ASCII only (NotImpl`
- 1 × `ERROR: integer overflow parsing "N" (RangeError)`
- 1 × `ERROR: source sequence is illegal/malformed utf-N (JSON::GeneratorError)`
- 1 × `ERROR: undefined method '_dump_default_options' for module JSON (NoMethodError)`
- 1 × `ERROR: undefined method 'create_id=' for module JSON (NoMethodError)`

</details>

<details><summary><b>uri</b>: top reasons</summary>

- 1 × `ERROR: cannot store Array into an Array[String]: a typed array holds one kind of element (TypeErr`
- 1 × `ERROR: private method 'URI' called for module Kernel (NoMethodError)`

</details>

<details><summary><b>weakref</b>: top reasons</summary>

- 3 × `REJECT: error: invalid operands to binary == `
- 2 × `FAIL: assertion failed`
- 1 × `ERROR: undefined method 'weakref_alive?' for nil (NoMethodError)`

</details>

<details><summary><b>yaml</b>: top reasons</summary>

- 3 × `ERROR: /tmp/claude-N/-home-tomek-Vaults-personal-projects/cNeNc-N-NedN-Nea-NeNcaNcNeNde/scratchpa`
- 2 × `REJECT: undefined method 'parse' for a Class`
- 1 × `ERROR: undefined method 'load_stream' for module Psych (NoMethodError)`

</details>

<details><summary><b>zlib</b>: top reasons</summary>

- 3 × `FAIL: assertion failed`

</details>

## Reading it

Across the 44 scored suites: **4970/5347 (92.9%)** on 2026-12-28, was 4510 on
2026-12-24: socket 1096 -> 1524, stringio 543 -> 567, net-http 351 -> 359.

Two socket examples that passed fail now (`ipsocket-recvfrom` 009 and 012), and
the old passes were wrong. `UDPSocket#recvfrom` answers the address where
`do_not_reverse_lookup = false` asks for the host name, and it did before too.
`Socket.getaddrinfo` had the same fault, so the two sides agreed until
matz/spinel#18427 fixed `getaddrinfo`. Not reported yet.

Before the extraction took in more examples (2026-12-23), across 42 suites: **3562/3949 (90.2%)**, was 3362/3880 (86.6%) on 2026-12-18.

Up since then: unit-json 94 -> 110 of 154 (`Object#extend` on a Hash,
matz/spinel#17674), net-http 193 -> 267 of 287, rbconfig 0/19 -> 25/26, date
243 -> 256, socket 571/708 -> 586/719, yaml 12/15 -> 27/31, openssl 89/106 ->
125/129 (`KDF.scrypt`, matz/spinel#17835; `Digest.new`, #17889), stringio 421/466 -> 426/478, datetime 138 -> 141. Where the scored
count grew, more examples now run under CRuby as extracted. 17 socket
examples (`local_address`, `remote_address`, `gethostbyname`) that passed
left the score the other way: CRuby itself fails them on the machine this
was measured on.

Down, all from changes in spinel, none from a package here:

* singleton 14 -> 12: `dup` / `clone` of a class is refused at compile time now.
* date's `valid_civil?` example: `Date.method(:valid_civil?)` no longer equals
  `Date.method(:valid_date?)`, which packages/date writes as two methods
  where CRuby has an alias. The answers are right.

syslog, pp, random, open3 and abbrev score nothing: CRuby 4.0.9 itself fails
every extracted example (abbrev and syslog are no longer default gems; the
others need mspec helpers the harness lacks).

Where the next points are:

* **socket** (1524/1651): the server helpers `accept_loop`, `tcp_server_*`,
  `udp_server_*` and `unix_server_*` (21), the block forms of `Addrinfo`'s
  `bind`, `connect`, `connect_from`, `connect_to` and `listen` (13),
  `Socket.tcp` and `Socket.unix` with a block or options (8), `set_encoding` to
  ISO-8859-1 (6, by design), `recv_nonblock` (5), `send_io` (4), and the host
  name in `recvfrom`'s sender (2).
* **net-http** (359/364): `each_name` and its kin (3), `instance_method` (2). The
  8 C compile errors are gone (matz/spinel#18568).
* **random** (0/6): `require 'random/formatter'` does not load.
* **yaml** (30/36): `Psych.parse` (2).
* **time** (4/6): `Time.method(:rfc822)` / `:iso8601` (2).
* **etc** (42/43): matz/spinel#15670 (merged) added
  uname, sysconf, confstr, the SC_/CS_/PC_ constants, systmpdir, sysconfdir
  and getpwent/getgrent. The one left is a getlogin spec the compiler
  rejects (a multiple assignment to an index target).
* **erb** (22/50): `binding` (8 rejects), template eval (3) -- by design,
  unless a compile-time path for `result_with_hash` is added.
* **openstruct** (18/30): subclassing OpenStruct, `delete_field`,
  `marshal_load`.
* **cgi** (15/20): ISO-8859-1 / Shift_JIS (3, by design), `@@accept_charset`
  (1), and one failure not looked into.
* **stringio** (567/599, with matz/spinel#19382): `set_encoding` errors (8), a
  string that is not modifiable in `ungetbyte` (2), `printf` rejects (3), and 19
  failures.
* **bigdecimal** (285/316): `eval` of a runtime string (18, by design),
  Integers past 64 bits (5), `exception: false`
  (by design), `instance_method`, US-ASCII `to_s`; matz/spinel#15680
  (merged; no spec score changed) gives Numeric subclasses, BigDecimal among them,
  CRuby's abs2/real/imag/div/divmod/step and the rest.
* **unit-json** (110/154): UTF-16/32 `String#encode` (15), by design for now;
  `JSON::Ext::Parser`, `JSON::GenericObject`, `JSON.create_id=`.

## Not measured yet

ruby/spec `library/`: coverage, drb, expect, fiddle, irb, mkmf, net-ftp,
objectspace, readline, ripper, rubygems, thread, win32ole (most have no
spinel counterpart). Upstream suites: csv, psych, openssl, zlib, digest.

```sh
REF_RUBY=~/.asdf/installs/ruby/4.0.9/bin/ruby SPINEL_DIR=<spinel checkout> \
  RUBYSPEC_DIR=<spinel>/build/rubyspec JOBS=14 CORES=0-15 tools/libspec.sh <lib>...
ruby tools/status.rb
```

## Method surface (static)

`SPINEL_DIR=<spinel> ruby tools/surface.rb` on master `47cf6d477d`, CRuby
4.0.9: public methods CRuby has that the package does not define, by name
across the package. Time is core, compiled by spinel itself, so its row
overcounts; so does BigDecimal's (Numeric's methods) and Prime's.

```
StringIO                     1 of  63 missing  pread
StringScanner                1 of  47 missing    | self.: must_C_version
Zlib                         2 of  10 missing    | self.: adler32_combine crc32_combine
Zlib::Deflate                0 of  23 missing  
Zlib::Inflate                2 of  24 missing  add_dictionary sync_point?
Zlib::GzipReader             3 of  39 missing  external_encoding unused  | self.: zcat
Zlib::GzipWriter             0 of  26 missing  
Digest::SHA256               0 of  19 missing  
Digest::MD5                  0 of  19 missing  
Digest::SHA1                 0 of  19 missing  
Set                          0 of  58 missing  
Pathname                     2 of 101 missing  sysopen  | self.: mktmpdir
Date                         0 of 102 missing  
DateTime                     0 of 107 missing  
Time                        64 of  77 missing  + - <=> asctime ceil ctime day deconstruct_keys dst? eql? floor friday? getgm getlocal getutc gmt? gmt_offset gmtime gmtoff hash hour inspect isdst localtime mday min mon monday? month nsec round saturday? sec strftime subsec sunday? thursday? to_a to_date to_datetime  | self.: at gm local mktime now utc
BigDecimal                  25 of  89 missing  === _dump abs2 angle arg conj conjugate denominator fdiv i imag imaginary integer? magnitude numerator phase polar real real? rect rectangular singleton_method_added step to_c  | self.: _load
IPAddr                       0 of  46 missing  
URI::Generic                 0 of  57 missing  
URI::HTTP                    0 of  54 missing  
Logger                       0 of  32 missing  
CSV                         53 of  82 missing  binmode binmode? close close_read close_write closed? convert converters encoding eof eof? external_encoding fcntl field_size_limit fileno flock flush force_quotes? fsync header_convert header_converters internal_encoding ioctl isatty line max_field_size path pid pos pos= reopen return_headers? seek skip_blanks? skip_lines stat sync sync= tell to_i  | self.: def_delegator def_delegators def_instance_delegator def_instance_delegators delegate generate_lines instance instance_delegate table
Shellwords                   0 of   7 missing  
SecureRandom                 0 of  12 missing  
Base64                       0 of   6 missing  
Etc                          0 of  19 missing  
Prime                        4 of  73 missing  _dump  | self.: _load instance method_added
Prime::PseudoPrimeGenerator   0 of   9 missing
```
