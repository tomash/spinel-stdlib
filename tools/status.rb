#!/usr/bin/env ruby
# status.rb -- the scoreboard: status/*.tsv (from libspec.sh / unitspec.sh)
# as a Markdown table plus each suite's top non-pass reasons.
#
# Usage: ruby tools/status.rb [status_dir] > docs/STATUS.generated.md
#
# Score = PASS / (PASS + FAIL + REJECT + ERROR). HARNESS-SKEW (CRuby itself
# fails the extracted program) and the *-BYDESIGN rows leave the denominator.
dir = ARGV[0] || File.join(__dir__, "..", "status")
rows = Dir[File.join(dir, "*.tsv")].sort.map do |path|
  name = File.basename(path, ".tsv")
  counts = Hash.new(0)
  reasons = Hash.new(0)
  File.foreach(path) do |line|
    next if line.start_with?("#")
    _ex, st, why = line.chomp.split("\t", 3)
    next unless st
    counts[st] += 1
    next if st == "PASS" || st == "HARNESS-SKEW"
    r = (why || "").sub(/\Arc=\d+ /, "").gsub(/\d+/, "N").gsub(/0xN\h*/, "0x")[0, 90]
    r = "assertion failed" if st == "FAIL"
    reasons["#{st}: #{r}"] += 1
  end
  scored = %w[PASS FAIL REJECT ERROR].sum { |k| counts[k] }
  [name, counts, scored, reasons]
end

puts "| suite | scored | pass | fail | reject | error | skew | pass % |"
puts "|---|---:|---:|---:|---:|---:|---:|---:|"
rows.each do |name, c, scored, _|
  pct = scored.zero? ? "-" : format("%.0f%%", 100.0 * c["PASS"] / scored)
  puts "| #{name} | #{scored} | #{c["PASS"]} | #{c["FAIL"]} | #{c["REJECT"]} | #{c["ERROR"]} | #{c["HARNESS-SKEW"]} | #{pct} |"
end
puts
rows.each do |name, _c, _s, reasons|
  next if reasons.empty?
  puts "<details><summary><b>#{name}</b>: top reasons</summary>", ""
  reasons.sort_by { |k, v| [-v, k] }.first(12).each { |k, v| puts "- #{v} × `#{k.tr('`', "'")}`" }
  puts "", "</details>", ""
end
