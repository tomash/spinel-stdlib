# herb_templates

ERB for a compiled program. `exe/herb-templates` turns a directory of
`*.html.erb` into one `.rb`, a module with a method per template, using
[Herb](https://herb-tools.dev) on CRuby at build time. Spinel compiles that file
like any other, so no `eval` is needed and the gem is not in the program.

```sh
gem install herb -v '~> 0.11.3'
herb-templates -m Views -o views.rb app/views
spinel -I path/to/packages/herb_templates app.rb   # or tools/spinel app.rb
```

```erb
<%# locals: (post:, featured: false) %>
<article class="<%= "featured" if featured %>">
  <h2><%= post.title %></h2>
  <%== shared_tags(tags: post.tags) %>
</article>
```

```ruby
require_relative "views"
puts Views.layout(title: "Post") { Views.posts_show(post: post) }
```

- `posts/show.html.erb` is the method `posts_show`. Two templates with the same
  method name, or a name that is not one (`404`), are errors.
- `<%# locals: (...) %>` is the method's parameter list. There are no instance
  variables or helpers from a view object: pass what the template needs.
- `yield` calls the block the method is given, which makes a layout.
- `<%= %>` escapes for where it stands: text, an attribute, a string in
  `<script>`, or `<style>`. `<%== %>` does not. There is no `html_safe`, so
  another template's output (and a layout's `yield`) goes in with `<%==`.
- An error in a template stops the generator with `file:line` and a non-zero
  status, and nothing is written.
- Spinel reports a line it cannot compile as `show.html.erb:3`, not as a line of
  the generated file. An exception's backtrace (with `-g`) names the generated
  file.

Herb is stricter than ERB: unclosed HTML tags, and `<% case x when 1 %>` in one
tag, are errors. It reads the project's `.herb.yml` if there is one.
Only templates known at build time work; a template string that arrives at run
time needs `eval`.

`herb_templates.rb` is the run-time half, the four escapes. They are copied from
`Herb::Engine` in herb 0.11.3 (MIT, `LICENSE-herb.txt`).

## Tests

`test/run.sh` needs the gem. It checks that `test/generated/pages.rb` is current,
the generator's errors, and the rendered output on CRuby and spinel, against
`eval` of what the gem itself makes of the same templates. `--update` rewrites
the generated file and the expected output.
