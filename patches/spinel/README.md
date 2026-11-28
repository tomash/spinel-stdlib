# Patches to spinel

Changes to upstream spinel made here, kept as `git format-patch` files on top
of the pinned submodule commit (vendor/spinel stays at upstream so a fresh
clone works). Each one is meant to become a PR to matz/spinel.

```sh
git -C vendor/spinel checkout -b local-patches
git -C vendor/spinel am ../../patches/spinel/<branch>/*.patch
cd vendor/spinel && taskset -c 0-1 make -j2      # rebuild the package objects
```

One directory per branch of tomash/spinel, each based on the pinned `862f66d19`.

| branch | what | upstream | tested |
|---|---|---|---|
| `stringio-gaps` | stringio: ungetc/ungetbyte, close_read/close_write (+ predicates), lineno=, printf, each_codepoint, write_nonblock, sync=; an encoding of its own for binmode/set_encoding/set_encoding_by_bom | matz/spinel#12831 | 32/32 stringio pkg tests, 78 StringIO corpus tests |
| `english-gvar-alias` | `alias $NEW $special` resolved at parse time (class_eval snippets too); packages/English (english 0.8.1); limitations.md | matz/spinel#12859 | English test + 4 global-alias corpus tests |
| `strscan-gaps` | strscan: pointer, bol?, size, scan_full, search_full, scan_integer, fixed_anchor?, inspect | matz/spinel#12860 | 24/24 strscan pkg tests |
| `zlib-gzip-io` | zlib: GzipReader's IO surface + header fields; GzipWriter's header fields, crc, pos, printf, putc, finish | not yet | testing |
| `stringio-reopen` (on `stringio-gaps`) | stringio: reopen | not yet | not yet compiled |
