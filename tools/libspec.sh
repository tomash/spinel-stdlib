#!/bin/bash
# libspec.sh -- measure spinel against ruby/spec's library/ specs.
#
# Usage: tools/libspec.sh LIB [LIB...]        (LIB = a dir under ruby/spec/library)
#
# Reuses spinel's own ruby/spec harness (vendor/spinel/tools/rubyspec), after
# tools/expand_shared.rb inlines the shared examples it would drop:
# extract.rb splits each spec file into one program per `it`, run.sh compiles
# and runs each under spinel and classifies it (PASS / FAIL / REJECT / ERROR /
# HARNESS-SKEW = CRuby itself fails the extracted form).
#
# extract.rb drops every `require` line (core specs need none). Library specs
# do, so the library's own top-level requires (`require 'zlib'`, from its spec
# and fixture files) are put back at the head of each extracted example.
#
# Results: status/<lib>.tsv (one row per example) + a summary line per lib.
#
# ONLY_RE=<regex>: only the examples whose name matches (e.g. '^(ungetc|close)_'),
# written to status/<lib>.only.tsv instead.
#
# Env: RUBYSPEC_DIR (default ~/src/ref/ruby-spec, pinned to spinel's
# RUBYSPEC_REV), SPINEL_DIR (spinel checkout, default vendor/spinel), REF_RUBY (CRuby 4.0), JOBS (default 2), CORES (taskset list,
# default 0-1 -- the machine runs hot).
set -u
ROOT=$(cd "$(dirname "$0")/.." && pwd)
SP="${SPINEL_DIR:-$ROOT/vendor/spinel}"
SPEC="${RUBYSPEC_DIR:-$HOME/src/ref/ruby-spec}"
REF_RUBY="${REF_RUBY:-$HOME/.asdf/installs/ruby/4.0.9/bin/ruby}"
JOBS="${JOBS:-2}"
CORES="${CORES:-0-1}"
WORK="${WORK:-$ROOT/build/libspec}"
mkdir -p "$WORK" "$ROOT/status"

for lib in "$@"; do
  src="$SPEC/library/$lib"
  [ -d "$src" ] || { echo "libspec: no such library spec dir: $src" >&2; continue; }
  ex="$WORK/ex-$lib"
  rm -rf "$ex"
  # shared examples (it_behaves_like) inlined first: extract.rb has no notion of them
  "$REF_RUBY" "$ROOT/tools/expand_shared.rb" "$src" "$WORK/src-$lib" >/dev/null 2>"$WORK/expand-$lib.err" ||
    { echo "libspec[$lib]: shared-example expansion failed (see $WORK/expand-$lib.err)"; continue; }
  "$REF_RUBY" "$SP/tools/rubyspec/extract.rb" "$WORK/src-$lib" "$ex" >/dev/null 2>"$WORK/extract-$lib.err" ||
    { echo "libspec[$lib]: extraction failed (see $WORK/extract-$lib.err)"; continue; }
  # the library's own requires: plain `require 'x'` at column 0, not the spec helper
  reqs=$(grep -rhE "^require ['\"][^'\"]+['\"]" "$src" --include='*.rb' |
         grep -vE "spec_helper|mspec" | sed -E "s/^require ['\"]([^'\"]+)['\"].*/require \"\1\"/" | sort -u)
  if [ -n "$reqs" ]; then
    for f in "$ex"/*.rb; do
      { printf '%s\n' "$reqs"; cat "$f"; } > "$f.tmp" && mv "$f.tmp" "$f"
    done
  fi
  # the requires expand_shared.rb kept from being dropped, as they were
  sed -i -E "s/^(\s*)\((require ['\"][^'\"]+['\"])\)/\1\2/" "$ex"/*.rb
  # mspec's block_caller and TIME_TOLERANCE, only where an example names one
  for f in $(grep -lE '\b(blocks_caller\?|TIME_TOLERANCE)' "$ex"/*.rb); do
    { cat "$ROOT/tools/mspec_block_caller.rb"; cat "$f"; } > "$f.tmp" && mv "$f.tmp" "$f"
  done
  # mspec's temp-file helpers, only where an example names one
  for f in $(grep -lE '\b(tmp|touch|rm_r)[ (]' "$ex"/*.rb); do
    { cat "$ROOT/tools/mspec_tmp.rb"; cat "$f"; } > "$f.tmp" && mv "$f.tmp" "$f"
  done
  out="$ROOT/status/$lib.tsv"
  only=""
  if [ -n "${ONLY_RE:-}" ]; then
    only="$WORK/only-$lib.list"
    ls "$ex" | sed 's/\.rb$//' | grep -E "$ONLY_RE" > "$only"
    out="$ROOT/status/$lib.only.tsv"
  fi
  ( cd "$SP" && RUBYSPEC_ONLY="$only" REF_RUBY="$REF_RUBY" RUBYSPEC_JOBS="$JOBS" SPINEL="${SPINEL:-$ROOT/tools/spinel}" GATE_CACHE="${GATE_CACHE:-0}" \
      taskset -c "$CORES" bash tools/rubyspec/run.sh "$ex" "$out" ) > "$WORK/run-$lib.log" 2>&1
  printf '%-14s %s\n' "$lib" "$(grep '^rubyspec:' "$WORK/run-$lib.log" | sed 's/^rubyspec: //')"
done
