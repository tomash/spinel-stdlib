# Patches to spinel

Changes to upstream spinel made here, kept as `git format-patch` files on top
of the pinned submodule commit (vendor/spinel stays at upstream so a fresh
clone works). Each one is meant to become a PR to matz/spinel.

```sh
git -C vendor/spinel checkout -b local-patches
git -C vendor/spinel am ../../patches/spinel/*.patch
cd vendor/spinel && taskset -c 0-1 make -j2      # rebuild the package objects
```

| patch | branch (tomash/spinel) | what | status |
|---|---|---|---|
| 0001, 0002 | `stringio-gaps` | stringio: ungetc/ungetbyte, close_read/close_write (+ predicates), lineno=, printf, each_codepoint, write_nonblock, sync=; an encoding of its own for binmode/set_encoding | matz/spinel#12831; 33/33 stringio tests + 78 StringIO corpus tests pass |
| 0003 | `english-gvar-alias` | `alias $NEW $special` resolved at parse time; packages/English (english 0.8.1) | testing |
| 0004 | `strscan-gaps` | strscan: pointer, bol?, size, scan_full, search_full, scan_integer, fixed_anchor?, inspect | not yet compiled |
