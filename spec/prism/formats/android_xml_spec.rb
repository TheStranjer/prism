# frozen_string_literal: true

require 'spec_helper'
require 'stringio'

RSpec.describe Prism::Formats::AndroidXml do
  def resources(body)
    "<?xml version=\"1.0\" encoding=\"utf-8\"?>\n<resources>\n#{body}\n</resources>\n"
  end

  def decoded(raw)
    described_class.parse(resources("<string name=\"k\">#{raw}</string>"))['k']
  end

  describe '.parse' do
    it 'reads basic strings' do
      xml = resources('<string name="a">Hello</string><string name="b">World</string>')

      expect(described_class.parse(xml)).to eq({ 'a' => 'Hello', 'b' => 'World' })
    end

    it 'returns an empty hash for nil and blank content' do
      expect(described_class.parse(nil)).to eq({})
      expect(described_class.parse('')).to eq({})
      expect(described_class.parse("  \n")).to eq({})
    end

    it 'skips translatable false strings' do
      xml = resources('<string name="a">Hello</string><string name="b" translatable="false">Brand</string>')

      expect(described_class.parse(xml)).to eq({ 'a' => 'Hello' })
    end

    it 'skips strings holding markup and logs it' do
      Prism::Logging.output = StringIO.new
      xml = resources('<string name="a">Hello <b>bold</b></string><string name="c">Plain</string>')

      expect(described_class.parse(xml)).to eq({ 'c' => 'Plain' })
      expect(Prism::Logging.output.string).to include("Skipping Android string 'a': it contains markup")
    ensure
      Prism::Logging.reset!
    end

    it 'raises on dotted names' do
      xml = resources('<string name="a.b">Hello</string>')

      expect { described_class.parse(xml) }.to raise_error(
        ArgumentError, "Android string name 'a.b' contains '.', which Prism uses as a key separator"
      )
    end

    it 'raises when the root is not resources' do
      expect { described_class.parse('<foo></foo>') }.to raise_error(
        ArgumentError, 'Android string resources must have a <resources> root'
      )
    end

    it 'reads CDATA sections' do
      expect(decoded('<![CDATA[a & b]]>')).to eq('a & b')
    end

    it 'decodes XML entities' do
      expect(decoded('5 &lt; 6 &amp;amp; 7')).to eq('5 < 6 &amp; 7')
      expect(decoded('Tom &amp; Jerry')).to eq('Tom & Jerry')
    end

    it 'ignores string arrays and comments' do
      xml = resources(<<~BODY)
        <!-- note -->
        <string-array name="arr"><item>A</item></string-array>
        <integer name="i">3</integer>
        <string name="a">Hello</string>
      BODY

      expect(described_class.parse(xml)).to eq({ 'a' => 'Hello' })
    end
  end

  describe '.parse plurals' do
    def plural_xml(body)
      resources("<plurals name=\"post_count\">#{body}</plurals>")
    end

    after { Prism::Logging.reset! }

    it 'reads a plural as a nested hash' do
      xml = resources(<<~BODY)
        <string name="greeting">Hello</string>
        <plurals name="post_count">
            <item quantity="one">%d post</item>
            <item quantity="other">%d posts</item>
        </plurals>
      BODY

      expect(described_class.parse(xml)).to eq(
        { 'greeting' => 'Hello', 'post_count' => { 'one' => '%d post', 'other' => '%d posts' } }
      )
    end

    it 'skips non-translatable plurals' do
      xml = resources('<plurals name="p" translatable="false"><item quantity="one">x</item></plurals>')

      expect(described_class.parse(xml)).to eq({})
    end

    it 'raises on an unknown quantity' do
      xml = plural_xml('<item quantity="several">x</item>')

      expect { described_class.parse(xml) }.to raise_error(
        ArgumentError, "Android plural 'post_count' has unknown quantity 'several'"
      )
    end

    it 'skips and logs a plural containing markup' do
      Prism::Logging.output = StringIO.new
      xml = plural_xml('<item quantity="one"><b>x</b></item><item quantity="other">y</item>')

      expect(described_class.parse(xml)).to eq({})
      expect(Prism::Logging.output.string).to include("Skipping Android plural 'post_count': it contains markup")
    end

    it 'raises on a dotted plural name' do
      xml = resources('<plurals name="a.b"><item quantity="one">x</item></plurals>')

      expect { described_class.parse(xml) }.to raise_error(
        ArgumentError, "Android plural name 'a.b' contains '.', which Prism uses as a key separator"
      )
    end

    it 'leaves out a plural without items' do
      expect(described_class.parse(plural_xml(''))).to eq({})
    end

    it 'ignores child elements that are not items' do
      xml = plural_xml('<other>x</other><item quantity="one">y</item>')

      expect(described_class.parse(xml)).to eq({ 'post_count' => { 'one' => 'y' } })
    end

    it 'decodes item text' do
      xml = plural_xml("<item quantity=\"one\">Don\\'t</item>")

      expect(described_class.parse(xml)).to eq({ 'post_count' => { 'one' => "Don't" } })
    end
  end

  describe 'decode rules' do
    it 'drops unescaped quotes' do
      expect(decoded('"Hello"')).to eq('Hello')
    end

    it 'decodes escapes' do
      expect(decoded('a\\nb')).to eq("a\nb")
      expect(decoded('a\\tb')).to eq("a\tb")
      expect(decoded('Don\\\'t')).to eq("Don't")
      expect(decoded('Say \\"hi\\"')).to eq('Say "hi"')
      expect(decoded('a\\\\b')).to eq('a\\b')
      expect(decoded('\\@handle')).to eq('@handle')
      expect(decoded('\\?query')).to eq('?query')
    end

    it 'decodes unicode escapes' do
      expect(decoded('caf\\u00e9')).to eq('café')
      expect(decoded('café')).to eq('café')
    end

    it 'turns an unknown escape into the character and drops a trailing backslash' do
      expect(decoded('a\\qb')).to eq('aqb')
      expect(decoded('a\\u12 b')).to eq('au12 b')
      expect(decoded('abc\\')).to eq('abc')
    end

    it 'keeps whitespace inside quotes' do
      expect(decoded('"a   b"')).to eq('a   b')
    end

    it 'collapses unquoted whitespace runs' do
      expect(decoded("a  \n   b\t c")).to eq('a b c')
    end

    it 'trims unquoted ends' do
      expect(decoded("  \n padded \n ")).to eq('padded')
    end

    it 'keeps quoted ends' do
      expect(decoded('" padded "')).to eq(' padded ')
    end

    it 'never collapses whitespace produced by escapes' do
      expect(decoded('a \\n  \\n b')).to eq("a \n \n b")
    end
  end

  describe 'encode and decode' do
    [
      "Don't", 'Say "hi"', 'a\\b', "line1\nline2", "tab\there", '@handle', '?query', ' padded ', 'two  spaces',
      '5 < 6 & 7 > 4', '%1$s posted %2$d times', '100%%', '日本語', '', "a\rb"
    ].each do |value|
      it "round-trips #{value.inspect}" do
        encoded = described_class.send(:encode, value)

        expect(decoded(encoded)).to eq(value)
      end
    end

    it 'decodes the encoded text directly once XML entities are resolved' do
      encoded = described_class.send(:encode, '5 < 6 & 7 > 4')

      expect(described_class.send(:decode, '5 < 6 & 7 > 4')).to eq('5 < 6 & 7 > 4')
      expect(encoded).to eq('5 &lt; 6 &amp; 7 &gt; 4')
    end

    it 'writes the canonical form' do
      expect(described_class.send(:encode, "Don't")).to eq("Don\\'t")
      expect(described_class.send(:encode, ' padded ')).to eq('" padded "')
      expect(described_class.send(:encode, '@handle')).to eq('\\@handle')
    end
  end

  describe '.serialize' do
    it 'writes sorted entries' do
      expect(described_class.serialize({ 'b_key' => 'Beta', 'a_key' => "It's" })).to eq(<<~XML)
        <?xml version="1.0" encoding="utf-8"?>
        <resources>
            <string name="a_key">It\\'s</string>
            <string name="b_key">Beta</string>
        </resources>
      XML
    end

    it 'rejects values that are neither strings nor hashes' do
      expect { described_class.serialize({ 'p' => 3 }) }.to raise_error(
        ArgumentError, "Unsupported Android resource value for 'p'"
      )
    end

    it 'writes plurals sorted among strings with ordered quantities' do
      data = { 'b' => 'Bee', 'a' => { 'other' => 'x', 'one' => 'y' } }

      expect(described_class.serialize(data)).to eq(<<~XML)
        <?xml version="1.0" encoding="utf-8"?>
        <resources>
            <plurals name="a">
                <item quantity="one">y</item>
                <item quantity="other">x</item>
            </plurals>
            <string name="b">Bee</string>
        </resources>
      XML
    end

    it 'rejects an unknown plural quantity' do
      expect { described_class.serialize({ 'p' => { 'several' => 'x' } }) }.to raise_error(
        ArgumentError, "Android plural 'p' has unknown quantity 'several'"
      )
    end

    it 'omits an empty plural' do
      expect(described_class.serialize({ 'p' => {}, 'a' => 'A' })).to eq(<<~XML)
        <?xml version="1.0" encoding="utf-8"?>
        <resources>
            <string name="a">A</string>
        </resources>
      XML
    end

    it 'round-trips plurals with every quantity' do
      quantities = described_class::QUANTITIES.to_h { |quantity| [quantity, "#{quantity} it's"] }
      data = { 'a' => 'Hello', 'p' => quantities }

      expect(described_class.parse(described_class.serialize(data))).to eq(data)
    end

    it 'round-trips through parse' do
      data = { 'a' => 'Hello & <you>', 'b' => ' spaced  out ', 'c' => '日本語' }

      expect(described_class.parse(described_class.serialize(data))).to eq(data)
    end
  end

  describe '.target_path' do
    it 'maps locales to qualifier directories' do
      source = 'app/src/main/res/values/strings.xml'

      expect(described_class.target_path(source, 'es')).to eq('app/src/main/res/values-es/strings.xml')
      expect(described_class.target_path(source, 'zh-Hans')).to eq('app/src/main/res/values-b+zh+Hans/strings.xml')
      expect(described_class.target_path(source, 'pt-BR')).to eq('app/src/main/res/values-b+pt+BR/strings.xml')
    end

    it 'rejects a source outside values' do
      expect { described_class.target_path('app/res/values-es/strings.xml', 'fr') }.to raise_error(
        ArgumentError, 'Android source file must be in a values directory: app/res/values-es/strings.xml'
      )
    end
  end

  describe '.locale_from_path' do
    it 'derives locales from the directory' do
      expect(described_class.locale_from_path('res/values/strings.xml')).to be_nil
      expect(described_class.locale_from_path('res/values-es/strings.xml')).to eq('es')
      expect(described_class.locale_from_path('res/values-b+zh+Hans/strings.xml')).to eq('zh-Hans')
      expect(described_class.locale_from_path('res/values-pt-rBR/strings.xml')).to eq('pt-BR')
    end
  end
end
