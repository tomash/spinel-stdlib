#!/bin/bash
# The generator and the package, against the herb gem on CRuby.
#   [SPINEL_DIR=<built spinel>] test/run.sh        (needs `gem install herb`)
# --update rewrites the generated files and the expected output, from CRuby.
set -u
cd "$(dirname "$0")"; root=$(cd ../../.. && pwd)
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
fails=0
check() { if cmp -s "$2" "$3"; then echo "ok   $1"; else echo "FAIL $1"; diff "$2" "$3" | head -20; fails=$((fails + 1)); fi; }
gen=../exe/herb-templates

if [ "${1:-}" = --update ]; then
  $gen -m Pages -o generated/pages.rb templates
  $gen -o "$tmp/none.rb" errors 2> errors/expected.txt
  for t in herb_templates_*.rb; do ruby -I .. "$t" > "$t.expected"; done
fi

$gen -m Pages -o "$tmp/pages.rb" templates; check "generated/pages.rb is current" generated/pages.rb "$tmp/pages.rb"
$gen -o "$tmp/none.rb" errors 2> "$tmp/errors"; [ $? = 1 ] && [ ! -e "$tmp/none.rb" ] || { echo "FAIL errors: exit status or output"; fails=$((fails + 1)); }
check "errors" errors/expected.txt "$tmp/errors"
# the gem's own answer: each template's source, untouched, given to eval
ruby -I .. support/oracle.rb > "$tmp/oracle"; check "render, eval of herb's own source" herb_templates_render.rb.expected "$tmp/oracle"
for t in herb_templates_*.rb; do
  ruby -I .. "$t" > "$tmp/cruby"; check "$t, CRuby" "$t.expected" "$tmp/cruby"
  "$root/tools/spinel" "$t" -o "$tmp/bin" > "$tmp/log" 2>&1 || cat "$tmp/log"
  "$tmp/bin" > "$tmp/spinel"; check "$t, spinel" "$t.expected" "$tmp/spinel"; rm -f "$tmp/bin"
done
[ $fails = 0 ]
