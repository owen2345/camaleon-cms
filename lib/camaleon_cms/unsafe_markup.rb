# frozen_string_literal: true

require 'loofah'
require 'strscan'
require 'rails-html-sanitizer'

module CamaleonCms
  # Scan-and-reject gate for authored rich text (audit findings M17 and the post-content policy).
  #
  # The security model is rejection, not transformation: an untrusted author's content is either
  # stored exactly as written or refused with an error naming the problem — it is never silently
  # rewritten. Stored content therefore always equals authored content, and the frontend may render
  # it verbatim, which is what the templates do (`raw` post content, `raw` editor field values).
  #
  # The admin controller of cama_contact_form calls this detector for its authored markup positions
  # too. The detector parses once and compares what the safe-list scrubber would remove against the
  # parse's own reserialization, so only a genuine removal registers —
  # never a spelling difference (`Tom & Jerry`, `<br/>`, quote style, tag case). Three structural
  # guards cover what that comparison cannot see: markup the parser drops instead of scrubbing,
  # a tag left open at the end of the value, and a translation marker sitting inside a tag (the
  # renderer deletes markers, so one inside a tag splices markup the gate never saw). The scan also
  # reads each translation of the value, which is the text that the page shows. One more guard reads
  # each tag of the source text as the HTML parser does. It refuses an attribute value with no quotes
  # that TinyMCE splits into attributes, and a tag that the value ends inside of. It also refuses a
  # tag that TinyMCE ends at another place or reads as text, and an attribute value with a
  # character reference that TinyMCE reads in another way. The last guard refuses U+FEFF in an
  # attribute value, which TinyMCE removes at a save.
  module UnsafeMarkup
    # Every gated value costs a parse, and both the number of values and their size are chosen by
    # the caller — bound the size so a pathological multi-megabyte value cannot drive a giant Loofah
    # parse. The ceiling is generous (an ordinary long article is well under it); callers surface an
    # over-size refusal with its own message via `too_large?`, and `unsafe_html?` keeps the check as a
    # fail-closed backstop for callers that do not pre-check.
    MAX_GATED_VALUE_BYTES = 2 * 1024 * 1024

    # Nothing below can find anything in a string holding none of these: the scrubber and the
    # serializer are both the identity function on it. `&` counts because entity decoding is a
    # rewrite, the private-use sentinels count because the translation-marker shield deletes any
    # supplied raw, and the control characters count because the HTML parser rewrites them.
    SANITIZER_SIGNIFICANT = /[<>&\u{E000}\u{E001}\u0000-\u0008\u000B\u000C\u000E-\u001F\u{FFFE}\u{FFFF}]/

    # A well-formed translation marker (`<!--:-->`, `<!--:en-->`). Any other `<!--` is refused:
    # the sanitizer strips comments, so a stray comment would register as a removal anyway, but an
    # unterminated one additionally swallows everything to the next `-->` when emitted.
    TRANSLATION_MARKER = /<!--:[\w|-]{0,5}-->/
    TRANSLATION_MARKER_ONLY = /\A#{TRANSLATION_MARKER}\z/
    private_constant :TRANSLATION_MARKER_ONLY

    # `<` only opens a tag when a name, a solidus or a markup declaration follows it — this is what
    # keeps `Age < 18` and `5 > 3` out of the tag scanners below.
    TAG_OPEN = %r{<[a-zA-Z/!?]}
    START_TAG_NAME = %r{<([a-zA-Z][a-zA-Z0-9]*)(?=[\s/>]|\z)}
    # One whole tag, quoted attribute values included, so a `>` inside an attribute does not look
    # like the end of the tag; an unterminated quote runs to the end of the value.
    TAG_SPAN = %r{<[a-zA-Z/!?][^"'>]*(?:(?:"[^"]*"?|'[^']*'?)[^"'>]*)*>?}

    # `data-*`/`aria-*` are admitted by shape: the set is open, they carry no behaviour of their
    # own (a data- attribute is inert without script; an aria- attribute only annotates), and
    # without them ordinary pasted Bootstrap-style markup would be refused for attributes no
    # rejection message names. The name has no dot. TinyMCE reads an attribute name as [\w:-]+, so
    # it splits data-a.onclick at the dot, and reads onclick as an attribute of its own.
    OPEN_ATTR_NAME = /\A(?:data|aria)-[a-zA-Z][-a-zA-Z0-9_]*\z/

    # TinyMCE keeps its own state in data-mce-* attributes. A save in the text editor writes some of
    # them back as markup. It makes an element from data-mce-object, with its attributes from
    # data-mce-p-* and its content from data-mce-html. It writes data-mce-href, data-mce-src and
    # data-mce-style as href, src and style. So the shape above does not admit these names. A save
    # in the editor removes only some of these names, so content that an author saves there can hold
    # one too.
    EDITOR_STATE_ATTR_NAME = /\Adata-mce-/i

    # The white space characters of JavaScript that are no HTML white space, for a character class.
    EDITOR_ONLY_WHITESPACE = '\u000B\u00A0\u1680\u180E\u2000-\u200A\u2028\u2029\u202F\u205F\u3000\uFEFF'
    private_constant :EDITOR_ONLY_WHITESPACE

    # TinyMCE reads an attribute value with no quotes in another way than the HTML parser does. The
    # HTML parser ends the value at a tab, a line feed, a form feed, a carriage return or a space.
    # TinyMCE also ends it at each other white space character of JavaScript, such as a no-break
    # space. TinyMCE also reads a quote in the value as the start of a quoted value, which can end
    # after the `>` of the tag. So TinyMCE reads the rest of the value, or the text after the tag, as
    # attributes of their own. A JavaScript engine with older Unicode data also reads U+180E as white
    # space.
    EDITOR_SPLIT_CHARACTER = /["'#{EDITOR_ONLY_WHITESPACE}]/

    # TinyMCE reads all ASCII letters and digits after `&#` as one numeric character reference, and
    # takes the number at their start. The HTML parser ends the reference after the number. So TinyMCE
    # reads `&#106q;` as `j`, and the HTML parser reads `jq;`. The expression finds a reference whose
    # letters and digits are not only a decimal number, or `x` and a hexadecimal number.
    EDITOR_LOOSE_REFERENCE = /&#(?!(?:[0-9]+|[xX][0-9a-fA-F]+)(?![a-zA-Z0-9]))[a-zA-Z0-9]/
    # A numeric character reference with its number: a decimal number, or `x` and a hexadecimal number.
    NUMERIC_REFERENCE = /&#(?:([0-9]+)|[xX]([0-9a-fA-F]+))/
    # The number of digits of the largest character number, U+10FFFF, as a decimal number.
    CHARACTER_NUMBER_DIGITS = 7
    private_constant :EDITOR_LOOSE_REFERENCE, :NUMERIC_REFERENCE, :CHARACTER_NUMBER_DIGITS

    # The names of the HTML standard that need no `;`. The HTML parser reads `&lt` as `<`. In the text
    # of an element, it reads such a name also before a letter or a digit. In an attribute value, it
    # then keeps the text as written. TinyMCE reads `&`, letters and digits, and `;` in an attribute
    # value as the text of an element. So TinyMCE reads `&ltp;` there as `<p;`.
    REFERENCE_NAMES_WITH_NO_SEMICOLON = %w[
      AElig AMP Aacute Acirc Agrave Aring Atilde Auml COPY Ccedil ETH Eacute Ecirc Egrave Euml GT
      Iacute Icirc Igrave Iuml LT Ntilde Oacute Ocirc Ograve Oslash Otilde Ouml QUOT REG THORN
      Uacute Ucirc Ugrave Uuml Yacute aacute acirc acute aelig agrave amp aring atilde auml brvbar
      ccedil cedil cent copy curren deg divide eacute ecirc egrave eth euml frac12 frac14 frac34 gt
      iacute icirc iexcl igrave iquest iuml laquo lt macr micro middot nbsp not ntilde oacute ocirc
      ograve ordf ordm oslash otilde ouml para plusmn pound quot raquo reg sect shy sup1 sup2 sup3
      szlig thorn times uacute ucirc ugrave uml uuml yacute yen yuml
    ].freeze
    # The named character references of the standard that start with such a name and are longer. The
    # HTML parser and TinyMCE read each of them in the same way.
    LONGER_REFERENCE_NAMES = %w[
      centerdot copysr divideontimes gtcc gtcir gtdot gtlPar gtquest gtrapprox gtrarr gtrdot
      gtreqless gtreqqless gtrless gtrsim ltcc ltcir ltdot lthree ltimes ltlarr ltquest ltrPar ltri
      ltrie ltrif notin notinE notindot notinva notinvb notinvc notni notniva notnivb notnivc
      parallel timesb timesbar timesd
    ].freeze
    # Finds `&`, a name that needs no `;`, more letters or digits, and `;`. It skips the longer
    # references of the standard.
    EDITOR_NAMED_REFERENCE = /
      &(?!(?:#{LONGER_REFERENCE_NAMES.join('|')});)
      (?:#{REFERENCE_NAMES_WITH_NO_SEMICOLON.join('|')})[a-zA-Z0-9]++;
    /x
    private_constant :REFERENCE_NAMES_WITH_NO_SEMICOLON, :LONGER_REFERENCE_NAMES, :EDITOR_NAMED_REFERENCE

    # U+FEFF. TinyMCE puts this character in the content as a mark of its own, and removes each one
    # from the markup at a save in a text editor.
    EDITOR_REMOVED_CHARACTER = 0xFEFF.chr(Encoding::UTF_8).freeze
    private_constant :EDITOR_REMOVED_CHARACTER

    # The parts of a tag, as the HTML parser reads them. An attribute name can start with `=`.
    TAG_START = %r{</?[a-zA-Z][^\t\n\f\r />]*}
    TAG_END = />/
    ATTRIBUTE_GAP = %r{[\t\n\f\r /]*}
    ATTRIBUTE_NAME = %r{=?[^\t\n\f\r />=]*}
    VALUE_START = /[\t\n\f\r ]*=[\t\n\f\r ]*/
    QUOTED_VALUE = /"[^"]*"?|'[^']*'?/
    UNQUOTED_VALUE = /[^\t\n\f\r >]*/
    # The HTML parser reads a DOCTYPE to the next `>`, and TinyMCE reads a DOCTYPE in capitals the same
    # way. So a `<` inside of a DOCTYPE starts no tag.
    DOCTYPE = /<!(?i:doctype)[^>]*>?/
    DOCTYPE_OR_TAG_START = /#{DOCTYPE}|#{TAG_START}/
    private_constant :TAG_START, :TAG_END, :ATTRIBUTE_GAP, :ATTRIBUTE_NAME, :VALUE_START, :QUOTED_VALUE,
                     :UNQUOTED_VALUE, :DOCTYPE, :DOCTYPE_OR_TAG_START

    # The parts of a tag, as TinyMCE reads them. TinyMCE reads an end tag only as </name>. It reads
    # the attributes of a start tag as groups: white space, text with no quote, then a value in
    # quotes. When it cannot read the next group, it ends the tag at the next `>`, which can be
    # inside a value in quotes. Then it reads the text before that `>` as attributes.
    EDITOR_WHITESPACE = /[\t\n\f\r #{EDITOR_ONLY_WHITESPACE}]/
    EDITOR_END_TAG = %r{\A</[a-zA-Z][-a-zA-Z0-9_:.]*>\z}
    EDITOR_TAG_NAME = %r{<[a-zA-Z][-a-zA-Z0-9_:.]*(?=[\t\n\f\r />])}
    EDITOR_VALUE_START = /#{EDITOR_WHITESPACE}[^"'>]+/
    EDITOR_QUOTED_VALUE = /"[^"]*"|'[^']*'/
    EDITOR_EMPTY_TAG_END = %r{(?:/|#{EDITOR_WHITESPACE}+)>}
    QUOTE = /["']/
    # The HTML parser drops a DOCTYPE in any case, with the text to the next `>`. TinyMCE reads only
    # <!DOCTYPE in capitals as a DOCTYPE. It reads any other one as text, and a tag inside of it as a tag.
    EDITOR_TEXT_DOCTYPE = /<!(?!DOCTYPE)(?i:doctype)/
    private_constant :EDITOR_WHITESPACE, :EDITOR_END_TAG, :EDITOR_TAG_NAME, :EDITOR_VALUE_START,
                     :EDITOR_QUOTED_VALUE, :EDITOR_EMPTY_TAG_END, :QUOTE, :EDITOR_TEXT_DOCTYPE

    # A character that ends an HTML attribute value. A URL can encode each of them (%22 for `"`, %27 for `'`).
    URL_ATTRIBUTE_END = /["'<>`]/
    # The whitespace that ends an attribute value with no quotes, as the HTML parser reads it.
    HTML_WHITESPACE = /[\t\n\f\r ]/

    # One part of a value that the scan refuses, which refused_parts gives. `kind` is one of
    # REFUSED_PART_KINDS. `element` is the name of an element or of a tag, and `name` is the name of
    # an attribute or of a CSS property. A member that the kind does not use is nil. Two parts are
    # equal when their three members are equal.
    RefusedPart = Struct.new(:kind, :element, :name, keyword_init: true)

    # The kinds of a refused part. These kinds have names:
    # - :element has the name of an element outside the allowlist.
    # - :attribute has an element and the name of an attribute that the scan refuses on it. An
    #   attribute with a script URL is such an attribute.
    # - :css_property has the name of a CSS property that the scan refuses in a style value.
    # - :attribute_markup has an element and the name of an attribute whose value holds markup.
    # - :dropped_tag has the name of a tag that the HTML parser drops.
    # The other kinds have no name: a comment, a translation marker inside a tag, a tag that the
    # value ends inside of, a tag or a value that TinyMCE reads in another way than a browser, U+FEFF
    # in an attribute value, markup that the HTML parser cannot read, a value over the size limit,
    # and other markup that the scan cannot name.
    REFUSED_PART_KINDS = %i[
      element attribute css_property attribute_markup dropped_tag comment marker_in_tag cut_off_tag
      editor_tag removed_character unparsable too_large other
    ].freeze

    # The name of the property at the start of a CSS declaration with no white space.
    CSS_PROPERTY_NAME = /\A(-?[a-zA-Z_][-a-zA-Z0-9_]*):/
    private_constant :CSS_PROPERTY_NAME

    # rails-html-sanitizer >= 1.6 exposes the scrubber under Rails::HTML (all caps); older releases
    # (valid with Rails 6.1/7.0, which this gem supports) expose only Rails::Html. Resolve whichever
    # the host bundled so the engine loads across the whole supported range.
    PERMIT_SCRUBBER_BASE = defined?(Rails::HTML::PermitScrubber) ? Rails::HTML::PermitScrubber : Rails::Html::PermitScrubber

    class PermissiveDataAttrScrubber < PERMIT_SCRUBBER_BASE
      private

      def scrub_attribute?(name)
        return false if name.to_s.match?(OPEN_ATTR_NAME) && !name.to_s.match?(EDITOR_STATE_ATTR_NAME)

        super
      end
    end

    class << self
      # True when `value` contains markup outside the given allowlist (or one of the structural
      # shapes above). Callers reject the save when this is true for an untrusted author.
      #
      # The page shows String#translate of the value. translate removes the first marker of the
      # locale on each line, anywhere in the line. So a `<` right before such a marker forms a tag
      # with the text after the marker. The scan reads the stored text and each translation.
      def unsafe_html?(value, tags:, attributes:)
        string = scannable_string(value)
        return false unless string.match?(SANITIZER_SIGNIFICANT)
        return true if string.bytesize > MAX_GATED_VALUE_BYTES

        scanned_texts(string).any? { |text| unsafe_text?(text, tags, attributes) }
      end

      # The refused parts of `value`, as a list of RefusedPart with each part one time. The list is
      # empty exactly when unsafe_html? is false for the same arguments, because the two methods read
      # the value with the same checks. The scan searches for the names only in a text that it
      # refuses. So a value that passes costs the same as in unsafe_html?, and a refused text costs
      # one more parse. A value over the size limit gives one part, and the scan does not parse it.
      def refused_parts(value, tags:, attributes:)
        string = scannable_string(value)
        return [] unless string.match?(SANITIZER_SIGNIFICANT)
        return [refused_part(:too_large)] if string.bytesize > MAX_GATED_VALUE_BYTES

        scanned_texts(string).flat_map { |text| text_refused_parts(text, tags, attributes) }.uniq
      end

      # Each text that String#translate shows for the string: each translation, or the string itself
      # when it has no translation. String#translations keeps its result on the String, and dup copies
      # that result. So this method reads the translations of a String.new copy, which has no result of
      # an earlier text. A string with no marker has no translation, so it needs no copy and no split.
      def shown_texts(string)
        return [string] unless string.include?('<!--:')

        String.new(string).translations_array
      end

      # True when the value exceeds the parse-cost ceiling. Callers refuse it with a size-specific
      # message rather than the markup message — an over-size value may be perfectly clean.
      def too_large?(value)
        value.to_s.bytesize > MAX_GATED_VALUE_BYTES
      end

      # True when `value` carries a script-capable URI scheme (javascript:, vbscript:, or a
      # non-raster data: URI), tolerant of the gap characters and entity encodings a browser
      # strips. For values a renderer emits into a URL position (href/src).
      def dangerous_uri?(value)
        CamaleonCms::ContentSecurity.blocked_scheme?(value.to_s)
      end

      # True when a URL value holds a character that ends an HTML attribute: a quote, an angle
      # bracket, a backtick, or whitespace before another character. A page can put the value
      # inside a tag, as in <img src="[data field='photo']">. Without quotes, as in
      # <img src=https://cdn.test/[data field='photo']>, whitespace ends the value, and the characters
      # after it become a new attribute. So leading whitespace is refused too. Whitespace at the end
      # passes: no character of the value follows it.
      # A translated value holds the translation markers that the admin form writes. The data shortcode
      # shows one translation, without the markers that separate the translations. So those markers
      # pass, and both rules read each text that String#translate shows. translate removes only the
      # first marker of the locale on each line, so a shown text can keep a marker. A value with no
      # translation keeps each marker.
      # The check reads the value as unsafe_html? does, so a value in another encoding gets a verdict.
      def attribute_ending_url?(value)
        string = scannable_string(value)
        string.gsub(TRANSLATION_MARKER, '').match?(URL_ATTRIBUTE_END) ||
          shown_texts(string).any? do |url|
            url.match?(URL_ATTRIBUTE_END) || url.rstrip.match?(HTML_WHITESPACE)
          end
      end

      # The gate only reads, never stores. A value in another encoding, or with invalid bytes, makes
      # a `match?` of the scan raise ArgumentError -- a 500 on save and an abort of the scan task --
      # so the scan reads a UTF-8 copy. A database stores a valid String in another encoding, such
      # as UTF-16, as UTF-8 text, so the copy converts it. Any other value is read as scrubbed bytes:
      # invalid byte sequences cannot spell markup. The stored bytes are never touched (reject, don't
      # transform).
      def scannable_string(value)
        string = value.to_s
        return string if string.encoding == Encoding::UTF_8 && string.valid_encoding?

        utf8_copy(string) || string.b.force_encoding(Encoding::UTF_8).scrub
      end

      private

      # The stored text, and each text that the page shows for it.
      def scanned_texts(string)
        [string, *shown_texts(string)].uniq
      end

      def refused_part(kind, element: nil, name: nil)
        RefusedPart.new(kind: kind, element: element, name: name).freeze
      end

      # True when the scan refuses one text: the stored value or one translation of it. The method
      # stops at the first refused part.
      def unsafe_text?(string, tags, attributes)
        scan_text(string, tags, attributes, named: false) { return true }
        false
      end

      # The refused parts of one text. A first pass gives the verdict, so a text that passes costs no
      # search for names. The last check gives a part of the kind :other when it finds no name for
      # the markup that it removed. The list keeps that part only when it holds no other part: a
      # check before it names a comment, which the last check removes too.
      def text_refused_parts(string, tags, attributes)
        return [] unless unsafe_text?(string, tags, attributes)

        parts = []
        scan_text(string, tags, attributes, named: true) { |part| parts << part }
        parts.size > 1 ? parts - [refused_part(:other)] : parts
      end

      # The checks of the scan for one text, in one list for unsafe_html? and refused_parts, so the
      # two methods cannot disagree. The method gives each refused part to the block. With `named`,
      # the last check also finds the names of the elements and the attributes that it removes.
      def scan_text(string, tags, attributes, named:, &block)
        return unless string.match?(SANITIZER_SIGNIFICANT)

        scan_source(string, &block)
        shielded = string.gsub(CamaleonRecord::TRANSLATION_TAG_HIDE_REGEX, CamaleonRecord::TRANSLATION_TAG_HIDE_MAP)
        fragment = parse(shielded)
        return yield(refused_part(:unparsable)) if fragment.nil?

        # The checks below change only attribute values, so one list of the elements serves all of them.
        nodes = elements(fragment)
        scan_attributes(nodes, &block)
        baseline = fragment.to_s
        dropped_tag_names(shielded, nodes).each { |name| yield refused_part(:dropped_tag, element: name) }
        scan_removals(fragment, nodes, baseline, scrubber_for(tags, attributes), named: named, &block)
      end

      # The checks that read the source text, before the parse.
      def scan_source(string)
        yield refused_part(:comment) if disallowed_comment?(string)
        yield refused_part(:marker_in_tag) if marker_inside_tag?(string)
        yield refused_part(:cut_off_tag) if unterminated_tag?(string)
        yield refused_part(:editor_tag) if editor_reads_another_tag?(string)
      end

      # The checks that read the attribute values of the parse.
      # The css scrubber reformats whitespace while it scrubs, so a benign `text-align: center`
      # would register as a removal in the last check. So the first check here reads the style values
      # (whitespace-insensitively) and normalizes them on the tree. The last check then sees
      # identical css on both sides, and only element/attribute removals register.
      def scan_attributes(nodes, &block)
        scan_css!(nodes, &block)
        scan_attribute_markup(nodes, &block)
        yield refused_part(:removed_character) if attribute_holds_removed_character?(nodes)
      end

      # The last check. One parse, not two: scrub the fragment already built, so both sides of the
      # comparison share the same parser and serializer and only a genuine removal differs. With
      # `named`, the check reads the attribute names of each element before the scrub and after it.
      def scan_removals(fragment, nodes, baseline, scrubber, named:, &block)
        attribute_names = nodes.map { |node| node.attribute_nodes.map(&:name) } if named
        return if fragment.scrub!(scrubber).to_s == baseline

        parts = named ? scrubbed_parts(nodes, attribute_names) : []
        parts = [refused_part(:other)] if parts.empty?
        parts.each(&block)
      end

      # The elements and the attributes that the scrubber removed. The scrubber takes a removed
      # element out of the parse and leaves its children there, so only a removed element has no
      # parent. It does not read the attributes of an element that it removes.
      def scrubbed_parts(nodes, attribute_names)
        nodes.each_with_index.flat_map do |node, index|
          next [refused_part(:element, element: node.name)] if node.parent.nil?

          (attribute_names[index] - node.attribute_nodes.map(&:name)).map do |name|
            refused_part(:attribute, element: node.name, name: name)
          end
        end
      end

      # True when TinyMCE reads a tag of the text in another way than the HTML parser does. The check
      # reads the source text, as the HTML parser reads a tag.
      # - A start tag holds an attribute value with no quotes that TinyMCE splits. The parse does not
      #   hold each value: the parser drops an attribute whose name the tag already has. TinyMCE reads
      #   an end tag with attributes as text, so only a start tag counts.
      # - A start tag holds an attribute value with a character reference that TinyMCE reads in
      #   another way. The stored value is then another value than the one that the parse holds.
      # - The text ends inside a tag, for example in a quoted value that does not end. The parser
      #   drops such a tag, and TinyMCE reads it. markup_dropped? does not see each such tag. An end
      #   tag can make an element with the name of the dropped tag. A white space character of
      #   JavaScript after the name of the dropped tag hides that name too.
      # - TinyMCE ends a tag at another `>` than the HTML parser, or reads the tag as text. Then it
      #   reads a part of the tag, or a tag inside of it, that the parser reads as a value or drops.
      # The check reads the text of a DOCTYPE as no tag. A quote in that text starts no value, so it
      # cannot hide the tags after the DOCTYPE from the check.
      def editor_reads_another_tag?(string)
        return true if string.match?(EDITOR_TEXT_DOCTYPE)

        scanner = StringScanner.new(string)
        while scanner.skip_until(DOCTYPE_OR_TAG_START)
          next if scanner.matched.start_with?('<!')

          start = scanner.pos - scanner.matched_size
          start_tag = !scanner.matched.start_with?('</')
          verdict = tag_verdict(scanner)
          return true if verdict == :cut_off || (verdict == :another_value && start_tag)
          return true unless editor_reads_tag?(string.byteslice(start, scanner.pos - start))
        end
        false
      end

      # True when TinyMCE reads the text of one tag, from its `<` to its `>`, as that one tag.
      def editor_reads_tag?(tag)
        return tag.match?(EDITOR_END_TAG) if tag.start_with?('</')

        scanner = StringScanner.new(tag)
        return false unless scanner.skip(EDITOR_TAG_NAME)

        value = nil
        while scanner.skip(EDITOR_VALUE_START)
          value = scanner.pos
          break unless scanner.skip(EDITOR_QUOTED_VALUE)
        end
        editor_tag_end?(scanner, value)
      end

      # True when TinyMCE ends the tag at the end of the text. The scanner is after the last group
      # that TinyMCE read, and `value` is the start of the last value that it tried to read. When no
      # `>` follows the last group, TinyMCE goes back to that value and takes the text to the next `>`.
      def editor_tag_end?(scanner, value)
        return scanner.eos? if scanner.skip(TAG_END)
        return false if scanner.match?(QUOTE)

        if value
          scanner.pos = value
          scanner.skip_until(TAG_END)
        else
          scanner.skip(EDITOR_EMPTY_TAG_END)
        end
        scanner.eos?
      end

      # Reads the attributes of one tag. Gives :cut_off when the text ends inside the tag, and
      # :another_value when TinyMCE reads a value in another way than the HTML parser.
      def tag_verdict(scanner)
        verdict = :plain
        loop do
          scanner.skip(ATTRIBUTE_GAP)
          return verdict if scanner.skip(TAG_END)
          return :cut_off if scanner.eos?

          scanner.skip(ATTRIBUTE_NAME)
          next unless scanner.skip(VALUE_START)

          verdict = :another_value if editor_reads_another_value?(scanner)
        end
      end

      # Reads one attribute value. True when a value with no quotes holds a character at which TinyMCE
      # splits it, or when the value holds a character reference that TinyMCE reads in another
      # way.
      def editor_reads_another_value?(scanner)
        quoted = scanner.scan(QUOTED_VALUE)
        return editor_reads_another_reference?(quoted) if quoted

        value = scanner.scan(UNQUOTED_VALUE)
        value.match?(EDITOR_SPLIT_CHARACTER) || editor_reads_another_reference?(value)
      end

      # True when the text holds a character reference that TinyMCE reads in another way than the HTML
      # parser.
      # - The letters and digits after `&#` are not only a number.
      # - The number is no character: 0, a surrogate, or a number above U+10FFFF. The HTML parser
      #   reads U+FFFD there. TinyMCE reads U+0000, a lone surrogate, or two characters that the
      #   number does not name.
      # - A name that needs no `;` has more letters or digits and `;` after it, as in `&ltp;`. The HTML
      #   parser keeps that text as written, and TinyMCE reads `<p;`.
      def editor_reads_another_reference?(text)
        text.match?(EDITOR_LOOSE_REFERENCE) || text.match?(EDITOR_NAMED_REFERENCE) ||
          text.scan(NUMERIC_REFERENCE).any? { |decimal, hexadecimal| !character_number?(decimal, hexadecimal) }
      end

      # True when the number of a reference is the number of a character. A number with more digits
      # than U+10FFFF has is none, so the method makes no Integer from a very long number.
      def character_number?(decimal, hexadecimal)
        digits = (decimal || hexadecimal).sub(/\A0+/, '')
        return false if digits.length > CHARACTER_NUMBER_DIGITS

        number = decimal ? digits.to_i : digits.to_i(16)
        number.between?(1, 0xD7FF) || number.between?(0xE000, 0x10FFFF)
      end

      # Prefer the HTML5 parser (browser-parity) only when it is actually available: the method
      # arrived in loofah 2.21, so guard on the method itself, not on `Nokogiri::HTML5` (present
      # since nokogiri 1.11) -- an older loofah with a newer nokogiri would otherwise NoMethodError.
      # The HTML5 parser raises ArgumentError past its limits: more than 400 nested elements, or
      # more than 400 attributes on one element. The gate cannot scan such a value, so parse gives
      # nil and the caller refuses the value.
      def parse(string)
        if Loofah.respond_to?(:html5_fragment) && defined?(Nokogiri::HTML5)
          Loofah.html5_fragment(string)
        else
          Loofah.fragment(string)
        end
      rescue ArgumentError
        nil
      end

      # The UTF-8 copy of a valid String in another encoding, or nil when Ruby cannot convert it
      # (UTF-7). A binary String keeps its bytes, which are often UTF-8 already.
      def utf8_copy(string)
        return if string.encoding == Encoding::BINARY || !string.valid_encoding?

        string.encode(Encoding::UTF_8, invalid: :replace, undef: :replace)
      rescue EncodingError
        nil
      end

      def scrubber_for(tags, attributes)
        PermissiveDataAttrScrubber.new.tap do |scrubber|
          scrubber.tags = tags
          scrubber.attributes = attributes
        end
      end

      # Scrub every style attribute with the same css scrubber the safe-list scrub uses, compare
      # declaration-by-declaration ignoring the scrubber's benign rewrites (whitespace, a trailing
      # semicolon), and write the scrubbed form back so the later serialization comparison cannot
      # re-register it. A surviving difference means the scrubber refused part of the css
      # (expression(), url(javascript:), a disallowed property) — dangerous, report it.
      # The check reads a style value as a CSS parser does. TinyMCE writes each style value again at a
      # save in a text editor. It splits the declarations first, and then decodes a hex escape such as
      # \3b. So a save by a trusted role there can store a declaration that this check refuses, such as
      # position: fixed. The check has no rule for such an escape (intended).
      def scan_css!(nodes, &block)
        nodes.each do |node|
          next unless node.has_attribute?('style')

          original = node['style'].to_s
          scrubbed = Loofah::HTML5::Scrub.scrub_css(original)
          node['style'] = scrubbed
          written = css_declarations(original)
          kept = css_declarations(scrubbed)
          css_parts(written - kept).each(&block) if written != kept
        end
      end

      # The refused parts of the declarations that the css scrubber did not keep as written: one
      # part for each property name. A declaration whose property name the scan cannot read gives a
      # part of the kind :other. So does a style value that the scrubber changed in another way.
      def css_parts(declarations)
        parts = declarations.map do |declaration|
          name = declaration[CSS_PROPERTY_NAME, 1]
          name ? refused_part(:css_property, name: name.downcase) : refused_part(:other)
        end
        parts.empty? ? [refused_part(:other)] : parts.uniq
      end

      # Every element of the parse. Do not use `fragment.css`: a fragment runs the query once for
      # each top-level node and adds each result to the set so far, so its cost grows with the
      # square of the number of top-level nodes. A value with many translated blocks has many
      # top-level nodes (20,000 markers took about 27 s). This loop reads each element once and uses
      # no recursion, so a deep tree cannot exhaust the stack. Only an element contains elements,
      # so the loop reads no text or comment node.
      def elements(fragment)
        found = []
        pending = fragment.element_children.to_a
        until pending.empty?
          node = pending.pop
          found << node
          pending.concat(node.element_children.to_a)
        end
        found
      end

      def css_declarations(css)
        css.gsub(/\s+/, '').split(';').reject(&:empty?)
      end

      # Any `<!--` that is not a well-formed translation marker. A bare `-->` is ordinary text.
      def disallowed_comment?(string)
        string.gsub(TRANSLATION_MARKER, '').include?('<!--')
      end

      # A tag opened after the last `>` is never completed inside this value.
      def unterminated_tag?(string)
        string.rpartition('>').last.match?(TAG_OPEN)
      end

      # Every tag the author wrote has to appear in the parse. Compared by name rather than by
      # count, because the parser *inserts* elements too — an implied `<tbody>` would otherwise
      # cancel out a dropped `<td>` and let the pair through. The method gives the names of the
      # tags that the parse does not hold.
      def dropped_tag_names(shielded, nodes)
        written = shielded.scan(START_TAG_NAME).flatten.map(&:downcase).tally
        return [] if written.empty?

        parsed = nodes.map { |node| node.name.downcase }.tally
        written.select { |name, count| parsed.fetch(name, 0) < count }.keys
      end

      # An attribute value that decodes to a tag-open is markup smuggled through an attribute the
      # scrubber keeps -- a data-*/aria-* attribute admitted by shape, or an allowed one like `title`.
      # A client-side `data-html` sink (Bootstrap tooltip/popover, and similar) injects such a value
      # as HTML at render. Entity-encoded markup (`&lt;img ...&gt;`) leaves no literal `<` in the
      # stored bytes, so `markup_dropped?` never sees it; but the parser has already entity-decoded
      # the value on the node, so a tag-open here is real markup the renderer would emit. Reject it
      # (never rewrite). A legitimate `<` in an attribute value (rare) must be entity-escaped by hand.
      def scan_attribute_markup(nodes)
        nodes.each do |node|
          node.attribute_nodes.each do |attr|
            next unless attr.value.to_s.match?(TAG_OPEN)

            yield refused_part(:attribute_markup, element: node.name, name: attr.name)
          end
        end
      end

      # True when an attribute value holds U+FEFF, as a character or as a character reference. TinyMCE
      # removes that character at a save in a text editor, so the editor stores another value than
      # the one that this scan read. The other value can hold a script URL or a tag-open. The text
      # of an element can hold U+FEFF: TinyMCE writes each `<` of a text as a reference.
      def attribute_holds_removed_character?(nodes)
        nodes.any? do |node|
          node.attribute_nodes.any? { |attr| attr.value.to_s.include?(EDITOR_REMOVED_CHARACTER) }
        end
      end

      # A translation marker separates whole translated blocks; it never belongs *inside* a tag.
      # The renderer deletes markers, so one inside a tag splices the halves into markup the
      # author never wrote and this gate never saw.
      def marker_inside_tag?(string)
        return false unless string.include?('<!--')

        tags = +''
        string.scan(/#{TRANSLATION_MARKER}|#{TAG_SPAN}/) do |match|
          tags << match unless match.match?(TRANSLATION_MARKER_ONLY)
        end
        tags.match?(TRANSLATION_MARKER)
      end
    end
  end
end
