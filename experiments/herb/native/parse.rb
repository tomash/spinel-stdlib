require "herb"
puts Herb.version
ARGV.each do |f|
  r = Herb.parse(File.read(f))
  puts "== #{File.basename(f)} errors=#{r.errors.size}"
  r.errors.each { |e| puts "#{e.class}: #{e.message}" }
  puts r.value.tree_inspect
end
