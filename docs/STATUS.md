# Status

Spinel `ab24fa741` (upstream master, 2026-12-01); prime with matz/spinel#13226; matrix on master 13ec4862e (#13339 merged) + matz/spinel#13448; delegate on master 00fe4ed18 (2026-12-12; the package landed from matz/spinel#13509). digest on master c2a490c1f + matz/spinel#14314 ; securerandom (#14324, merged) and tempfile (#14323, merged) on master a687c61c2; securerandom 36/39 on master 0d263cc65 + matz/spinel#14741 + matz/spinel#14745 (type clones #14657/#14727; re-measured after the harness learned to inline constants-only shared/*.rb files and add mspec tmp/touch; other suites not re-measured since). cgi, csv, date, erb, etc, getoptlong, ipaddr, open3, time, uri first measured on master 00fe4ed18 (2026-12-11); csv 33/33 (matz/spinel#14820, merged) and ipaddr 29/29 under --int-overflow=promote (matz/spinel#14819, merged; 9/29 in the default mode, by design), 2026-12-12. CRuby 4.0.9 is the oracle;
ruby/spec at spinel's `RUBYSPEC_REV` (79e2dee), shared examples inlined (`tools/expand_shared.rb`).
Score = pass / (pass + fail + reject + error). Harness skew (CRuby itself
fails the extracted program) is left out. Regenerate the table with
`ruby tools/status.rb`. The per-example rows are in `status/*.tsv`.

## Scoreboard

<!-- generated: ruby tools/status.rb -->
| suite | scored | pass | fail | reject | error | skew | pass % |
|---|---:|---:|---:|---:|---:|---:|---:|
| abbrev | 0 | 0 | 0 | 0 | 0 | 2 | - |
| base64 | 26 | 24 | 2 | 0 | 0 | 0 | 92% |
| bigdecimal | 271 | 257 | 5 | 2 | 7 | 74 | 95% |
| cgi | 18 | 6 | 2 | 0 | 10 | 41 | 33% |
| csv | 33 | 22 | 3 | 0 | 8 | 0 | 67%
| date | 259 | 243 | 13 | 3 | 0 | 1 | 94% |
| delegate | 54 | 20 | 1 | 27 | 6 | 20 | 37% |
| digest | 117 | 117 | 0 | 0 | 0 | 12 | 100% |
| English | 25 | 10 | 6 | 9 | 0 | 1 | 40% |
| erb | 48 | 22 | 2 | 12 | 12 | 7 | 46% |
| etc | 29 | 19 | 2 | 1 | 7 | 8 | 66% |
| find | 1 | 1 | 0 | 0 | 0 | 2 | 100% |
| getoptlong | 9 | 9 | 0 | 0 | 0 | 18 | 100% |
| ipaddr | 29 | 9 | 1 | 0 | 19 | 0 | 31%
| logger | 1 | 1 | 0 | 0 | 0 | 54 | 100% |
| matrix | 340 | 336 | 4 | 0 | 0 | 9 | 99% |
| observer | 8 | 8 | 0 | 0 | 0 | 0 | 100% |
| open3 | 0 | 0 | 0 | 0 | 0 | 4 | - |
| openstruct | 30 | 16 | 5 | 9 | 0 | 2 | 53% |
| pathname | 54 | 51 | 1 | 0 | 2 | 17 | 94% |
| prime | 64 | 63 | 1 | 0 | 0 | 4 | 98% |
| securerandom | 39 | 36 | 0 | 1 | 2 | 3 | 92% |
| shellwords | 7 | 7 | 0 | 0 | 0 | 0 | 100% |
| singleton | 14 | 14 | 0 | 0 | 0 | 0 | 100% |
| stringio | 455 | 392 | 27 | 23 | 13 | 67 | 86% |
| stringscanner | 163 | 145 | 7 | 11 | 0 | 107 | 89% |
| tempfile | 43 | 37 | 6 | 0 | 0 | 2 | 86% |
| time | 6 | 4 | 0 | 2 | 0 | 1 | 67% |
| unit-json | 152 | 6 | 8 | 111 | 27 | 19 | 4% |
| uri | 91 | 89 | 0 | 0 | 2 | 10 | 98% |
| weakref | 9 | 3 | 2 | 3 | 1 | 0 | 33% |
| zlib | 107 | 87 | 11 | 1 | 8 | 55 | 81% |

<details><summary><b>English</b>: top reasons</summary>

- 9 × `REJECT: unsupported global variable read`
- 6 × `FAIL: assertion failed`

</details>

<details><summary><b>base64</b>: top reasons</summary>

- 2 × `FAIL: assertion failed`

</details>

<details><summary><b>bigdecimal</b>: top reasons</summary>

- 5 × `FAIL: assertion failed`
- 3 × `ERROR: N`
- 1 × `ERROR: BigDecimal(..., exception: false) is not supported by Spinel's bigdecimal (ArgumentError)`
- 1 × `ERROR: integer overflow parsing "N`
- 1 × `ERROR: integer overflow parsing "N" (RangeError)`
- 1 × `ERROR: undefined method 'coerce' for an instance of Rational (NoMethodError)`
- 1 × `REJECT: unsupported arithmetic`
- 1 × `REJECT: unsupported call 'instance_method'`

</details>

<details><summary><b>delegate</b>: top reasons</summary>

- 23 × `REJECT: unsupported superclass expression (DelegateClass(X) as a superclass)`
- 2 × each `ERROR: undefined method` `public_methods` / `protected_methods` (on the boxed target) / `methods` (on nil: the extractor drops `before :all`)
- 2 × `REJECT: unsupported call 'complain'`
- 1 × `REJECT: Class.new with a non-constant superclass is not supported`
- 1 × `REJECT: unsupported index operator assignment`
- 1 × `FAIL: assertion failed` (private_methods)

</details>

<details><summary><b>matrix</b>: top reasons</summary>

- 4 × `FAIL: assertion failed`

</details>

<details><summary><b>openstruct</b>: top reasons</summary>

- 5 × `FAIL: assertion failed`
- 2 × `REJECT: class OpenStructSub < OpenStruct`
- 2 × `REJECT: unsupported call 'delete_field'`
- 2 × `REJECT: unsupported call 'test'`
- 1 × `REJECT: unsupported call 'instance_method'`
- 1 × `REJECT: unsupported call 'marshal_load'`
- 1 × `REJECT: unsupported call 'private_instance_methods'`

</details>

<details><summary><b>pathname</b>: top reasons</summary>

- 1 × `ERROR: spinel: Kernel#public_methods is not supported (NotImplementedError)`
- 1 × `ERROR: spinel: Module#private_instance_methods is not supported (NotImplementedError)`
- 1 × `FAIL: assertion failed`

</details>

<details><summary><b>prime</b>: top reasons</summary>

- 1 × `FAIL: assertion failed`

</details>

<details><summary><b>securerandom</b>: top reasons</summary>

- 1 × `ERROR: SecureRandom.random_number answers a Float for an Integer bound below N, which is not modelled (NotImplementedError)` (documented divergence)
- 1 × `ERROR: integer overflow in << (RangeError)` (Bignum bound, default int mode)
- 1 × `REJECT: cannot be built`

</details>

<details><summary><b>stringio</b>: top reasons</summary>

- 27 × `FAIL: assertion failed`
- 14 × `REJECT: Class#allocate on a class whose instances are a native struct (StringIO, a package's nativ`
- 6 × `ERROR: StringIO#set_encoding(UTF-NBE): spinel's Strings are UTF-N or ASCII-NBIT (NotImplementedEr`
- 5 × `REJECT: unsupported global variable read`
- 4 × `REJECT: unsupported call 'instance_method'`
- 2 × `ERROR: StringIO#set_encoding(EUC-JP): spinel's Strings are UTF-N or ASCII-NBIT (NotImplementedErr`
- 2 × `ERROR: not modifiable string (IOError)`
- 1 × `ERROR: MSPEC-FAIL: expected "example\nfor ", got "for StringIO#gets"`
- 1 × `ERROR: StringIO.new's keyword options (mode:, binmode:, ...) are not supported here: pass the mod`
- 1 × `ERROR: stack level too deep (SystemStackError)`

</details>

<details><summary><b>stringscanner</b>: top reasons</summary>

- 7 × `FAIL: assertion failed`
- 5 × `REJECT: Class.new(String) without a block is not supported yet (the call makes its class at run ti`
- 4 × `REJECT: unsupported call 'instance_method'`
- 1 × `REJECT: undefined method 'must_C_version' for a Class`
- 1 × `REJECT: unsupported native method 'sp_StringScanner_concat' argument N (declared  '<<'`

</details>

<details><summary><b>tempfile</b>: top reasons</summary>

- 6 × `FAIL: assertion failed`

</details>

<details><summary><b>unit-json</b>: top reasons</summary>

- 47 × `REJECT: class SubOpenStruct < OpenStruct`
- 19 × `REJECT: Object#extend is not supported by AOT compilation`
- 11 × `ERROR: uninitialized constant Coder (NameError)`
- 11 × `REJECT: unsupported call 'generate'`
- 8 × `FAIL: assertion failed`
- 8 × `REJECT: undefined method 'state' for a Class`
- 7 × `REJECT: unsupported call 'parse'`
- 3 × `ERROR: String#encode from UTF-N to UTF-NBE: spinel has UTF-N, ASCII-NBIT and US-ASCII only (NotIm`
- 3 × `ERROR: uninitialized constant State (NameError)`
- 3 × `REJECT: unsupported call operator write (unsupported receiver/attr)`
- 2 × `ERROR: undefined method 'new' for class JSONGeneratorTest::SpinelAnonClassN (NoMethodError)`
- 2 × `REJECT: cannot trace to one `

</details>

<details><summary><b>weakref</b>: top reasons</summary>

- 3 × `REJECT: error: invalid operands to binary == `
- 2 × `FAIL: assertion failed`
- 1 × `ERROR: undefined method 'weakref_alive?' for nil (NoMethodError)`

</details>

<details><summary><b>zlib</b>: top reasons</summary>

- 11 × `FAIL: assertion failed`
- 1 × `ERROR: undefined method 'adler' for an instance of Zlib::Deflate (NoMethodError)`
- 1 × `ERROR: undefined method 'avail_in' for an instance of Zlib::Deflate (NoMethodError)`
- 1 × `ERROR: undefined method 'avail_out' for an instance of Zlib::Deflate (NoMethodError)`
- 1 × `ERROR: undefined method 'flush_next_out' for an instance of Zlib::Inflate (NoMethodError)`
- 1 × `ERROR: undefined method 'params' for an instance of Zlib::Deflate (NoMethodError)`
- 1 × `ERROR: undefined method 'set_dictionary' for an instance of Zlib::Deflate (NoMethodError)`
- 1 × `ERROR: undefined method 'set_dictionary' for an instance of Zlib::Inflate (NoMethodError)`
- 1 × `ERROR: uninitialized constant Zlib::ASCII (NameError)`
- 1 × `REJECT: undefined method 'crc_table' for a Class`

</details>


## Reading it

All rows are one run on upstream master `ab24fa741` (2026-12-01), except
unit-json (an older run, below). Many "skew" counts are large: the extracted
form fails under CRuby too (a fixture or helper the extractor drops, or
`require` of a gem the oracle lacks), so those examples leave the score.

* **stringio** (392/455): after matz/spinel#12831, #12890 and #13099. What is
  left: `StringIO.allocate` (14 rejects), `$\`/`$/` assignment (7) and
  `instance_method` (4) -- compiler limits; non-UTF-8 encodings (8); about 30
  one-offs in `initialize`, `open`, `seek`, `readpartial`, `ungetbyte`.
* **prime** (63/64): `packages/prime` with matz/spinel#13226 (the class-side
  `each` gets its arguments). The one failure compares two Method objects.
* **stringscanner** (145/163): after matz/spinel#12860. Left: `Class.new(String)`
  and `instance_method` rejects, a few assertions.
* **bigdecimal** (257/271): the 14 left are 5 Integers past 64 bits, 1
  `exception: false` (refused by design), 2 `instance_method`, 1 arithmetic
  reject, 2 US-ASCII `to_s`, 3 core interplay (`Rational#coerce`,
  `Time.at`), 1 `clone` alias check.
* **matrix** (336/340): `packages/matrix` (matz/spinel#13339, merged) with the
  eigen/LUP follow-up matz/spinel#13448. Left: 4 assertions --
  `Matrix.private_methods(false)` lacks `:new`, `I` / `unit` not the same
  Method as `identity` (2), and `Matrix.build(2, 1).each { 1 }`, fixed by
  matz/spinel#13440 + #13446.
* **delegate** (20/54, was 7 on dfcb5b443 + #13509): `packages/delegate`
  (Ruby 4.0.9's delegate.rb 0.6.1, marked changes) on master 00fe4ed18.
  Block forwarding through `method_missing` works (#12853, #12854 and #13496
  closed); `SimpleDelegator.new([3, 1, 2]).max` and `map { }` run. `method`,
  `frozen?`/`clone`/`dup`, marshal and `send` now pass. Left: the 24
  `delegate_class/*` examples, all `DelegateClass(X)` (23 as a superclass in
  the fixture, 1 `Class.new(dcls)` of a local); `public_methods` /
  `protected_methods` on the boxed target (4); `nil.methods` (2: the
  extractor drops `before :all`'s `@simple = ...; class << @simple`, so the
  target is nil, whose `methods` CRuby answers and spinel lacks); two
  `complain` warnings; `@delegate[0] += 2`; one `private_methods` assertion.
  The 20 skew are the harness's: 17 use `mock` / `should_receive`, which
  mspec_lite lacks, and 3 are that same lost `before :all`.
  The extractor prunes the unused `DelegateClass` fixture from `delegator/*`
  examples, so only `delegate_class/*` waits on the compiler.
* **digest** (0/37): errors to be looked at.
* **unit-json**: ruby/json 2.18.0's own suite through `tools/unit_lite`, an
  older run (before the extractor pruned guarded fixture classes). JSON work
  is on the `json-hybrid` branch.

## Not measured yet

ruby/spec `library/`: yaml, etc, openssl, date, datetime, socket, uri, cgi,
csv, erb, ipaddr, time, timeout, tmpdir. Upstream suites: psych, openssl,
zlib, digest.

```sh
REF_RUBY=~/.asdf/installs/ruby/4.0.9/bin/ruby SPINEL_DIR=<spinel checkout> \
  RUBYSPEC_DIR=<spinel>/build/rubyspec JOBS=6 CORES=0-5 tools/libspec.sh <lib>...
ruby tools/status.rb
```

## Method surface (static)

`ruby tools/surface.rb` (CRuby 4.0.7): public methods CRuby has that the package does not define. This includes `patches/spinel/0001`. Time is core, compiled by spinel itself, and Prime's class-level Enumerable comes from `class << self; include Enumerable`, so their rows overcount.

```
StringIO                     4 of  63 missing  fcntl pread reopen syswrite
StringScanner               11 of  47 missing  beginning_of_line? bol? fixed_anchor? inspect pointer pointer= scan_full scan_integer search_full size  | self.: must_C_version
Zlib                         3 of  10 missing    | self.: adler32_combine crc32_combine crc_table
Zlib::Deflate               14 of  23 missing  adler avail_in avail_out avail_out= data_type end ended? flush_next_in flush_next_out params reset set_dictionary stream_end? total_out
Zlib::Inflate               16 of  24 missing  add_dictionary adler avail_in avail_out avail_out= data_type end ended? flush_next_in flush_next_out reset set_dictionary stream_end? sync sync_point? total_out
Zlib::GzipReader            31 of  39 missing  comment crc each each_byte each_char eof external_encoding getbyte getc gets level lineno lineno= mtime orig_name os_code pos readbyte readchar readline readpartial rewind sync sync= 
Zlib::GzipWriter            17 of  26 missing  comment comment= crc level mtime mtime= orig_name orig_name= os_code pos printf putc sync sync= tell to_io  | self.: wrap
Digest::SHA256               0 of  19 missing  
Digest::MD5                  0 of  19 missing  
Digest::SHA1                 0 of  19 missing  
Set                          5 of  58 missing  + < <= > >=
Pathname                    35 of 101 missing  === birthtime blockdev? chardev? chmod chown each_entry executable_real? fnmatch fnmatch? grpowned? lchmod lchown lutime make_link make_symlink mountpoint? opendir owned? pipe? readab
Date                         0 of 102 missing  
DateTime                     0 of 107 missing  
BigDecimal                  64 of  89 missing  % ** === _decimal_shift _dump abs2 add angle arg clone conj conjugate denominator div divmod dup eql? exponent fdiv finite? fix frac hash i imag imaginary infinite? integer? magnitude
IPAddr                       0 of  46 missing  
URI::Generic                 0 of  57 missing  
URI::HTTP                    0 of  54 missing  
Logger                       3 of  32 missing  sev_threshold sev_threshold= with_level
CSV                         58 of  82 missing  binmode binmode? close close_read close_write closed? convert converters encoding eof eof? external_encoding fcntl field_size_limit fileno flock flush force_quotes? fsync header_conve
Shellwords                   0 of   7 missing  
SecureRandom                 2 of  12 missing    | self.: gen_random rand
Base64                       0 of   6 missing  
Etc                         11 of  19 missing    | self.: confstr endgrent endpwent getgrent getpwent setgrent setpwent sysconf sysconfdir systmpdir uname
Prime::PseudoPrimeGenerator   0 of   9 missing  
```
