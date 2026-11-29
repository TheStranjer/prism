# frozen_string_literal: true

require 'json'
require 'yaml'

require_relative 'prism/diff_examiner'
require_relative 'prism/exclusions_handler'
require_relative 'prism/formats'
require_relative 'prism/formats/android_xml'
require_relative 'prism/formats/json'
require_relative 'prism/formats/yaml'
require_relative 'prism/locale_file'
require_relative 'prism/logging'
require_relative 'prism/plural_rules'
require_relative 'prism/translator'
require_relative 'prism/git_repo'
require_relative 'prism/github_client'
require_relative 'prism/engines/base'
require_relative 'prism/engines/chat_gpt'
