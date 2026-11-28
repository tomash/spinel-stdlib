# Patches to spinel

Changes to upstream spinel made here, kept as `git format-patch` files on top
of the pinned submodule commit (vendor/spinel stays at upstream so a fresh
clone works). Each one is meant to become a PR to matz/spinel.

```sh
git -C vendor/spinel checkout -b local-patches
git -C vendor/spinel am ../../patches/spinel/*.patch
cd vendor/spinel && taskset -c 0-1 make -j2      # rebuild the package objects
```

| patch | what | measured |
|---|---|---|
| 0001 | stringio: ungetc/ungetbyte, close_read/close_write (+ predicates), lineno=, printf, each_codepoint, encoding readers, set_encoding_by_bom, binmode, sync=, write_nonblock | ruby/spec library/stringio, before/after in docs/STATUS.md |
