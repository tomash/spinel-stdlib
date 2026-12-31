# Herb on spinel

Can [Herb](https://herb-tools.dev) (0.11.3), an HTML-aware ERB
implementation, give compiled programs the ERB that stdlib `erb` can't?
First measured on spinel master 541bbffc99 against CRuby 4.0.5; Herb itself,
compiled, last on 2026-12-31 against CRuby 4.0.9, with five open spinel pull
requests merged (see "Herb itself, compiled").

**Yes for templates known at build time. No for templates that arrive at run
time**: `Herb::Engine`, like Erubi and `ERB`, turns a template into Ruby
*source*, and running that source still takes `eval`.

| | result |
|---|---|
| Template -> Ruby by Herb at build time, then spinel | works, output byte-identical to CRuby |
| `Herb.parse` (C extension) inside a spinel binary | 10/10 templates identical, gem unpatched, with the open pull requests |
| `Herb::Engine` inside a spinel binary | 10/10 identical, gem unpatched, with the open pull requests |
| `Herb.lex` inside a spinel binary | 10/10 identical, gem unpatched, with the open pull requests |
| Rendering a template string supplied at run time | needs `eval`, out of reach |

## Build-time templates

This became a package, [`packages/herb_templates`](../../packages/herb_templates).
What follows is the first version.

```sh
ruby herb_aot.rb templates > templates.rb   # needs the herb gem, on CRuby
spinel app.rb && ./app
```

Each `*.html.erb` becomes a method, with its locals taken from
`<%# locals: (...) %>`. `herb_runtime.rb` holds the escape helpers the
generated code calls; the gem itself is not in the program. The templates here
cover layouts with `yield`, partials, `case`, `rescue` in a tag, trim markers,
and Herb's attribute/script/style escaping.

100,000 renders of the page: 1.94 s on CRuby (no YJIT in that build), 0.51 s
compiled. One run each, on a busy machine.

This route does not depend on Herb: the source from stdlib `ERB#src`
compiles the same way (tried on one small template). What Herb adds is
context-aware escaping and HTML errors at build time. It is also stricter than
ERB: `<% case x when 1 %>` in one tag and unclosed HTML tags are errors by
default.

## Herb itself, compiled

`native/build.sh native/parse.rb`, `native/herbc.rb` (an ERB-to-Ruby compiler,
so the step above needs no CRuby) or `native/lex.rb`.
**The gem needs no patch once these are merged:** matz/spinel#21600 (computed
`rb_intern`), #21601 (imported C data), #21512, #21561 and #21589. With them on
one tree, `parse`, `lex` and `herbc` (plain and `--escape`) print what CRuby
prints for all 10 templates, three of them invalid on purpose.

Until then `native/build.sh` applies `native/herb-0.11.3-spinel.patch`
(74 lines), which changes only the C extension:

* exported C data reached through functions (`spinel_data.h`, `spinel_data.c`)
* one computed `rb_intern` replaced

Herb's Ruby files are as shipped, `TokenList < SimpleDelegator` included, and
spinel's `packages/json` is unmodified. The parser core is linked as a separate
archive (see `native/spin.toml`).

The parser at `-O0`, one job, on c0a794dfc4: 156 s CPU, 1.5 GB peak, 71.7 MB
of C, 33 MB binary. **Do not build it at the default `-O2` with parallel jobs**:
that ran a 32 GB machine out of memory on an older master; not retried.

`Herb.parse` never makes a `TokenList`, a `SimpleDelegator` subclass; `Herb.lex`
does, and needs #21589. `herbc` compiled in 72 minutes at `-O0` with one job at
low priority on a busy machine; that is no measure of the compiler's speed.

Not tried: `Herb.diff`, visitors other than the defaults, options that need the
`prism` gem, Herb's own test suite.

## Filed upstream

Reproduced without Herb on spinel master 6ca411d8f0; short repros are in
[`docs/upstream-issues.md`](../../docs/upstream-issues.md), 31 to 36. All but
#18903 are fixed on master, and the parts of the patch that worked around them
are gone.

* matz/spinel#18903 (open): the `SimpleDelegator` C blow-up. Herb now compiles
  with the delegator and an unmodified `packages/json`
* matz/spinel#20237: calls on a delegator, found with `Herb.lex`
* matz/spinel#21600, #21601 (pull requests): the two limits the patch works around
* matz/spinel#18898: the nested `fetch` refusal. It needs a class with a
  `fetch` that takes no block, here `Herb::Visitor::Context`
* matz/spinel#18899: the `extend` refusal. It comes from
  `ensure_installed.rb` having the name of the method it defines, which does a
  computed `require`; the `included` hook itself is fine
* matz/spinel#18901, #18902: `rb_obj_alloc` for an ordinary class, and the
  names missing from `ruby.h`
* matz/spinel#18900: `public_send` of a run-time name on `Kernel`, met as
  `rb_funcall(rb_mKernel, "sprintf")`

Not filed, refused by spinel's documented design: the result of
`compare_by_identity` used under another name.
