# Herb on spinel

Can [Herb](https://herb-tools.dev) (0.11.3), an HTML-aware ERB
implementation, give compiled programs the ERB that stdlib `erb` can't?
Measured on spinel master 541bbffc99, against CRuby 4.0.5.

**Yes for templates known at build time. No for templates that arrive at run
time**: `Herb::Engine`, like Erubi and `ERB`, turns a template into Ruby
*source*, and running that source still takes `eval`.

| | result |
|---|---|
| Template -> Ruby by Herb at build time, then spinel | works, output byte-identical to CRuby |
| `Herb.parse` (C extension) inside a spinel binary | works after a patch, 10/10 templates identical |
| `Herb::Engine` inside a spinel binary | works after a patch, 10/10 identical, 0 refusals |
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

`native/build.sh native/parse.rb` or `native/herbc.rb` (an ERB-to-Ruby
compiler, so the step above needs no CRuby). `native/herb-0.11.3-spinel.patch`:

* `TokenList < SimpleDelegator` -> a plain Enumerable. With the delegator
  the parser program was 113 MB of C; without it, 23 MB.
* `compare_by_identity` called as a statement (3 places)
* `included` + `base.extend(ClassMethods)` -> `extend` in `Herb::Visitor`
* `opts.fetch(:a) { opts.fetch(:b, false) }` -> `key?` (2 places)
* C glue: `rb_obj_alloc` + `rb_ivar_set` -> `rb_class_new_instance`; exported
  constants reached through functions; `OBJ_FREEZE`, `rb_sprintf`,
  `rb_class_new_instance_kw`, `rb_mKernel` and a computed `rb_intern` avoided
* the parser core linked as a separate archive (see `native/spin.toml`)

Cost, one job at `-O0`: the parser takes 1m34s (10 MB binary), the engine
7m41s (50 MB). **Do not build it at the default `-O2` with parallel jobs**: that
ran a 32 GB machine out of memory (before the `SimpleDelegator` change; not
retried since). Most of the time is type inference (53 s and 160 s).

Not tried: the lexer API (`TokenList` changed), `Herb.diff`, visitors other
than the defaults, options that need the `prism` gem, Herb's own test suite.

## Filed upstream

Reproduced without Herb on spinel master 6ca411d8f0; short repros are in
[`docs/upstream-issues.md`](../../docs/upstream-issues.md), 31 to 36. All but
#18903 are fixed on master `efeaf47fdb` (2026-12-26), so the parts of the patch
that work around them may no longer be needed. Herb was not built again to check.

* matz/spinel#18903 (open): the `SimpleDelegator` C blow-up above. Two parts
  and the method lists are on master; Herb's figures for 650b2a0969 are posted
  there (73.6 MB of C with the delegator, 51.6 MB without). The delegator version
  still needs an edit
  to spinel's `packages/json`: see `docs/upstream-issues.md`, 36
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
`compare_by_identity` used under another name, computed `rb_intern` names,
imported C data.
