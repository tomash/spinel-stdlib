require "herb"
require "herb/engine"
esc = ARGV.delete("--escape") ? true : false
ARGV.each do |f|
  puts "== #{File.basename(f)}"
  begin
    puts Herb::Engine.new(File.read(f), filename: f, escape: esc).src
  rescue StandardError, SyntaxError => e
    puts "#{e.class}: #{e.message.lines.first}"
  end
end
