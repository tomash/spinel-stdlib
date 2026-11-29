# Patches to spinel

Changes to upstream spinel made here, kept as `git format-patch` files on top
of the pinned submodule commit (vendor/spinel stays at upstream so a fresh
clone works). Each one is meant to become a PR to matz/spinel.

```sh
git -C vendor/spinel checkout -b local-patches
git -C vendor/spinel am ../../patches/spinel/<branch>/*.patch
cd vendor/spinel && taskset -c 0-1 make -j2      # rebuild the package objects
```

One directory per branch of tomash/spinel. The first nine are based on the pinned `862f66d19`, the bigdecimal ones on master `355f03cb3` (`bigdecimal-introspect` on `bigdecimal-special`, `bigdecimal-arith` on `bigdecimal-introspect`).

| branch | what | upstream | tested |
|---|---|---|---|
| `stringio-gaps` | stringio: ungetc/ungetbyte, close_read/close_write (+ predicates), lineno=, printf, each_codepoint, write_nonblock, sync=; an encoding of its own for binmode/set_encoding/set_encoding_by_bom | **merged** matz/spinel#12831 | |
| `english-gvar-alias` | `alias $NEW $special` resolved at parse time (snippets; later ordinary aliases override; dead branches skipped); packages/English | **merged** matz/spinel#12859 | |
| `strscan-gaps` | strscan: pointer, bol?, size, scan_full, search_full, scan_integer, fixed_anchor?, inspect | **merged** matz/spinel#12860 | |
| `file-world-pred-nil` | compiler: File.world_readable?/world_writable? returned from a method answer nil; File.chown / File#chown take a nil id from a variable | matz/spinel#12885 | all six below on master 355f03cb3: 78/78 |
| `pathname-gaps` | pathname: FileTest predicates, chmod/chown/utime, links, fnmatch, each_entry, opendir, mountpoint?, sub, === | matz/spinel#12886 (needs #12885) | 8/8 |
| `zlib-gzip-io` | zlib: GzipReader's IO surface + header fields; GzipWriter's header fields, crc, pos, printf, putc, finish; options; closed errors | matz/spinel#12887 | 9/9 |
| `logger-securerandom-gaps` | logger sev_threshold/with_level; securerandom rand/gen_random | matz/spinel#12888 | 6/6, 17/17 |
| `mutex_m` | new package mutex_m 0.3.0 | matz/spinel#12889 | 1/1 |
| `stringio-reopen-2` | stringio: reopen; a poly reopen boxed when a program class defines one | matz/spinel#12890 | 34/34 + io_reopen_to_io |
| `bigdecimal-special` | bigdecimal: NaN, ±Infinity, -0 in CRuby's default mode; nan?/infinite?/finite?/sign; BigDecimal(Float) without precision | matz/spinel#12891 | 5/5 + ffi_nil_numeric_arg |
| `bigdecimal-introspect` | bigdecimal: exponent, precision, scale, precision_scale, n_significant_digits, split, fix, frac, to_r, to_int, hash/eql? | not yet opened (stacked on #12891) | 6/6 via -I |
| `bigdecimal-arith` | bigdecimal: CRuby's division precision; add/sub/mult/div/quo with digits; div(v), %, modulo, remainder, divmod | not yet opened (stacked) | 7/7 via -I |
