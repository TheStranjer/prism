# frozen_string_literal: true

require 'json'

module Prism
  module Formats
    module Json
      def self.plurals? = false

      def self.parse(content)
        return {} if content.nil? || content.strip.empty?

        JSON.parse(content)
      end

      def self.serialize(data)
        JSON.pretty_generate(data)
      end

      def self.target_path(source_path, locale)
        File.join(File.dirname(source_path), "#{locale}#{File.extname(source_path)}")
      end

      def self.locale_from_path(path)
        File.basename(path, File.extname(path))
      end
    end
  end
end
