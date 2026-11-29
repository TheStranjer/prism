# frozen_string_literal: true

module Prism
  module Formats
    def self.for(path)
      return Json if path.end_with?('.json')

      return android(path) if File.extname(path) == '.xml'

      Yaml
    end

    def self.android(path)
      return AndroidXml if File.basename(File.dirname(path)).start_with?('values')

      raise ArgumentError,
            "Unsupported XML locale file: #{path} (Android string resources must live in a values directory)"
    end

    private_class_method :android
  end
end
