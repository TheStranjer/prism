# frozen_string_literal: true

module Prism
  module Formats
    def self.for(path)
      return Json if path.end_with?('.json')

      Yaml
    end
  end
end
