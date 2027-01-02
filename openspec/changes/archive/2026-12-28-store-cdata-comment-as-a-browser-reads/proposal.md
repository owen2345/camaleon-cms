# The text editor of a trusted role keeps a comment that starts with `[CDATA[` hidden

## Why

A browser reads `<![CDATA[x]]>` as a comment in an element of HTML, and a page does not show it. In an
element of SVG or MathML, a browser reads the same markup as a CDATA section, and a page shows its text.
TinyMCE keeps both as one kind of comment in its document. At a save, it writes each comment that starts
with `[CDATA[` as a CDATA section. So the editor of a trusted role stored hidden text in a form that a page
shows:

- A `b`, `strong`, `em`, `sub`, `sup` or `font` element that held only such a section lost its tags. In a
  `foreignObject`, `desc`, `mi` or `annotation-xml` element, a page then showed the text of the section.
- A comment such as `<!--[CDATA[x]]-->` in an `svg` or `math` element became a section, and a page showed
  its text.
- A comment such as `<!--[CDATA[a>b]]-->` in an element of HTML became a section. A browser ends that
  section at the first `>`, and a page showed the text after it.

## What Changes

- The editor of a trusted role stores a comment that starts with `[CDATA[` as a CDATA section only in one
  place. That place is an element of HTML, and the text of the comment must end with `]]` and hold no `>`.
  A browser reads that section as the same comment. In each other case, the editor stores a comment, such
  as `<!--[CDATA[x]]-->`.
- A CDATA section that a browser reads as text stays a section where TinyMCE reads markup. Such a section
  is in an element of SVG or MathML. In an element whose content TinyMCE reads as text, such as `style`,
  the editor stores the text of the section with no section, as before.
- A formatting element, such as `b`, that holds only such a comment keeps its tags. TinyMCE already
  keeps the tags of an element that holds another comment.
- The rule applies to content, to an insert and to a paste.

The change has these limits:

- The editor of a role that is not trusted keeps the rules of TinyMCE.
- Content that an editor stored before this change does not change until an author saves it again. A
  section that already lost its element stays a section: the editor cannot tell it from a section that
  the author wrote.
- An open `<![CDATA[` at the end of content of HTML, outside an `svg` or `math` element, stays text. The
  `text-editor-trusted-markup` spec already states that rule.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `text-editor-trusted-markup`: a new requirement gives the stored form of a comment that starts with
  `[CDATA[`. No other requirement changes.

## Impact

- `app/assets/javascripts/camaleon_cms/admin/_data.js`.
- Specs: a new file `spec/features/admin/text_editor_cdata_comment_spec.rb`.
- The 2.9.5 upgrade guide and `CHANGELOG.md`.
