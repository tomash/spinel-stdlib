# Herb.lex returns a TokenList, the SimpleDelegator that Herb.parse never makes.
require "herb"
ARGV.each do |f|
  r = Herb.lex(File.read(f))
  t = r.value
  puts "== #{File.basename(f)} errors=#{r.errors.size} tokens=#{t.size}"
  puts t.inspect
  puts t.map(&:type).join(" ")
  puts t.select { |x| x.type == "TOKEN_ERB_CONTENT" }.map(&:value).inspect
  puts t.each_with_index.map { |x, i| "#{i}:#{x.value.size}" }.join(",")
  puts t[0].value.inspect, t.first.type, t.last.type, t[1, 2].size
  puts t.class, t.is_a?(Herb::TokenList), t.is_a?(Array), t.__getobj__.class
  puts t.respond_to?(:each_slice), t.respond_to?(:no_such_method)
  puts t == t.__getobj__, t.empty?
  begin
    t.no_such_method
  rescue NoMethodError => e
    puts e.class
  end
end
