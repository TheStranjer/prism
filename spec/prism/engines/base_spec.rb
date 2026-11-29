# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Prism::Engines::Base do
  it 'requires subclasses to implement get_plural_translations' do
    engine = described_class.new(api_token: 'token', model: 'model')

    expect { engine.get_plural_translations({ 'other' => 'x' }, { 'ja' => ['other'] }) }
      .to raise_error(NotImplementedError, 'Implement in subclass')
  end
end
