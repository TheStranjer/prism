# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Prism::Formats do
  describe '.for' do
    it 'returns Json for .json paths' do
      expect(described_class.for('a/en.json')).to eq(Prism::Formats::Json)
    end

    it 'returns Yaml for .yml and .yaml paths' do
      expect(described_class.for('a/en.yml')).to eq(Prism::Formats::Yaml)
      expect(described_class.for('a/en.yaml')).to eq(Prism::Formats::Yaml)
    end
  end

  {
    Prism::Formats::Json => 'json',
    Prism::Formats::Yaml => 'yml'
  }.each do |format, ext|
    describe format do
      let(:nested) { { 'en' => { 'home' => { 'title' => 'Home' }, 'greeting' => 'Hello' } } }

      it 'parses nil and blank content as an empty hash' do
        expect(format.parse(nil)).to eq({})
        expect(format.parse('')).to eq({})
        expect(format.parse("  \n")).to eq({})
      end

      it 'round-trips a nested hash' do
        expect(format.parse(format.serialize(nested))).to eq(nested)
      end

      it 'builds target paths' do
        expect(format.target_path("src/locales/en.#{ext}", 'fr')).to eq("src/locales/fr.#{ext}")
      end

      it 'derives the locale from a path' do
        expect(format.locale_from_path("src/locales/en.#{ext}")).to eq('en')
      end
    end
  end

  it 'parses a nested JSON document' do
    expect(Prism::Formats::Json.parse('{"en":{"a":{"b":"c"}}}')).to eq({ 'en' => { 'a' => { 'b' => 'c' } } })
  end

  it 'parses a nested YAML document' do
    expect(Prism::Formats::Yaml.parse("en:\n  a:\n    b: c\n")).to eq({ 'en' => { 'a' => { 'b' => 'c' } } })
  end
end
