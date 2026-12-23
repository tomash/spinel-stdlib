# spinel-stdlib

Filling in Ruby's standard library for [spinel](https://github.com/matz/spinel),
the whole-program Ruby → C compiler, and measuring how much of it already
works.

Spinel compiles Ruby to C ahead of time, so a library written in plain Ruby
compiles to native code like any other part of the program. Anything that
needs `eval`, per-object method tables or runtime reflection gets rewritten
into a form fixed at compile time, or dropped.

* [docs/RESEARCH.md](docs/RESEARCH.md): what spinel already ships (about 50
  bundled packages), what's missing, and where Rubinius fits
* [docs/PLAN.md](docs/PLAN.md): the tiers and their order
* [docs/STATUS.md](docs/STATUS.md): the scoreboard against ruby/spec and
  upstream test suites
* [docs/upstream-issues.md](docs/upstream-issues.md): compiler bugs found on
  the way, each with a minimal repro

## Layout

```
vendor/spinel/        upstream spinel (git submodule, pinned)
packages/<name>/      new packages, in upstream's package format
tools/spinel          spinel with packages/* on the require path
tools/libspec.sh      ruby/spec library/<lib> through spinel's own harness
tools/unitspec.sh     a library's own test-unit/minitest suite, per test
tools/unit_lite/      the extractor + a spinel-compilable test-unit subset
status/*.tsv          one row per example: PASS/FAIL/REJECT/ERROR/HARNESS-SKEW
```

## Setup

```sh
git submodule update --init
cd vendor/spinel && make deps && taskset -c 0-1 make -j2 && cd ../..
# reference checkouts the measurement tools read (pinned to CRuby 4.0.9's versions):
git clone https://github.com/ruby/spec ~/src/ref/ruby-spec            # at spinel's RUBYSPEC_REV
git clone https://github.com/ruby/json ~/src/ref/json && git -C ~/src/ref/json checkout v2.18.0
```

A CRuby 4.0 is the oracle (`REF_RUBY`, default `~/.asdf/installs/ruby/4.0.9/bin/ruby`).

```sh
tools/libspec.sh stringio zlib digest   # → status/<lib>.tsv
tools/unitspec.sh json                  # → status/unit-json.tsv
tools/spinel -E app.rb                  # compile + run with this repo's packages
```
