require "herb_templates"

values = ["a&b<c>\"d'", "l1\nl2\r\tx\f\b`$\\", "zażółć 1.5-x_", :sym, nil, 12, ""]
values.each do |v|
  p HerbTemplates.h(v), HerbTemplates.attr(v), HerbTemplates.js(v), HerbTemplates.css(v)
end
