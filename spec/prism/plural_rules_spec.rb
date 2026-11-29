# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Prism::PluralRules do
  describe '.quantities_for' do
    {
      'en' => %w[one other],
      'ru' => %w[one few many other],
      'ja' => %w[other],
      'zh-Hans' => %w[other],
      'pt-BR' => %w[one many other],
      'ar' => %w[zero one two few many other],
      'RU' => %w[one few many other]
    }.each do |locale, quantities|
      it "returns #{quantities.join(', ')} for #{locale}" do
        expect(described_class.quantities_for(locale)).to eq(quantities)
      end
    end

    it 'returns nil for an unknown language' do
      expect(described_class.quantities_for('xx')).to be_nil
    end
  end

  describe 'BY_LANGUAGE' do
    it 'lists every array in QUANTITIES order ending with other' do
      described_class::BY_LANGUAGE.each_value do |quantities|
        expect(quantities).to eq(described_class::QUANTITIES & quantities)
        expect(quantities.last).to eq('other')
      end
    end
  end
end
