# frozen_string_literal: true

# Unit coverage for the shared scan-and-reject detector. These reproduce three review findings:
# a data-*/aria-* attribute smuggling entity-encoded markup past the gate (M1), a mis-encoded value
# crashing the gate instead of yielding a verdict (M9), and the over-size ceiling / message (M16).
RSpec.describe CamaleonCms::UnsafeMarkup do
  let(:tags) { CamaleonCms::Post::CONTENT_ALLOWED_TAGS }
  let(:attributes) { CamaleonCms::Post::CONTENT_ALLOWED_ATTRIBUTES }

  # Each call also compares the verdict with the list of refused_parts: the verdict is true exactly
  # when the list is not empty. So each value that an example of this file reads is compared.
  def unsafe?(value)
    verdict = described_class.unsafe_html?(value, tags: tags, attributes: attributes)
    expect(refused(value).any?).to be(verdict)
    verdict
  end

  def refused(value)
    described_class.refused_parts(value, tags: tags, attributes: attributes)
  end

  def part(kind, element: nil, name: nil)
    described_class::RefusedPart.new(kind: kind, element: element, name: name)
  end

  describe '.unsafe_html? attribute-smuggled markup (M1)' do
    it 'rejects entity-encoded markup hidden in a data attribute (Bootstrap data-html sink)' do
      payload = '<a rel="popover" data-toggle="popover" data-html="true" ' \
                'data-content="&lt;img src=x onerror=alert(1)&gt;">x</a>'

      expect(unsafe?(payload)).to be true
    end

    it 'rejects entity-encoded markup hidden in an allowed attribute (title)' do
      expect(unsafe?('<span title="&lt;img src=x onerror=alert(1)&gt;">x</span>')).to be true
    end

    it 'rejects literal markup written into an attribute value' do
      expect(unsafe?('<a data-content="<img src=x onerror=alert(1)>">x</a>')).to be true
    end

    it 'accepts benign data-*/aria-* attributes with ordinary values' do
      expect(unsafe?('<span data-toggle="tooltip" aria-label="hi" title="plain">hi</span>')).to be false
    end

    it 'accepts ordinary layout markup and links' do
      expect(unsafe?('<p id="lead" style="color:red">t</p><a href="/x" target="_blank" rel="noopener">l</a>'))
        .to be false
    end
  end

  describe '.unsafe_html? with a TinyMCE state attribute' do
    [
      '<img data-mce-object="video" data-mce-p-onclick="x()" src="/x.png">',
      '<img data-mce-object="script" src="/x.png">',
      '<img data-mce-html="%3Cb%3Ex%3C%2Fb%3E" src="/x.png">',
      '<a href="/safe" data-mce-href="javascript:alert(1)">l</a>',
      '<p data-mce-bogus="1">t</p>',
      '<p Data-Mce-Style="color: red;">t</p>',
      '<a href="/safe" data-a.data-mce-href="javascript:alert(1)">l</a>',
      '<img aria-a.data-mce-object="script" src="/x.png">',
      '<p data-a.onmouseover="x()">t</p>'
    ].each do |value|
      it "refuses #{value}" do
        expect(unsafe?(value)).to be true
      end
    end

    it 'accepts a data attribute whose name only starts like one' do
      expect(unsafe?('<p data-mce="x" data-mceobject="y" data-mce_p="z">t</p>')).to be false
    end
  end

  describe 'PermissiveDataAttrScrubber' do
    # Both parsers of Loofah write each attribute name in lowercase, so only the scrubber itself can
    # get a name in capital letters.
    it 'refuses a data-mce- name in capital letters' do
      scrubber = described_class::PermissiveDataAttrScrubber.new
      scrubber.attributes = %w[href]

      expect(scrubber.send(:scrub_attribute?, 'data-MCE-href')).to be true
    end
  end

  describe '.unsafe_html? with an attribute value that TinyMCE splits' do
    no_break_space = 0xA0.chr(Encoding::UTF_8)

    # Each white space character of JavaScript that is no HTML white space.
    [0x0B, 0xA0, 0x1680, 0x180E, 0x2000, 0x200A, 0x2028, 0x2029, 0x202F, 0x205F, 0x3000, 0xFEFF].each do |code|
      it format('refuses U+%04X in a value with no quotes', code) do
        expect(unsafe?("<p title=a#{code.chr(Encoding::UTF_8)}onclick=x()>t</p>")).to be true
      end
    end

    [
      '<p title=a"b>c" onclick="x()">t</p>',
      %(<p title=a'b>c' onclick="x()">t</p>),
      '<p title = a"b>t</p>',
      "<a href=/safe title=a#{no_break_space}data-mce-href=javascript:alert(1)>l</a>",
      "<p><img src=/x.png alt=a#{no_break_space}data-mce-object=script></p>"
    ].each do |value|
      it "refuses #{value}" do
        expect(unsafe?(value)).to be true
      end
    end

    # The HTML parser drops the second title attribute, so the parse does not hold its value.
    it 'refuses such a value in an attribute that the parser drops' do
      expect(unsafe?("<p title=x title=a#{no_break_space}onclick=x()>t</p>")).to be true
      expect(unsafe?('<p title=x title=a"b>c" onclick="x()">t</p>')).to be true
    end

    [
      '<a href=/page?id=5 title=plain>l</a>',
      %(<p title="a#{no_break_space}b" id='it"s'>t</p>),
      '<p title=a&nbsp;b>t</p>',
      %(<p>a#{no_break_space}"b" = 'c'</p>)
    ].each do |value|
      it "accepts #{value}" do
        expect(unsafe?(value)).to be false
      end
    end
  end

  # The HTML parser drops a tag that the value ends inside of, and TinyMCE reads that tag.
  describe '.unsafe_html? with a tag that the value ends inside of' do
    # The end tag makes an empty p element, which has the name of the tag that the parser drops.
    it 'refuses such a tag after an end tag of the same name' do
      expect(unsafe?(%(</p><p title=' onclick="x()">t</p>))).to be true
      expect(unsafe?(%(</p><p title=" onclick='x()'>t</p>))).to be true
    end

    it 'refuses such a tag with a line separator after its name' do
      expect(unsafe?(%(<p#{0x2028.chr(Encoding::UTF_8)} title=' onclick="x()">t</p>))).to be true
    end

    it 'refuses such an end tag' do
      expect(unsafe?("</p><p>t</p title='>")).to be true
    end

    it 'accepts a tag whose quoted value holds a ">" and ends' do
      expect(unsafe?(%(</p><p title="a > b" id='c > d'>t</p>))).to be false
    end
  end

  # TinyMCE reads the attributes of a start tag as groups: white space, text with no quote, then a
  # value in quotes. When it cannot read the next group, it ends the tag at the next ">".
  describe '.unsafe_html? with a tag that TinyMCE reads in another way' do
    no_break_space = 0xA0.chr(Encoding::UTF_8)

    {
      'a start tag that TinyMCE ends inside a value in quotes' => [
        '<p title="x"id=" onclick=x() >">t</p>',
        '<p title=" onclick=x() >" >t</p>',
        '<span title=" onclick=x() >"/>t</span>',
        '<p title="x" title=" onclick=x() >" >t</p>',
        '<p><img src="/x.png"alt=" data-mce-object=script data-mce-p-src=https://evil.test/x.js >"></p>'
      ],
      'an end tag that TinyMCE reads as text' => [
        '</p <p onclick=x()>>',
        '</p title="<p onclick=x()>">t</p>',
        "x</p#{no_break_space}<p#{no_break_space}onclick=x()>y</p>",
        '<i>a<p>b</i>c</p></x <i onclick=x()>>'
      ],
      'a start tag that TinyMCE reads as text' => ['</p><p/title=x title="<p onclick=x()>">t</p>'],
      'a DOCTYPE that TinyMCE reads as text' => [
        '</p><!doctype <p onclick=x()>t',
        '</p><!DocType x "<p onclick=x()>">t'
      ],
      # The HTML parser and TinyMCE read a DOCTYPE to its ">". The quote inside of it starts no value.
      'a tag after a DOCTYPE that holds a quote' => [
        %(</p><!DOCTYPE <p title="><p title=a#{no_break_space}onclick=x()>t</p>">),
        %(</p><!DOCTYPE <p title='><p title="x"id=" onclick=x() >">t</p>'>),
        %(</p><!DOCTYPE <p title="><a href=/safe title=a#{no_break_space}data-mce-href=javascript:alert(1)>l</a>">)
      ]
    }.each do |description, values|
      values.each do |value|
        it "refuses #{description}: #{value}" do
          expect(unsafe?(value)).to be true
        end
      end
    end

    [
      '<p title="x"id="y">t</p>',
      %(<p title = "a > b" id = 'c'>t</p>),
      %(<p\n  title="a > b"\n  id="c"\n>t</p>),
      '<p>a<br/>b<br />c</p><hr/>',
      '<p><img src="/x.png" alt="a > b" /></p>',
      '<!DOCTYPE html><p>t</p>',
      '</p><!DOCTYPE <p title="><p title="a b">t</p>'
    ].each do |value|
      it "accepts #{value.inspect}" do
        expect(unsafe?(value)).to be false
      end
    end
  end

  # TinyMCE reads all ASCII letters and digits after "&#" as one numeric character reference, and
  # takes the number at their start. The HTML parser ends the reference after the number. So TinyMCE
  # reads "&#106q;" as "j", and the HTML parser reads "jq;".
  describe '.unsafe_html? with a numeric character reference that TinyMCE reads in another way' do
    [
      '<p><a href="&#106q;avascript:alert(1)">l</a></p>',
      '<p><a href="&#x6aq;avascript:alert(1)">l</a></p>',
      '<p><a href="java&#9q;script:alert(1)">l</a></p>',
      '<p><img src="&#106q;avascript:alert(1)" alt="a"></p>',
      '<p><a href="&#109q;s-msdt:x">l</a></p>',
      "<p><a href='&#106q;avascript:alert(1)'>l</a></p>",
      '<p><a href=&#106q;avascript:alert(1)>l</a></p>',
      '<p title="a&#q;b">t</p>',
      '<p title="a&#xq;b">t</p>',
      '<p title="it&#8217s">t</p>'
    ].each do |value|
      it "refuses #{value}" do
        expect(unsafe?(value)).to be true
      end
    end

    # The HTML parser drops the second href attribute, so the parse does not hold its value.
    it 'refuses such a reference in an attribute that the parser drops' do
      expect(unsafe?('<p><a href="/safe" href="&#106q;avascript:alert(1)">l</a></p>')).to be true
    end

    # The HTML parser reads U+FFFD for such a number. TinyMCE reads U+0000, a lone surrogate, or two
    # characters that the number does not name. It reads "&#10659840;" as "j" and a lone surrogate.
    context 'with a number that is no character: 0, a surrogate, or a number above U+10FFFF' do
      [
        '<p title="a&#0;b">t</p>',
        '<p title="a&#x0000;b">t</p>',
        '<p title="a&#xD800;b">t</p>',
        '<p title="a&#57343;b">t</p>',
        '<p title="a&#1114112;b">t</p>',
        '<p title="a&#x110000;b">t</p>',
        '<p title="&lt;&#10659840; onmouseover=alert(1)&gt;">t</p>'
      ].each do |value|
        it "refuses #{value}" do
          expect(unsafe?(value)).to be true
        end
      end

      it 'refuses a number of 400 digits' do
        expect(unsafe?(%(<p title="a&##{'9' * 400};b">t</p>))).to be true
      end
    end

    # The last value holds such references in the text of an element. A text editor writes each
    # "<" of a text as a reference, so that text can hold no tag.
    [
      '<p><a href="/page?a=1&#38;b=2" title="&#106;&#x6a;&#X6A;">l</a></p>',
      '<p title="&#106;&#x6a; a&#106 b">t</p>',
      '<p title="a&#106 b&#106">t</p>',
      '<p title="Tom &amp; Jerry &#; &# 1">t</p>',
      '<p title="&#0106;&#55295;&#57344;&#128512;&#1114111;&#x10FFFF;">t</p>',
      '<p>it&#8217s a&#106q;b &#0; &#1114112;</p>'
    ].each do |value|
      it "accepts #{value}" do
        expect(unsafe?(value)).to be false
      end
    end
  end

  # The HTML standard has names that need no ";", such as "lt". In an attribute value, the HTML
  # parser keeps "&ltp;" as written. TinyMCE reads it as the text of an element, which is "<p;".
  describe '.unsafe_html? with a named character reference that TinyMCE reads in another way' do
    [
      '<p title="&ltp; onmouseover=alert(1)&gt;">t</p>',
      '<p title="&LTp; onmouseover=alert(1)&gt;">t</p>',
      '<p><a data-toggle="tooltip" data-html="true" title="&ltimg; src=x onerror=alert(1)&gt;">l</a></p>',
      '<p data-content="&ltb; onmouseover=alert(1)&gt;">t</p>',
      "<p title='&ltp; onmouseover=alert(1)&gt;'>t</p>",
      '<p title=&ltp;onmouseover=alert(1)&gt;>t</p>',
      '<p><a href="http://a.test/&quott;">l</a></p>',
      '<p title="&notit; a">t</p>',
      '<p title="&lt1; a">t</p>',
      '<p title="&ltccx; a">t</p>'
    ].each do |value|
      it "refuses #{value}" do
        expect(unsafe?(value)).to be true
      end
    end

    # The HTML parser drops the second title attribute, so the parse does not hold its value.
    it 'refuses such a reference in an attribute that the parser drops' do
      expect(unsafe?('<p title="a" title="&ltp; b">t</p>')).to be true
    end

    # The second value holds references that start with such a name and are longer. The fourth value
    # holds such names with no ";" after their letters and digits. The last value holds such
    # references in the text of an element.
    [
      '<p title="&lt; &amp; &quot; &gt; &nbsp; caf&eacute;">t</p>',
      '<p title="&notin; &ltimes; &parallel; &centerdot;">t</p>',
      '<p title="&foo; &x1;">t</p>',
      '<p><a href="/p?a=1&copy=2&reg;=3&notit=4" title="a &lt b &ltp c">l</a></p>',
      '<p>&ltp; onmouseover=alert(1)&gt; &notit;</p>'
    ].each do |value|
      it "accepts #{value}" do
        expect(unsafe?(value)).to be false
      end
    end

    # The scan holds the names in two lists. These examples check each name against the HTML parser.
    context 'with each name of the two lists' do
      let(:short_names) { described_class.const_get(:REFERENCE_NAMES_WITH_NO_SEMICOLON) }
      let(:longer_names) { described_class.const_get(:LONGER_REFERENCE_NAMES) }

      before { skip 'This Nokogiri has no HTML5 parser' unless defined?(Nokogiri::HTML5) }

      # The value that the HTML parser reads in an attribute, and the text that it reads in an element.
      def reads(reference)
        node = Nokogiri::HTML5.fragment(%(<i title="#{reference}">#{reference}</i>)).at('i')
        [node['title'], node.text]
      end

      it 'holds the 106 names that the HTML standard reads with no ";"' do
        expect(short_names.uniq.size).to eq(106)
      end

      it 'holds only names that the HTML parser reads in another way in an attribute value' do
        same = short_names.select do |name|
          in_attribute, in_text = reads("&#{name}q9;")
          in_attribute == in_text
        end

        expect(same).to be_empty
      end

      it 'refuses each name before a letter, a digit and ";"' do
        admitted = short_names.reject { |name| unsafe?(%(<p title="&#{name}q9;">t</p>)) }

        expect(admitted).to be_empty
      end

      it 'holds only longer references that the HTML parser reads in an attribute value' do
        as_written = longer_names.select { |name| reads("&#{name};").first == "&#{name};" }

        expect(as_written).to be_empty
      end

      it 'accepts each longer reference' do
        refused = longer_names.select { |name| unsafe?(%(<p title="&#{name};">t</p>)) }

        expect(refused).to be_empty
      end
    end
  end

  # TinyMCE removes each U+FEFF from the markup at a save in a text editor. So the stored value of
  # an attribute is another value than the one that the scan read.
  describe '.unsafe_html? with U+FEFF in an attribute value' do
    feff = 0xFEFF.chr(Encoding::UTF_8)

    [
      %(<p><a data-toggle="tooltip" data-html="true" title="<#{feff}img src=x onerror=alert(1)>">l</a></p>),
      '<p><a title="&lt;&#65279;img src=x onerror=alert(1)&gt;">l</a></p>',
      '<p><a href="java&#xFEFF;script:alert(1)">l</a></p>',
      %(<p><a href="ms-#{feff}msdt:x">l</a></p>),
      "<p><img src='java&#65279;script:alert(1)' alt='a'></p>",
      '<p title=a&#65279;b>t</p>',
      %(<p title="a#{feff}b">t</p>)
    ].each do |value|
      it "refuses #{value.dump}" do
        expect(unsafe?(value)).to be true
      end
    end

    it 'refuses U+FEFF in a tag name or an attribute name, as other markup outside the allowlist' do
      expect(unsafe?("<p#{feff}>t</p>")).to be true
      expect(unsafe?(%(<p ti#{feff}tle="a">t</p>))).to be true
    end

    # A text editor writes each "<" of a text as a reference, so that text can hold no tag.
    it 'accepts U+FEFF in the text of an element' do
      expect(unsafe?("<p>a#{feff}b &lt;#{feff}script&gt; &#65279;</p>")).to be false
    end

    it 'accepts a reference to another character in an attribute value' do
      expect(unsafe?('<p title="a&#65278;b&#8203;c">t</p>')).to be false
    end
  end

  # TinyMCE writes a style value again at a save in a text editor, and decodes a CSS hex escape.
  # The scan reads the value as a CSS parser does. The design keeps this difference.
  describe '.unsafe_html? with a style value that TinyMCE writes in another way' do
    # Loofah keeps a CSS escape as written from 2.25.3. An earlier Loofah decodes the escape, and the
    # scan then refuses the value.
    it 'accepts a CSS hex escape that TinyMCE decodes (intended)' do
      skip 'This Loofah decodes a CSS escape' if Gem::Version.new(Loofah::VERSION) < Gem::Version.new('2.25.3')

      expect(unsafe?('<p style="font-family: a\3b position\3a fixed">t</p>')).to be false
    end
  end

  describe '.unsafe_html? with mis-encoded input (M9)' do
    it 'returns a verdict instead of raising on invalid UTF-8' do
      value = (+"abc\xFF<p>ok</p>").force_encoding('UTF-8')

      expect { unsafe?(value) }.not_to raise_error
    end

    it 'still detects markup in a mis-encoded value' do
      value = (+"bad\xFF<script>alert(1)</script>").force_encoding('UTF-8')

      expect(unsafe?(value)).to be true
    end

    it 'does not mutate the caller-supplied string' do
      value = (+"abc\xFF").force_encoding('UTF-8')

      unsafe?(value)

      expect(value.bytes).to eq((+"abc\xFF").force_encoding('UTF-8').bytes)
    end
  end

  # String#translate removes the first marker of the locale on each line, anywhere in the line. A
  # marker right after `<` is not inside a tag, but the translation joins the `<` and the text after
  # the marker into a tag. So the scan also reads each translation.
  describe '.unsafe_html? with a tag that a translation joins' do
    it 'refuses a value whose translation shows a script or an event handler' do
      ["<!--:en-->x\n<<!--:en-->img src=x onerror=alert(1)><!--:-->",
       "<!--:-->x\n<<!--:en-->script>alert(1)</script>\n<!--:en-->"].each do |value|
        expect(unsafe?(value)).to be(true), value.inspect
      end
    end

    it 'passes a translated value with allowed markup in each translation' do
      expect(unsafe?({ en: "<p>Intro</p>\n<b>bold</b>", es: '<p>Hola</p>' }.to_translate)).to be false
    end
  end

  # Without quotes, whitespace ends an attribute value. Whitespace at the end of the URL value is
  # followed by no character of the value, so it passes. Whitespace before a character is refused.
  describe '.attribute_ending_url? and whitespace' do
    it 'refuses whitespace at the start or inside the value' do
      [' onerror=alert(1)', "\tx", "\fx", "\rx", 'a b', "a\nb"].each do |value|
        expect(described_class.attribute_ending_url?(value)).to be(true), value.inspect
      end
    end

    it 'passes whitespace at the end of the value' do
      ['https://x.test/a ', "https://x.test/a\n", "https://x.test/a\t\r\n"].each do |value|
        expect(described_class.attribute_ending_url?(value)).to be(false), value.inspect
      end
    end
  end

  # The data shortcode shows one translation of a translated value, without the markers that separate
  # the translations. So those markers pass, and the rules read each text that String#translate shows.
  describe '.attribute_ending_url? and translations' do
    it 'passes the markers of a translated URL' do
      translated = { en: 'https://x.test/en ', es: 'https://x.test/es' }.to_translate

      expect(described_class.attribute_ending_url?(translated)).to be false
    end

    it 'refuses a character that ends an attribute in a translation or after the markers' do
      [{ en: 'https://x.test/a b' }.to_translate, { en: 'x" onerror="alert(1)' }.to_translate,
       { en: 'https://x.test/<b>' }.to_translate, "#{{ en: 'https://x.test/' }.to_translate}\" onerror=\"alert(1)",
       "  #{{ en: 'https://x.test/' }.to_translate}"].each do |value|
        expect(described_class.attribute_ending_url?(value)).to be(true), value.inspect
      end
    end

    # String#translate shows a marker that is not at the start of a translation, and the `>` of the
    # marker ends an attribute with no quotes.
    it 'refuses a marker that an untranslated value or a translation shows' do
      ['https://x.test/a<!--:-->b', '<!--:en-->https://x.test/a<!--:es-->b<!--:-->'].each do |value|
        expect(described_class.attribute_ending_url?(value)).to be(true), value.inspect
      end
    end
  end

  # The scan of a URL value reads the value as the other checks do, also in invalid UTF-8 or in UTF-16.
  describe '.attribute_ending_url? with mis-encoded input' do
    it 'returns a verdict instead of raising on invalid UTF-8' do
      expect(described_class.attribute_ending_url?((+"https://x.test/\xFF").force_encoding('UTF-8'))).to be false
      expect(described_class.attribute_ending_url?((+"https://x.test/\xFF\" y").force_encoding('UTF-8'))).to be true
    end

    it 'returns a verdict instead of raising on UTF-16' do
      expect(described_class.attribute_ending_url?('https://x.test/a b'.encode('UTF-16LE'))).to be true
    end
  end

  # SQLite and PostgreSQL store a String in another encoding, such as UTF-16, as UTF-8 text, so the
  # page shows its tags. The scan reads such a String as UTF-8.
  describe '.unsafe_html? with a String in another encoding' do
    it 'reads a UTF-16 String as UTF-8' do
      expect(unsafe?('<script>alert(1)</script>'.encode('UTF-16LE'))).to be true
      expect(unsafe?('<b>bold</b>'.encode('UTF-16BE'))).to be false
    end

    it 'reads a String that Ruby cannot convert as its bytes, with no error' do
      expect(unsafe?((+'a+ADw-b').force_encoding('UTF-7'))).to be false
    end
  end

  describe '.too_large? (M16)' do
    it 'is true above the ceiling and false below it' do
      expect(described_class.too_large?('a' * (described_class::MAX_GATED_VALUE_BYTES + 1))).to be true
      expect(described_class.too_large?('a' * 100_000)).to be false
    end

    it 'accepts a long but clean post that the old 64 KiB cap refused' do
      long_clean = "<p>#{'word ' * 20_000}</p>" # ~100 KB, well over the old 64 KiB limit

      expect(long_clean.bytesize).to be > 64 * 1024
      expect(unsafe?(long_clean)).to be false
    end
  end

  # Each translated block adds top-level nodes to the parse. A CSS search of a fragment runs once
  # for each top-level node and merges the results, so its cost grows with the square of that
  # number. The gate must read each element once, and must still see the last block.
  describe '.unsafe_html? with many translated blocks' do
    def blocks(last)
      ('aa'..'zz').first(600).map { |key| "<!--:#{key}--><b>x</b><!--:-->" }.join + "<!--:en-->#{last}<!--:-->"
    end

    before do
      allow_any_instance_of(Nokogiri::XML::DocumentFragment).to receive(:css)
        .and_raise('a fragment-wide css search costs the square of the top-level node count')
    end

    it 'accepts clean blocks without a fragment-wide search' do
      expect(unsafe?(blocks('<p>y</p>'))).to be false
    end

    it 'accepts a benign style in the last block' do
      expect(unsafe?(blocks('<p style="text-align: center">y</p>'))).to be false
    end

    it 'refuses a disallowed tag in the last block' do
      expect(unsafe?(blocks('<p>y</p><svg><circle r="1"/></svg>'))).to be true
    end

    it 'refuses dangerous css in the last block' do
      expect(unsafe?(blocks('<p style="background: url(javascript:alert(1))">y</p>'))).to be true
    end

    it 'refuses markup in an attribute of the last block' do
      expect(unsafe?(blocks('<span title="&lt;img src=x onerror=alert(1)&gt;">y</span>'))).to be true
    end
  end

  # The HTML5 parser raises ArgumentError past its limits: 400 nested elements, or 400 attributes on
  # one element. The gate cannot scan such a value, so it must refuse it and not raise.
  describe '.unsafe_html? past the limits of the parser' do
    it 'accepts 399 nested elements' do
      expect(unsafe?("#{'<div>' * 399}x#{'</div>' * 399}")).to be false
    end

    it 'refuses 401 nested elements' do
      expect(unsafe?("#{'<div>' * 401}x#{'</div>' * 401}")).to be true
    end

    it 'refuses an element with 401 attributes' do
      attrs = (1..401).map { |i| "data-a#{i}=\"x\"" }.join(' ')

      expect(unsafe?("<p #{attrs}>y</p>")).to be true
    end
  end

  # The confirm step of the admin panel shows the refused parts of a value to a trusted author.
  describe '.refused_parts' do
    it 'names a refused element, and a refused attribute with its element' do
      expect(refused('<iframe src="/x"></iframe><p onclick="x()">t</p>'))
        .to contain_exactly(part(:element, element: 'iframe'), part(:attribute, element: 'p', name: 'onclick'))
    end

    it 'names a refused CSS property, and not a property that passes' do
      expect(refused('<p style="color: red; position: fixed">t</p>')).to eq([part(:css_property, name: 'position')])
    end

    it 'names the attribute that holds a script URL' do
      expect(refused('<a href="javascript:alert(1)">x</a>')).to eq([part(:attribute, element: 'a', name: 'href')])
    end

    it 'gives a comment as one part with no name' do
      expect(refused('<p>t</p><!-- note -->')).to eq([part(:comment)])
    end

    it 'gives an empty list for a value that passes' do
      expect(refused('<p style="color: red">text</p>')).to be_empty
      expect(unsafe?('<p style="color: red">text</p>')).to be false
    end

    it 'lists a refused part one time' do
      expect(refused('<iframe src="/a"></iframe><iframe src="/b"></iframe>')).to eq([part(:element, element: 'iframe')])
    end

    it 'names a refused part that only one translation holds' do
      expect(refused('<!--:en--><p>a</p><!--:--><!--:es--><p onclick="x()">b</p><!--:-->'))
        .to eq([part(:attribute, element: 'p', name: 'onclick')])
    end

    it 'names the attribute whose value holds markup' do
      expect(refused('<span title="&lt;img src=x&gt;">x</span>'))
        .to eq([part(:attribute_markup, element: 'span', name: 'title')])
    end

    it 'names a tag that the HTML parser drops' do
      expect(refused('<td>x</td>')).to eq([part(:dropped_tag, element: 'td')])
    end

    it 'gives other markup that the scan cannot name as one part' do
      expect(refused('<?php x ?><p>t</p>')).to eq([part(:other)])
    end

    it 'gives a value that the HTML parser cannot read as one part' do
      expect(refused("#{'<div>' * 401}x#{'</div>' * 401}")).to eq([part(:unparsable)])
    end

    {
      marker_in_tag: '<p <!--:en-->class="a">t</p>',
      cut_off_tag: '<p>t</p><a href="x',
      editor_tag: '<p title=a"b>t</p>',
      removed_character: "<a title=\"a#{0xFEFF.chr(Encoding::UTF_8)}b\">x</a>"
    }.each do |kind, value|
      it "gives a part of the kind #{kind} with no name" do
        expect(refused(value)).to include(part(kind))
      end
    end

    it 'gives each part a kind of the list of kinds' do
      parts = refused('<iframe></iframe><p onclick="x()" style="position: fixed">t</p><!-- note --><td>x</td>')

      expect(parts.map(&:kind)).to contain_exactly(:comment, :css_property, :dropped_tag, :element, :attribute)
      expect(described_class::REFUSED_PART_KINDS).to include(*parts.map(&:kind))
    end

    context 'when the examples count the parses' do
      it 'parses a value that passes one time for the verdict' do
        expect(described_class).to receive(:parse).once.and_call_original

        described_class.unsafe_html?('<p style="color: red">text</p>', tags: tags, attributes: attributes)
      end

      it 'parses a value that passes one time for the list' do
        expect(described_class).to receive(:parse).once.and_call_original

        expect(refused('<p style="color: red">text</p>')).to be_empty
      end

      # The scan searches for the names only in a value that it refuses.
      it 'parses a refused value one more time for the names' do
        expect(described_class).to receive(:parse).twice.and_call_original

        expect(refused('<p onclick="x()">t</p>')).to eq([part(:attribute, element: 'p', name: 'onclick')])
      end

      it 'gives a value beyond the size limit as one part, and does not parse it' do
        expect(described_class).not_to receive(:parse)

        expect(refused("<p>#{'a' * described_class::MAX_GATED_VALUE_BYTES}</p>")).to eq([part(:too_large)])
      end
    end
  end

  # cama_contact_form reads TRANSLATION_MARKER. The anchored form is internal to the gate.
  describe 'constants' do
    it 'keeps TRANSLATION_MARKER public and TRANSLATION_MARKER_ONLY private' do
      expect(described_class::TRANSLATION_MARKER).to be_a(Regexp)
      expect { described_class::TRANSLATION_MARKER_ONLY }.to raise_error(NameError, /private constant/)
    end
  end
end
