# A trusted text editor reads an insert with the elements around the caret

## Why

A script, a paste and a plugin put markup into a text editor at the caret. The caret can be in an element
of `svg` or MathML, such as a `g` element. A browser then reads that markup with the rules of that
element. The editor read it with the rules of HTML:

- For `<style>x<!--y</style>z` at a caret in `<svg><g>`, a browser reads `y</style>z` as a comment with
  no end. The comment took the marker that TinyMCE puts after an insert. The insert stopped with a
  `TypeError`, and the content kept the markers of TinyMCE.
- The whole form `<style>x<!--y</style>z--></style>` failed too. TinyMCE ended the `style` element at
  the first end tag, and wrote `--&gt;` after it.
- A tag with no end, such as `<a b="`, left the character U+200B of the marker in the content.

Only the editor of a trusted role keeps an `svg` or `math` element, so only that role has such a caret.
The defect is older than the 2.9.5 work on the end of a script and of an element with raw text.

## What Changes

- The editor of a trusted role reads markup that goes in at the caret with the elements of `svg` and
  MathML around the caret. This applies to an insert, to a paste and to markup that a script sets at the
  selection.
- At such a caret, the rules for content in an `svg` element apply. An open comment or CDATA section
  gets its end, and a tag with no end leaves the markup.
- At such a caret, an element with raw text ends where a browser ends it, as in content.
- An end tag in that markup ends no element around the caret, as a browser reads it there.
- A caret in an element of HTML keeps the rules of today. So does the editor of a role that is not
  trusted.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `text-editor-script-end`: one new requirement. It gives the rules for markup that goes in at a caret in
  an element of `svg` or MathML.

## Impact

- `app/assets/javascripts/camaleon_cms/admin/_data.js`.
- Specs: `spec/features/admin/text_editor_script_end_spec.rb`.
- Docs: the 2.9.5 upgrade guide and `CHANGELOG.md`.
- No change of a hook, of a public helper or of a permission.
