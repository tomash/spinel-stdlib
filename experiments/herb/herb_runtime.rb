# What the Ruby that Herb::Engine emits calls when it runs: the escape
# helpers of herb 0.11.3's lib/herb/engine.rb, without the compiler.
module Herb
  class Engine
    ESCAPE_TABLE = { "&" => "&amp;", "<" => "&lt;", ">" => "&gt;", "\"" => "&quot;", "'" => "&#39;" }.freeze
    ATTRIBUTE_ESCAPE_TABLE = ESCAPE_TABLE.merge("\n" => "&#10;", "\r" => "&#13;", "\t" => "&#9;").freeze

    def self.h(value) = value.to_s.gsub(/[&<>"']/, ESCAPE_TABLE)
    def self.attr(value) = value.to_s.gsub(/[&<>"'\n\r\t]/, ATTRIBUTE_ESCAPE_TABLE)
    def self.raw(value) = value.to_s

    def self.js(value)
      value.to_s.gsub(/[\\'"`$<>&\n\r\t\f\b]/) do |char|
        case char
        when "\n" then "\\n"
        when "\r" then "\\r"
        when "\t" then "\\t"
        when "\f" then "\\f"
        when "\b" then "\\b"
        else "\\x#{char.ord.to_s(16).rjust(2, "0")}"
        end
      end
    end

    def self.css(value)
      value.to_s.gsub(/[^\w-]/) { |char| "\\#{char.ord.to_s(16).rjust(6, "0")}" }
    end
  end
end
