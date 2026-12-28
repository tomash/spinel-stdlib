# Herb on spinel

Can [Herb](https://herb-tools.dev) (0.11.3), an HTML-aware ERB
implementation, give compiled programs the ERB that stdlib `erb` can't?
First measured on spinel master 541bbffc99 against CRuby 4.0.5; Herb itself,
compiled, again on c0a794dfc4 (2026-12-28) against CRuby 4.0.9.

**Yes for templates known at build time. No for templates that arrive at run
time**: `Herb::Engine`, like Erubi and `ERB`, turns a template into Ruby
*source*, and running that source still takes `eval`.

| | result |
|---|---|
| Template -> Ruby by Herb at build time, then spinel | works, output byte-identical to CRuby |
| `Herb.parse` (C extension) inside a spinel binary | works after a patch, 10/10 templates identical |
| `Herb::Engine` inside a spinel binary | works after a patch, 10/10 identical, 0 refusals |
| `Herb.lex` inside a spinel binary | 0/10 on master, 10/10 with matz/spinel#20237 |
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
`native/herb-0.11.3-spinel.patch` (74 lines) changes only the C extension:

* exported C data reached through functions (`spinel_data.h`, `spinel_data.c`)
* one computed `rb_intern` replaced

Herb's Ruby files are as shipped, `TokenList < SimpleDelegator` included, and
spinel's `packages/json` is unmodified. The parser core is linked as a separate
archive (see `native/spin.toml`).

The parser at `-O0`, one job, on c0a794dfc4: 156 s CPU, 1.5 GB peak, 71.7 MB
of C, 33 MB binary. **Do not build it at the default `-O2` with parallel jobs**:
that ran a 32 GB machine out of memory on an older master; not retried.

`Herb.parse` never makes a `TokenList`; `Herb.lex` does. On master (c0a794dfc4
and 1e482910a) `native/lex.rb` fails for every template with `undefined method
'map' for an instance of Array`. With matz/spinel#20237 it is 10/10, at a cost:
C generation for the parser takes 115 s CPU instead of 91 s. `any?` with a
block on a `TokenList` still raises `ArgumentError`.

Not tried: `Herb.diff`, visitors other than the defaults, options that need the
`prism` gem, Herb's own test suite.

## Filed upstream

Reproduced without Herb on spinel master 6ca411d8f0; short repros are in
[`docs/upstream-issues.md`](../../docs/upstream-issues.md), 31 to 36. All but
#18903 are fixed on master, and the parts of the patch that worked around them
are gone.

* matz/spinel#18903 (open): the `SimpleDelegator` C blow-up. Herb now compiles
  with the delegator and an unmodified `packages/json`
* matz/spinel#20237 (pull request): calls on a delegator, found with `Herb.lex`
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
