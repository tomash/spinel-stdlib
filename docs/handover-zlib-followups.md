# Handover: zlib follow-ups (2026-12-13)

This picks up where zlib was left. On upstream master (after
matz/spinel#14986, #14990 and #15053) zlib passes **106/107** specs; the
one left needs UTF-16 strings, which Spinel does not have by design. Each
follow-up below is a separate PR. They are listed smallest first and do
not depend on each other. Follow-up 1 was dropped on 2026-12-14 (see
its section for why).

**Closed (2026-12-15).** Follow-ups 2 and 3 merged as matz/spinel#15365 and
#15400. Their last review fixes, and the rest of CRuby's ZStream
accessors, are in matz/spinel#15541 (merged 2026-12-18):
- a flush mode's `to_int` must return an Integer;
- an IO flush that GzipWriter owes stays owed when `sync` is toggled;
- `data_type` (libz's `detect_data_type`; Inflate's 0 / 64);
- `total_out`, `avail_out` / `avail_out=`, `avail_in` / `flush_next_in`;
- `stream_end?`, `ended?` and `end`;
- Inflate passing input after the end of the stream through to its output
  buffer.

With #15541, every Deflate and Inflate method CRuby has is defined except
`Inflate#add_dictionary`, `#sync` and `#sync_point?`. The code locations
below are from before #15365; the deflate side has since moved into a
native `Zlib::DeflateState`.

Code (upstream master before #15365, `packages/zlib/`):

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

## 1. Window check in inflate: dropped (2026-12-14)

The plan here was to reject a back-reference past the stream's window, as
libz does with "invalid distance too far back". Probing CRuby 4.0.9 and
reading ruby/zlib v3.2.3's `zstream_run_func` showed the plan was wrong,
so Spinel's inflater stays lenient (it only rejects a distance past the
start of the output).

**What libz really checks:**

- The limit is the caller's `window_bits`, not the header's CINFO.
  `Inflate.new(15)` accepts a zlib stream whose header declares a 512-byte
  window. CINFO is used only when `window_bits` is 0, and a CINFO above
  `window_bits` is "invalid window size" (already done in
  `Inflate#zlib_header`).
- The check is not `dist > window`. It is a memory-safety check: a match
  may reach back over the window **plus everything the current `inflate()`
  call has written**. CRuby calls `inflate()` once per output-buffer chunk
  (1024 bytes, then `max(len / 2, 2048)` capped at 16384 per call; a fresh
  buffer per `Inflate#inflate` call). So with `window_bits` -9:
  - a 600-byte distance inside a 650-byte output is accepted (one chunk);
  - a 1000-byte distance at offset 1000 with a 50-byte match fails, but
    only for the part of the match past the 1024 boundary. `#inflate`
    returns 1024 bytes and `#finish` raises.

**Why it was dropped:**

- Matching CRuby means replaying its buffer growth, which is CRuby
  internals (as in follow-up 3), and splitting matches at chunk boundaries.
- A plain `dist > 1 << window_bits` rule would reject streams CRuby
  decodes, which is worse than today's leniency.
- It can only matter for `Zlib::Inflate.new(wb)` with `wb` below 15 (or 0
  with a small CINFO) fed a stream written with a bigger window. With 15
  (`Zlib.inflate`, `gunzip`, `GzipReader`) 32768 is already the largest
  distance deflate can encode.

**Related quirk, not copied:** when `Inflate#inflate` fills its output
buffer exactly as the input runs out, CRuby returns only that buffer
(e.g. 1024 bytes) and the rest comes out of the next call or `#finish`.
Spinel returns all of it at once.

## 2. Byte-exact streams with flushes (medium-large)

**Status:** merged as matz/spinel#15365 (2026-12-15; branch
`zlib-deflate-stream`). 805 differential scenarios match CRuby; the level-0
transitions came with #15400. CRuby's output buffer is modelled for the
doubled empty block.
The notes below are the plan it followed.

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
- Output space matters at one edge: if `avail_out` runs out right as a
  `SYNC_FLUSH`/`FULL_FLUSH` marker is written, the repeat call writes a
  second empty stored block (zlib.h asks for `avail_out` > 6 to avoid it).
  CRuby's buffer chunks (see follow-up 1) decide when that happens.

## 3. Level 0 as libz writes it (small, low value)

**Status:** merged as matz/spinel#15400 (2026-12-15), stacked on #15365: a port
of zlib 1.4's `deflate_stored` run call by call against #15365's model of
CRuby's buffer (one-shot `Zlib.gzip` is CRuby's two runs, NO_FLUSH then
FINISH). 92 level-0 scenarios and a 98-size sweep match CRuby.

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
