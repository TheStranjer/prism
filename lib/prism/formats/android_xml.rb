# frozen_string_literal: true

require 'rexml/document'

module Prism
  module Formats
    module AndroidXml
      class Decoder
        ESCAPES = { 'n' => "\n", 't' => "\t" }.freeze
        BLANKS = [' ', "\t", "\n", "\r"].freeze

        def initialize(raw)
          @chars = raw.chars
          @pairs = []
          @quoted = false
          @index = 0
        end

        def call
          step while @index < @chars.length
          trim(trim(@pairs).reverse).reverse.map(&:first).join
        end

        private

        def step
          char = @chars[@index]
          @index += 1
          return escape if char == '\\'
          return @quoted = !@quoted if char == '"'

          plain(char)
        end

        def plain(char)
          return push(char, true) if @quoted || !BLANKS.include?(char)

          push(' ', false) unless collapsed?
        end

        def collapsed?
          last = @pairs.last
          !last.nil? && last == [' ', false]
        end

        def escape
          return if @index >= @chars.length

          char = @chars[@index]
          @index += 1
          push(char == 'u' ? unicode : ESCAPES.fetch(char, char), true)
        end

        def unicode
          digits = @chars[@index, 4].join
          return 'u' unless digits.match?(/\A\h{4}\z/)

          @index += 4
          [digits.hex].pack('U')
        end

        def push(char, protected_char)
          @pairs << [char, protected_char]
        end

        def trim(pairs)
          pairs.drop_while { |pair| pair == [' ', false] }
        end
      end

      def self.parse(content)
        return {} if content.nil? || content.strip.empty?

        root = resources_root(content)
        root.elements.each_with_object({}) do |element, result|
          add_string(element, result) if element.name == 'string'
        end
      end

      def self.serialize(data)
        lines = data.sort_by { |name, _| name.to_s }.map { |name, value| string_line(name, value) }
        ['<?xml version="1.0" encoding="utf-8"?>', '<resources>', *lines, '</resources>'].join("\n") << "\n"
      end

      def self.target_path(source_path, locale)
        raise ArgumentError, source_dir_message(source_path) unless File.basename(File.dirname(source_path)) == 'values'

        File.join(File.dirname(source_path, 2), qualifier_dir(locale), File.basename(source_path))
      end

      def self.locale_from_path(path)
        qualifier = File.basename(File.dirname(path)).delete_prefix('values')
        return nil if qualifier.empty?

        qualifier = qualifier.delete_prefix('-')
        return qualifier.delete_prefix('b+').tr('+', '-') if qualifier.start_with?('b+')

        qualifier.sub(/-r(?=[A-Z]{2}\z)/, '-')
      end

      def self.qualifier_dir(locale)
        return "values-#{locale}" unless locale.include?('-')

        "values-b+#{locale.split('-').join('+')}"
      end

      def self.resources_root(content)
        root = REXML::Document.new(content).root
        return root if root && root.name == 'resources'

        raise ArgumentError, 'Android string resources must have a <resources> root'
      end

      def self.add_string(element, result)
        return if element.attributes['translatable'] == 'false'

        name = element.attributes['name']
        return skip_markup(name) if element.elements.size.positive?
        raise ArgumentError, dotted_message(name) if name.include?('.')

        result[name] = decode(element.texts.map(&:value).join)
      end

      def self.source_dir_message(source_path)
        "Android source file must be in a values directory: #{source_path}"
      end

      def self.skip_markup(name)
        Logging.log("Skipping Android string '#{name}': it contains markup")
      end

      def self.dotted_message(name)
        "Android string name '#{name}' contains '.', which Prism uses as a key separator"
      end

      def self.string_line(name, value)
        raise ArgumentError, "Unsupported Android resource value for '#{name}'" unless value.is_a?(String)

        "    <string name=\"#{name}\">#{encode(value)}</string>"
      end

      def self.decode(raw)
        Decoder.new(raw).call
      end

      def self.encode(value)
        escaped = escape_text(value)
        escaped = "\\#{escaped}" if escaped.start_with?('@', '?')
        escaped = "\"#{escaped}\"" if needs_quotes?(escaped)
        escaped.gsub('&', '&amp;').gsub('<', '&lt;').gsub('>', '&gt;')
      end

      def self.escape_text(value)
        value.gsub('\\', '\\\\\\\\').gsub('"', '\\"').gsub("'", "\\\\'")
             .gsub("\n", '\\n').gsub("\t", '\\t').gsub("\r", '\\u000D')
      end

      def self.needs_quotes?(escaped)
        escaped.match?(/\A\s|\s\z/) || escaped.include?('  ')
      end

      private_class_method :resources_root, :add_string, :skip_markup, :dotted_message, :source_dir_message,
                           :string_line, :decode, :encode, :escape_text, :needs_quotes?, :qualifier_dir
    end
  end
end
