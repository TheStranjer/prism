# frozen_string_literal: true

require 'yaml'

module Prism
  module Formats
    module Yaml
      def self.plurals? = false

      def self.parse(content)
        return {} if content.nil? || content.strip.empty?

        YAML.safe_load(content, aliases: true) || {}
      end

      def self.serialize(data)
        YAML.dump(data)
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
