# frozen_string_literal: true

require 'rexml/document'

module Prism
  module Formats
    module AndroidXml
      QUANTITIES = %w[zero one two few many other].freeze

      module Quantity
        def self.check(name, quantity)
          return quantity if QUANTITIES.include?(quantity)

          raise ArgumentError, "Android plural '#{name}' has unknown quantity '#{quantity}'"
        end

        def self.index(name, quantity)
          QUANTITIES.index(check(name, quantity.to_s))
        end
      end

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
          add_plural(element, result) if element.name == 'plurals'
        end
      end

      def self.serialize(data)
        lines = data.sort_by { |name, _| name.to_s }.flat_map { |name, value| entry_lines(name, value) }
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

      def self.add_plural(element, result)
        return if element.attributes['translatable'] == 'false'

        name = element.attributes['name']
        raise ArgumentError, dotted_message(name, 'plural') if name.include?('.')

        items = plural_items(element, name)
        result[name] = items unless items.nil? || items.empty?
      end

      def self.plural_items(element, name)
        items = element.elements.select { |child| child.name == 'item' }
        return plural_markup(name) if items.any? { |item| item.elements.size.positive? }

        items.each_with_object({}) do |item, quantities|
          quantity = Quantity.check(name, item.attributes['quantity'])
          quantities[quantity] = decode(item.texts.map(&:value).join)
        end
      end

      def self.plural_markup(name)
        Logging.log("Skipping Android plural '#{name}': it contains markup")
        nil
      end

      def self.source_dir_message(source_path)
        "Android source file must be in a values directory: #{source_path}"
      end

      def self.skip_markup(name)
        Logging.log("Skipping Android string '#{name}': it contains markup")
      end

      def self.dotted_message(name, kind = 'string')
        "Android #{kind} name '#{name}' contains '.', which Prism uses as a key separator"
      end

      def self.entry_lines(name, value)
        return plural_lines(name, value) if value.is_a?(Hash)
        raise ArgumentError, "Unsupported Android resource value for '#{name}'" unless value.is_a?(String)

        ["    <string name=\"#{name}\">#{encode(value)}</string>"]
      end

      def self.plural_lines(name, quantities)
        return [] if quantities.empty?

        items = quantities.sort_by { |quantity, _| Quantity.index(name, quantity) }
        body = items.map { |quantity, text| "        <item quantity=\"#{quantity}\">#{encode(text)}</item>" }
        ["    <plurals name=\"#{name}\">", *body, '    </plurals>']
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
                           :entry_lines, :plural_lines, :add_plural, :plural_items, :plural_markup,
                           :decode, :encode, :escape_text, :needs_quotes?, :qualifier_dir
    end
  end
end
