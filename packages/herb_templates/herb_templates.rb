# The run-time half of herb-templates: the escapes that a generated template
# module calls. They answer as Herb::Engine's do (herb 0.11.3,
# lib/herb/engine.rb, MIT); the gem itself is not in the program.
module HerbTemplates
  ESCAPES = { "&" => "&amp;", "<" => "&lt;", ">" => "&gt;", "\"" => "&quot;", "'" => "&#39;" }.freeze
  ATTRIBUTE_ESCAPES = ESCAPES.merge("\n" => "&#10;", "\r" => "&#13;", "\t" => "&#9;").freeze

  # Text between tags.
  def self.h(value)
    value.to_s.gsub(/[&<>"']/, ESCAPES)
  end

  # An attribute's value.
  def self.attr(value)
    value.to_s.gsub(/[&<>"'\n\r\t]/, ATTRIBUTE_ESCAPES)
  end

  # Inside a string literal in <script>.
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

  # Inside <style>.
  def self.css(value)
    value.to_s.gsub(/[^\w-]/) { |char| "\\#{char.ord.to_s(16).rjust(6, "0")}" }
  end
end
