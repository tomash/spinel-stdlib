#!/bin/bash
# herb 0.11.3, C extension included, inside a spinel binary.
#   SPINEL_DIR=<built spinel tree> native/build.sh native/parse.rb [spinel flags]
# writes build/<name>. One cc at a time: the C is 70 MB and more, and a
# parallel -O2 build of it ran a 32 GB machine out of memory (on an older
# spinel master; not tried again).
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
: "${SPINEL_DIR:?set SPINEL_DIR to a built spinel tree}"
prog=$(realpath "$1"); shift
out=$here/../build; src=$out/herb-0.11.3
mkdir -p "$out"
if [ ! -f "$out/ready" ]; then
  rm -rf "$src" "$out/gem"; mkdir -p "$src" "$out/gem"
  (cd "$out/gem" && gem fetch herb -v 0.11.3 --platform ruby && tar xf herb-0.11.3.gem)
  tar xzf "$out/gem/data.tar.gz" -C "$src"
  patch -d "$src" -p1 < "$here/herb-0.11.3-spinel.patch"
  command cp -f "$here/spin.toml" "$src/"
  mkdir -p "$src/build/obj"
  (cd "$src" && find src vendor/prism/src -name '*.c' ! -path src/main.c |
    xargs -P2 -I{} sh -c 'cc -O2 -w -fPIC -c -DHERB_EXCLUDE_PRETTYPRINT -DPRISM_EXCLUDE_PRETTYPRINT -DPRISM_EXCLUDE_JSON -DPRISM_EXCLUDE_PACK -Isrc/include -Ivendor/prism/include -Ivendor/prism/src "$1" -o "build/obj/$(echo "$1" | tr / _).o"' _ {} &&
    ar rcs build/libherbcore.a build/obj/*.o)
  "$SPINEL_DIR/bin/spinel-cext-build" --bundle "$src" "$src/build/cext" cc
  # the archives are given with --link below
  grep -v '^__cext_link' "$src/herb/herb.rb" > "$src/lib/herb/herb.rb"
  touch "$out/ready"
fi
"$SPINEL_DIR/bin/spinel" -O 0 --jobs=1 --split-parts=32 -I "$src/lib" \
  --link "$src/build/cext/herb.a" --link "$src/build/libherbcore.a" "$@" \
  "$prog" -o "$out/$(basename "$prog" .rb)"
