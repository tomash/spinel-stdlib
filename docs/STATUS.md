# Status

Spinel `862f66d19` (upstream master, 2026-11-28). CRuby 4.0.7 is the oracle.
Score = pass / (pass + fail + reject + error). Harness skew (CRuby itself
fails the extracted program) is left out. Regenerate the table with
`ruby tools/status.rb`. The per-example rows are in `status/*.tsv`.

## Scoreboard

<!-- generated: ruby tools/status.rb -->
| suite | scored | pass | fail | reject | error | skew | pass % |
|---|---:|---:|---:|---:|---:|---:|---:|
| prime | 64 | 50 | 1 | 0 | 13 | 4 | 78% |
| stringio.before | 319 | 141 | 32 | 27 | 119 | 34 | 44% |
| stringio.only | 79 | 56 | 14 | 0 | 9 | 1 | 71% |
| stringscanner | 143 | 113 | 6 | 11 | 13 | 127 | 79% |
| unit-json | 152 | 6 | 8 | 111 | 27 | 19 | 4% |

<details><summary><b>prime</b>: top reasons</summary>

- 13 × `ERROR: undefined method 'each' for class Prime (NoMethodError)`
- 1 × `FAIL: assertion failed`

</details>

<details><summary><b>stringio.before</b>: top reasons</summary>

- 32 × `FAIL: assertion failed`
- 17 × `ERROR: undefined method 'reopen' for an instance of StringIO (NoMethodError)`
- 15 × `ERROR: undefined method 'set_encoding_by_bom' for an instance of StringIO (NoMethodError)`
- 14 × `REJECT: error: ‘sp_StringIO_pool_head’ undeclared `
- 12 × `ERROR: undefined method 'ungetc' for an instance of StringIO (NoMethodError)`
- 9 × `ERROR: private method 'printf' called for an instance of StringIO (NoMethodError)`
- 9 × `ERROR: undefined method 'close_read' for an instance of StringIO (NoMethodError)`
- 9 × `ERROR: undefined method 'close_write' for an instance of StringIO (NoMethodError)`
- 8 × `ERROR: undefined method 'set_encoding' for an instance of StringIO (NoMethodError)`
- 7 × `ERROR: undefined method 'each_codepoint' for an instance of StringIO (NoMethodError)`
- 6 × `ERROR: undefined method 'external_encoding' for an instance of StringIO (NoMethodError)`
- 5 × `ERROR: no block given (yield) (LocalJumpError)`

</details>

<details><summary><b>stringio.only</b>: top reasons</summary>

- 14 × `FAIL: assertion failed`
- 7 × `ERROR: no block given (yield) (LocalJumpError)`
- 2 × `ERROR: not modifiable string (IOError)`

</details>

<details><summary><b>stringscanner</b>: top reasons</summary>

- 6 × `FAIL: assertion failed`
- 5 × `ERROR: undefined method 'search_full' for an instance of StringScanner (NoMethodError)`
- 5 × `REJECT: Class.new(String) without a block is not supported yet (the call makes its class at run ti`
- 4 × `ERROR: undefined method 'scan_full' for an instance of StringScanner (NoMethodError)`
- 4 × `REJECT: unsupported call 'instance_method'`
- 2 × `ERROR: undefined method 'beginning_of_line?' for an instance of StringScanner (NoMethodError)`
- 2 × `ERROR: undefined method 'size' for an instance of StringScanner (NoMethodError)`
- 1 × `REJECT: undefined method 'must_C_version' for a Class`
- 1 × `REJECT: unsupported native method 'sp_StringScanner_concat' argument N (declared  '<<'`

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

## Reading it

* **stringio.before**: the full ruby/spec `library/stringio` against
  upstream's StringIO. Of the 119 errors, most are NoMethodErrors for
  methods StringIO doesn't have. **stringio.only** is the 80 examples of
  the methods `patches/spinel/0001` adds, re-run with the patch's first
  commit applied: 56 pass, 14 fail, 9 error (before: 5 pass, 2 fail, 72
  error). Upstream as matz/spinel#12831.
* These runs predate `tools/expand_shared.rb`: without it the shared
  examples were never extracted (library/stringio has 522 examples with
  them, 353 without). Re-runs will count them.
* **unit-json**: ruby/json 2.18.0's own suite through `tools/unit_lite`.
  This run used the extractor before it pruned guarded fixture classes (the
  47 `SubOpenStruct` rejects). Re-running it is on the list. The remaining
  rejects: test setup that calls `obj.extend` (refused by design) and the
  JSON surface that is codegen in spinel (`JSON::State`, `JSON::Parser`,
  `JSON::Coder`, generate/parse options).
* **prime**: ruby/spec `library/prime` against `packages/prime` (shared examples
  inlined): 50 pass, 1 fail, 13 error. All 13 errors are matz/spinel#12861, and
  the package now works around it.
* **stringscanner**: upstream's strscan, before matz/spinel#12860, and before the
  chained-predicate rewrite (hence 127 skew): 113 of 143. All 13 errors are
  the methods #12860 adds.

* **bigdecimal**: ruby/spec `library/bigdecimal` (shared examples inlined, 271
  examples plus 74 harness-skew). Master before matz/spinel#12897: 0 pass
  (every file requires `bigdecimal/util`; status/bigdecimal.before.tsv). After
  #12897: 230. After #12905 and #12909 (upstream master, 2026-11-29):
  **257 pass**, 5 fail, 2 reject, 7 error (status/bigdecimal.tsv). The 14 left:
  - 5 need an Integer past 64 bits (`to_i`, `to_r`, `ceil`, `floor`,
    `remainder` via `truncate` of 1e100-sized values): Spinel's Integer does
    not grow by default;
  - 1 is `exception: false`, refused by design (it would make every
    `BigDecimal()` result nilable);
  - 2 are `instance_method` (refused) and one "unsupported arithmetic" reject;
  - 2 want `to_s` in US-ASCII encoding;
  - 3 are core interplay: `Rational#coerce` with a BigDecimal (2),
    `Time.at(BigDecimal)` (1);
  - 1 checks `clone` is an alias of `dup`.

## Not measured yet

ruby/spec `library/`: strscan, digest, zlib, yaml, etc, base64,
securerandom (queued), openssl, date, datetime, socket, uri,
cgi, csv, erb, logger, pathname, tempfile, ipaddr, matrix (no package),
delegate (no package). Upstream suites: psych (needs a prunable suite
prelude: its helpers use `Psych.parse(...).transform` and
`Visitors::YAMLTree`), openssl, zlib, digest.

At about 15 s per example on 2 cores at 1.8 GHz, the whole list is a long
background job:

```sh
tools/libspec.sh stringscanner digest zlib yaml etc base64 securerandom openssl date datetime bigdecimal
tools/unitspec.sh json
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
