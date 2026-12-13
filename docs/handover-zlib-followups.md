# Handover: zlib follow-ups (2026-12-13)

This picks up where zlib was left. On upstream master (after
matz/spinel#14986, #14990 and #15053) zlib passes **106/107** specs; the
one left needs UTF-16 strings, which Spinel does not have by design. Each
follow-up below is a separate PR. They are listed smallest first and do
not depend on each other.

Code (upstream master, `packages/zlib/`):

- `sp_zlib.c`:
  - inflate: `sp_zlib_inflate` ~911; in pieces `sp_zlib_inflate_part`
    ~1954, with `sp_zlib_out_repeat` ~533 doing back-references.
  - deflate: zlib's algorithm. State is `sp_zd`, the entry is
    `sp_zlib_deflate_into` ~1734, called by one-shot `sp_zlib_deflate`
    ~1824 and by piecewise `sp_zlib_deflate_block` ~1885.
  - level 0 is `sp_zlib_deflate_stored` ~1692.
- `zlib.rb`:
  - `Inflate#blocks` ~404 keeps the window (`WINDOW = 32768`) on the Ruby
    side.
  - `Deflate#flush_output` ~539 and `#block` ~661 write a stream in
    pieces.

## How exactness was verified

This method found every bug quickly, so reuse it:

1. Run the same Ruby program under CRuby 4.0.9 (which links the system
   zlib 1.4) and under Spinel, then diff the output. The program prints the
   size and `Zlib.crc32` of each compressed output, per level, over a
   corpus of files. 224 inputs times levels 1-9 plus gzip all matched on
   the first run.
2. Build the corpus in CRuby: text, binaries (`/usr/bin/ls`, a slice of
   `libc.so.6`), random bytes, long runs, sizes around the 16383-symbol
   block limit and the 32K/64K window, and up to 8 MiB.
3. For a committed test, generate inputs with an LCG and take its **high**
   bits. The low bits repeat, and Spinel's `Random` is PCG, not CRuby's
   MT19937, so seeded `Random` data differs.
4. Write `.expected` files from CRuby. Start a test with
   `# spinel: int64` if its arithmetic passes 2^31.
5. Check a stream's validity with **CRuby's** inflater. Spinel's inflater
   is lenient (see follow-up 1).

## 1. Strict window check in inflate (small)

**What:** libz rejects a back-reference that reaches past the window the
stream declares, with `Zlib::DataError` "invalid distance too far back".
Spinel only rejects a distance past the output so far
(`sp_zlib_out_repeat`: `dist > o->len`).

**Window size:**

- zlib streams: from CMF, `1 << ((cmf >> 4) + 8)`.
- raw and gzip streams: from the `window_bits` given to `Inflate.new`
  (`Zlib.inflate` uses 15).
- libz also rejects a stream whose CMF declares more than the caller's
  `window_bits`. `Inflate#zlib_header` already raises "invalid window size"
  for that.

**Where:**

- Pass the limit into `sp_zlib_inflate` and `sp_zlib_inflate_part` (new
  `native_func` argument), and check it in `sp_zlib_block_code` before
  `sp_zlib_out_repeat`.
- In the piecewise path the history is `window + output`, so the check is
  `dist > limit`, not `dist > history`.

**Test:** take streams CRuby rejects, for example a small-window stream
holding a 1000-byte back-reference (make one by hand, or with the
pre-#15053 bug). Raw deflate `-9` with distances over 512 is an easy case.
Expect the same message as CRuby.

**Watch:**

- Update package tests that stub `Native.inflate*` when the signature
  changes (see `zlib_deflate_finish_retry.rb` for how stubs look).
- Keep `Zlib.inflate` speed; it is one compare per match.

## 2. Byte-exact streams with flushes (medium-large)

**What:** today a stream written in pieces (`Deflate#deflate(...,
SYNC_FLUSH)`, `#flush`, `GzipWriter#flush` / `sync`, `#params`) restarts
the window at each piece. libz keeps the window, the hash chains and the
pending symbols across calls. Each piece is valid and compresses as well,
but the bytes are not libz's.

**Shape:**

- The encoder state `sp_zd` has to live between calls. It needs to be a
  native object owned by `Zlib::Deflate`: a GC-managed handle with a
  finalizer that frees the window/prev/head/sym_buf (look at how other
  packages hold C state, e.g. stringio or strscan).
- Then mirror zlib's `deflate()` around the existing `deflate_slow` /
  `deflate_fast`:
  - `NO_FLUSH` returns with input pending (the `need_more` path; restore
    the `flush == NO_FLUSH` early returns that the one-shot code drops).
  - `SYNC_FLUSH` flushes the block, then writes the empty stored block
    (`_tr_stored_block(NULL, 0, 0)`).
  - `FULL_FLUSH` is the same as `SYNC_FLUSH`, then clears the hash.
  - `FINISH` is the end.
  - `PARTIAL_FLUSH` and `Z_BLOCK` (`_tr_align`) can be left out unless
    asked for.
- `params` mid-stream follows libz's `deflateParams`: flush with
  `Z_BLOCK` when the function changes, then swap the config.
- `set_dictionary` primes the window (`deflateSetDictionary` inserts the
  dictionary's strings into the hash). With that, the dictionary is
  actually used, not just named in the header.

**Inputs arrive in pieces too:** CRuby feeds each `deflate` call's input
whole. `fill_window` reads `min(avail_in, more)`, so reading from a
growing input buffer must keep the same `lookahead` / `insert` sequence
libz sees.

**Verify:** for each flush mode, compare against CRuby with the same
differential method, using a sequence of `(chunk, flush)` calls.
`GzipWriter` with `sync = true` is the user-visible case.

**Watch:**

- Memory per live `Deflate` is about 200 KB at the defaults, which is
  libz's too.
- The Ruby side currently keeps `@buf` until a flush. With state in C,
  `<<` can feed the encoder directly.

## 3. Level 0 as libz writes it (small, low value)

**What:** libz level 0 (`deflate_stored`) sizes its stored blocks by the
output space the caller gives (`avail_out`) and by `pending_buf_size`.
CRuby grows its output buffer in its own steps (zstream's
`ZSTREAM_INITIAL_BUFSIZE` 1024, then `ZSTREAM_AVAIL_OUT_STEP_*`), so the
block boundaries depend on CRuby internals.

**Shape:**

- Replay CRuby's buffer growth to get the same `avail_out` sequence, and
  port zlib 1.2.12+'s `deflate_stored`. Verify with the differential
  corpus at level 0; the bodies currently differ, while headers already
  match.
- Only worth doing if a spec or a user compares level-0 bytes; none does
  today.

## Not follow-ups (by design)

- UTF-16 / non-UTF-8 strings (the last zlib spec): Spinel's strings are
  UTF-8 or binary.
- Seeded `Random` differing from CRuby: PCG, documented in spinel's
  `docs/limitations.md`.
- `Deflate.new`'s `mem_level` and `strategy` are accepted and ignored.
  memLevel 8 and the default strategy are what CRuby uses unless told
  otherwise; FILTERED, HUFFMAN_ONLY, RLE and FIXED would each be a small
  addition to `sp_zlib_deflate_into` if wanted.
