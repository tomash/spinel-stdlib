# herb_templates_render.rb's output from the herb gem alone: Herb::Engine with
# its own escapes, and eval. Also checks the package's escapes against the gem's.
gem "herb", "~> 0.11.3"
require "herb"
require "herb/engine"
require "herb_templates"

module Pages
  Dir["templates/**/*.html.erb"].each do |path|
    text = File.read(path)
    name = path.delete_prefix("templates/").delete_suffix(".html.erb").tr("/", "_")
    locals = text[/locals: \((.*?)\) %>/m, 1]
    module_eval "def self.#{name}(#{locals})\n#{Herb::Engine.new(text, escape: true).src}\nend"
  end
end

values = (0..0x2ff).map { |c| [c].pack("U") } + ["", nil, 1.5, :a, "a'<\n>\"&\\`$ż"]
%i[h attr js css].each do |m|
  values.each { |v| abort "#{m}(#{v.inspect}) differs" unless Herb::Engine.public_send(m, v) == HerbTemplates.public_send(m, v) }
end
eval File.read("herb_templates_render.rb").sub(/^require_relative.*$/, "")
