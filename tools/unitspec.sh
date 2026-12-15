#!/bin/bash
# unitspec.sh -- measure spinel against a library's own test-unit/minitest suite.
#
# Usage: tools/unitspec.sh SUITE [SUITE...]
#
# A suite is tools/unit_lite/suites/SUITE.rb (its prelude: requires + the
# suite's own TestCase helpers) plus the test files listed on its first
# `# files:` line, relative to ~/src/ref (pinned checkouts, see docs/STATUS.md).
# tools/unit_lite/extract.rb makes one program per test method; spinel's
# rubyspec run.sh classifies each (PASS/FAIL/REJECT/ERROR, HARNESS-SKEW when
# CRuby itself fails the extracted form).
set -u
ROOT=$(cd "$(dirname "$0")/.." && pwd)
SP="${SPINEL_DIR:-$ROOT/vendor/spinel}"
REF="${REF_DIR:-$HOME/src/ref}"
REF_RUBY="${REF_RUBY:-$HOME/.asdf/installs/ruby/4.0.7/bin/ruby}"
JOBS="${JOBS:-2}"
CORES="${CORES:-0-1}"
WORK="${WORK:-$ROOT/build/unit}"
mkdir -p "$WORK" "$ROOT/status"
for suite in "$@"; do
  pre="$ROOT/tools/unit_lite/suites/$suite.rb"
  [ -f "$pre" ] || { echo "unitspec: no suite prelude $pre" >&2; continue; }
  files=$(sed -nE 's/^# files: *//p' "$pre" | head -1)
  ex="$WORK/ex-$suite"; rm -rf "$ex"
  ( cd "$REF" && "$REF_RUBY" "$ROOT/tools/unit_lite/extract.rb" "$pre" "$ex" $files ) > "$WORK/extract-$suite.log" 2>&1 ||
    { echo "unitspec[$suite]: extraction failed"; cat "$WORK/extract-$suite.log"; continue; }
  ( cd "$SP" && REF_RUBY="$REF_RUBY" RUBYSPEC_JOBS="$JOBS" SPINEL="${SPINEL:-$ROOT/tools/spinel}" GATE_CACHE="${GATE_CACHE:-0}" \
      taskset -c "$CORES" bash tools/rubyspec/run.sh "$ex" "$ROOT/status/unit-$suite.tsv" ) > "$WORK/run-$suite.log" 2>&1
  printf '%-14s %s\n' "$suite" "$(grep '^rubyspec:' "$WORK/run-$suite.log" | sed 's/^rubyspec: //')"
done
