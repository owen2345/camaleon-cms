# The text editor of a trusted role reads markup as a browser

## Why

TinyMCE reads markup with missing or wrong end tags in another way than a browser. For
`<p>one <i>two</p><p>three</p>`, a page shows "three" in italics, and the text editor showed and
stored it as normal text. Small changes to the parser of TinyMCE cannot reach this kind of markup.
So the editor of a trusted role lets a browser document read the markup first.

## What Changes

- The editor of a trusted role reads content, an insert at the caret and a paste as a browser reads
  them. This applies when TinyMCE reads other elements in the markup, or text in other places
  (`design.md` D1, D6).
- A kept paste gets the elements that a browser makes too. The dialog box lists those elements, for
  example the `div` element after `<!--->`, where it listed a comment before.
- A `p` element that holds a link around a block is now split as a browser splits it. Before, the
  editor made a `div` element of the `p` element and kept the link whole (`design.md` D4).
- After such a split, the left-over `</p>` makes an empty paragraph, which a save stores as
  `<br />` (`design.md` D3).
- When the editor uses the browser reading, some parts change as a browser changes them
  (`design.md` D5). Examples are a CDATA section, and the text of a tag with no end at the end.
- Markup with more than 10,000 open elements keeps the reading of TinyMCE. Markup in which a browser
  opens many formatting elements again in each block keeps it too. So does markup with many tags
  after thousands of open elements (`design.md` D7).
- The editor of another role does not change.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `text-editor-trusted-markup`: a new requirement for the browser reading. The requirement for an
  element that holds a block changes for a `p` element whose inline element holds a block. Three
  other requirements change four scenarios for an administrator (`design.md` D9):
  - a `/` tag past 512 open elements
  - a CDATA section with a tag
  - a comment start with no end
  - a `br` element after a block in a `p` element
- `text-editor-paste-filter`: the dialog box and a kept paste show the markup after `<!--->` as a
  browser reads it, for a trusted role.
- `text-editor-empty-paragraphs`: the editor of a trusted role ends a CDATA section at its first `>`,
  as a browser does.

## Impact

- `app/assets/javascripts/camaleon_cms/admin/_data.js`.
- Specs: new examples in `spec/features/admin/text_editor_browser_reading_spec.rb`, and changed
  examples in `spec/features/admin/text_editor_trusted_markup_spec.rb`,
  `spec/features/admin/text_editor_paste_handlers_spec.rb`,
  `spec/features/admin/text_editor_character_reference_spec.rb`,
  `spec/features/admin/post_editor_empty_paragraph_spec.rb` and
  `spec/features/admin/post_editor_media_content_spec.rb`.
- The 2.9.5 upgrade guide and `docs/ai/ecosystem.md`.
