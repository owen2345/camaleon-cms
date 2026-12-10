# Refuse TinyMCE state attributes at save

## Why

The save scan (`CamaleonCms::UnsafeMarkup`) admits each `data-*` attribute by the form of its name.
TinyMCE 4.9.11 keeps its own state in `data-mce-` attributes, and a save in a text editor writes
some of them back as markup:

- The media plugin makes an element from `data-mce-object`, which can name any element, `script`
  too. It gives the element each `data-mce-p-<name>` attribute as `<name>`, and the unescaped value
  of `data-mce-html` as its content. Camaleon sets `media_filter_html` to `false`, so nothing
  filters that content.
- The serializer writes `data-mce-href`, `data-mce-src` and `data-mce-style` as `href`, `src` and
  `style`.

So a role without the unfiltered-content permission could store such attributes. When an
administrator opened that content in a text editor and saved it, the editor stored a script, an
event handler or a `javascript:` link. The page then showed it.

TinyMCE also reads some markup in another way than the HTML parser does (`design.md` D4 to D7 and
D11 to D13).
Examples are a name with a dot, an attribute value with no quotes, and a tag that the content ends
inside of. TinyMCE also ends some tags at another place, or reads them as text. So TinyMCE can read
an attribute or a value that the scan did not see.

## What Changes

- The scan refuses each attribute whose name starts with `data-mce-`, in any case.
- The scan refuses a `data-*` or `aria-*` name with a dot. It still admits each other `data-*` and
  `aria-*` attribute by the form of its name.
- The scan refuses a start tag with an attribute value with no quotes that holds a quote. It also
  refuses such a value with a white space character of JavaScript that is no HTML white space.
- The scan refuses each tag that a value ends inside of.
- The scan refuses a tag that TinyMCE ends at another `>` than the HTML parser, or reads as text.
  It also refuses a DOCTYPE that is not in capitals.
- The scan refuses an attribute value with a numeric character reference that TinyMCE reads in
  another way (`design.md` D11).
- The scan refuses an attribute value that holds U+FEFF, which TinyMCE removes at a save
  (`design.md` D12).
- The scan refuses an attribute value with a named character reference that TinyMCE reads in
  another way (`design.md` D13).
- The text editors keep the first of two attributes with one name, as the HTML parser does
  (`design.md` D8).
- The text editors remove no URL value. Their `setup` turns off the URL filter of TinyMCE
  (`design.md` D10).
- The text editors read each character reference as a browser reads it (`design.md` D14).
- This applies to each caller of the scan: post content, the summary, custom field values and the
  markup of the contact form plugin. A role that the scan trusts is not scanned, as before.

## Capabilities

### New Capabilities

- `text-editor-repeated-attributes`: a text editor keeps the first of two attributes with one name.
  It also removes no URL value.
- `text-editor-character-references`: a text editor reads a character reference as a browser reads
  it.

### Modified Capabilities

- `post-content-sanitization`: the post allowlist admits no `data-mce-` attribute and no name with a
  dot. The gate refuses a value with no quotes that TinyMCE splits, and each tag that a value ends
  inside of. It also refuses a tag that TinyMCE ends at another place or reads as text. It also
  refuses a numeric or a named character reference that TinyMCE reads in another way, and U+FEFF
  in an attribute value.
- `text-editor-paste-filter`: a paste keeps the first of two attributes with one name.

## Impact

- `lib/camaleon_cms/unsafe_markup.rb` and `app/assets/javascripts/camaleon_cms/admin/_data.js`.
- Specs: `spec/requests/security/tinymce_internal_attributes_spec.rb`,
  `spec/lib/camaleon_cms/unsafe_markup_spec.rb`,
  `spec/features/admin/text_editor_repeated_attribute_spec.rb`,
  `spec/features/admin/text_editor_character_reference_spec.rb` and new examples in
  `spec/features/admin/text_editor_paste_handlers_spec.rb`.
- The 2.9.5 upgrade guide, `docs/ai/ecosystem.md` and `docs/security/permissions.md` describe the
  change. The scan task `camaleon_cms:security:scan_content` lists stored values with such an
  attribute.
