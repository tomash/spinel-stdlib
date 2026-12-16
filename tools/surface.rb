#!/usr/bin/env ruby
# surface.rb -- which public methods a CRuby class has that a spinel package
# does not define: a static, compile-free first look at a package's gaps.
#
# Usage: ruby tools/surface.rb   (run with CRuby 4.0: REF_RUBY)
#
# CRuby side: the class's public instance and singleton methods of its own
# and of the library's modules (not Object's/Kernel's/Enumerable's: those
# spinel answers in the compiler). Spinel side: every `def name`,
# `native_method :name`, `alias new old`/`alias_method` and attr_* in the
# package's Ruby files. A name missing here can still be answered by the
# compiler (an intrinsic, like most of JSON) -- the measured scoreboard is
# the authority; this is the to-do list it starts from.
SP = File.join(ENV["SPINEL_DIR"] || File.expand_path("../vendor/spinel", __dir__), "packages")
OURS = File.expand_path("../packages", __dir__)

TARGETS = {
  "stringio" => ["StringIO"],
  "strscan" => ["StringScanner"],
  "zlib" => ["Zlib", "Zlib::Deflate", "Zlib::Inflate", "Zlib::GzipReader", "Zlib::GzipWriter"],
  "digest" => ["Digest::SHA256", "Digest::MD5", "Digest::SHA1"],
  "set" => ["Set"],
  "pathname" => ["Pathname"],
  "date" => ["Date", "DateTime"],
  "time" => ["Time"],
  "bigdecimal" => ["BigDecimal"],
  "ipaddr" => ["IPAddr"],
  "uri" => ["URI::Generic", "URI::HTTP"],
  "logger" => ["Logger"],
  "csv" => ["CSV"],
  "shellwords" => ["Shellwords"],
  "securerandom" => ["SecureRandom"],
  "base64" => ["Base64"],
  "etc" => ["Etc"],
  "prime" => ["Prime", "Prime::PseudoPrimeGenerator"],
}.freeze

def defined_names(dir)
  names = Hash.new { |h, k| h[k] = [] }
  Dir[File.join(dir, "**", "*.rb")].reject { |f| f.include?("/test/") }.each do |f|
    File.foreach(f) do |l|
      case l
      when /^\s*def\s+(self\.)?([\w.]+[?!=]?|\[\]=?|[<=>+\-*\/%&|^~!@]+)/ then names[$2.split(".").last] << f
      when /^\s*native_(?:method|func)\s+:(["']?)([^,"'\s]+)\1/ then names[$2] << f
      when /^\s*alias(?:_method)?\s+:?([^\s,]+)/ then names[$1] << f
      when /^\s*include\s+(Comparable|Enumerable)\b/
        Object.const_get($1).public_instance_methods.each { |m| names[m.to_s] << f }
      when /^\s*attr_(?:reader|accessor|writer)\s+(.*)/
        $1.scan(/:(\w+)/).flatten.each { |n| names[n] << f; names["#{n}="] << f if l.include?("accessor") || l.include?("writer") }
      end
    end
  end
  names
end

TARGETS.each do |lib, classes|
  begin
    require lib
  rescue LoadError
    next
  end
  dir = [File.join(SP, lib), File.join(OURS, lib)].find { |d| Dir.exist?(d) }
  next unless dir
  have = defined_names(dir)
  classes.each do |cn|
    cls = cn.split("::").inject(Object) { |m, c| m.const_get(c) }
    base = cls.is_a?(Class) ? [Object, Kernel, Comparable, Enumerable, BasicObject] : [Module, Object, Kernel]
    inst = cls.public_instance_methods(true) - base.flat_map { |b| b.public_instance_methods(true) }
    inst = cls.public_instance_methods(false) | inst if cls.is_a?(Class)
    sing = cls.singleton_methods(true) - (cls.is_a?(Class) ? Class.public_instance_methods(true) : [])
    miss_i = inst.map(&:to_s).reject { |m| have.key?(m) }.sort
    miss_s = sing.map(&:to_s).reject { |m| have.key?(m) }.sort
    total = inst.size + sing.size
    printf("%-26s %3d of %3d missing  %s%s\n", cn, miss_i.size + miss_s.size, total,
           miss_i.first(40).join(" "), miss_s.empty? ? "" : "  | self.: " + miss_s.first(20).join(" "))
  end
end
