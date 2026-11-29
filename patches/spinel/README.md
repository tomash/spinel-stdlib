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
| `stringio-gaps` | stringio: ungetc/ungetbyte, close_read/close_write (+ predicates), lineno=, printf, each_codepoint, write_nonblock, sync=; an encoding of its own for binmode/set_encoding/set_encoding_by_bom; merged with master | **merged** matz/spinel#12831 (47d64a642) | 32/32 stringio pkg tests, 78 StringIO corpus tests (pre-merge) |
| `english-gvar-alias` | `alias $NEW $special` resolved at parse time (snippets; later ordinary aliases override; dead branches skipped); packages/English | **merged** matz/spinel#12859 (95783ebb9) | English test + 4 global-alias corpus tests |
| `strscan-gaps` | strscan: pointer, bol?, size, scan_full, search_full, scan_integer, fixed_anchor?, inspect (byte previews) | **merged** matz/spinel#12860 (be72722fb) | 24/24 strscan pkg tests |
| `zlib-gzip-io` | zlib: GzipReader's IO surface + header fields; GzipWriter's header fields, crc, pos, printf, putc, finish; options; closed errors | pending PR | 9/9 zlib pkg tests |
| `pathname-gaps` | pathname: FileTest predicates, chmod/chown/utime, links, fnmatch, each_entry, opendir, mountpoint?, sub, === | pending PR (needs `file-world-pred-nil`) | 7/8 (world_writable? needs the compiler fix) |
| `file-world-pred-nil` (on master) | compiler: File.world_readable?/world_writable? returned from a method answer nil | pending PR | building |
| `logger-securerandom-gaps` | logger sev_threshold/with_level; securerandom rand/gen_random | pending PR | securerandom 17/17; logger 3/6 (the other 3 hit reopen's old C name, fixed since) |
| `mutex_m` | new package mutex_m 0.3.0 | pending PR | 1/1 |
| `stringio-reopen` (on `stringio-gaps`) | stringio: reopen | pending PR | building |
