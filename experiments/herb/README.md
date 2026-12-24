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

## Candidates for upstream spinel

* `require "delegate"` with a delegator in a large program: the C blow-up above
* C extension API: the missing names listed above; `rb_obj_alloc` for a class
  with no allocator; `rb_funcall(rb_mKernel, "sprintf")` raises NoMethodError
  "private method" where CRuby calls it
* the `extend` and nested-`fetch` refusals: small copies of both compile, so
  neither is reduced yet
