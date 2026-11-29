# frozen_string_literal: true

module Prism
  module PluralRules
    QUANTITIES = %w[zero one two few many other].freeze

    GROUPS = {
      %w[other] => %w[ja zh ko vi th id ms lo my km],
      %w[one other] => %w[en de nl sv da nb no fi et el hu tr bg ka sw hi bn fa az eu],
      %w[one many other] => %w[es fr it pt ca],
      %w[one few many other] => %w[ru uk pl be lt cs sk],
      %w[one few other] => %w[hr sr bs ro],
      %w[one two few other] => %w[sl],
      %w[one two other] => %w[he],
      %w[zero one two few many other] => %w[ar cy]
    }.freeze

    BY_LANGUAGE = GROUPS.each_with_object({}) do |(quantities, languages), table|
      languages.each { |language| table[language] = quantities.freeze }
    end.freeze

    def self.quantities_for(locale)
      BY_LANGUAGE[locale.split('-').first.downcase]
    end
  end
end
