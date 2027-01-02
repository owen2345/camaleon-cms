# A trusted text editor keeps an element that goes in at a caret in an svg element

## Why

A script, a paste and a plugin put markup into a text editor at the caret. The caret can be in an element
of `svg` or MathML, such as a `g` element. An element that goes in there broke the `svg` element:

- For `<circle r="1"/>` at a caret in `<svg><g>ab</g></svg>`, the editor stored the `g` element in two
  parts, and the `svg` tags were lost.
- For `<b>bold</b>` at such a caret, the editor stored the `b` element in the `g` element. A page moves
  that element out of an `svg` element, with all the content after it. So the second save stored other
  content than the first one.

The format buttons had the same defect on a selection in a `text` element of `svg`. So did a script that
changed the document of the editor, and the line break of the Shift and Enter keys.

Only the editor of a trusted role keeps an `svg` or `math` element, so only that role has such a caret.
The defect is older than the 2.9.5 work on the text editors.

## What Changes

- An element that goes in at a caret in an element of `svg` or MathML stays in that element, at the place
  of the caret. The `svg` or `math` element keeps its tags.
- A `/` at the end of a start tag ends an element of `svg` or MathML in that markup, as in content.
- A page moves some elements of HTML out of an `svg` or `math` element, such as `p`, `div`, `b`, `span`,
  `img` and `br`. No markup keeps such an element in a `g` element on a page. When such an element goes in
  at a caret in an element that holds no HTML, it goes after the outer `svg` or `math` element. The `svg`
  or `math` element keeps all its content, and the caret stands after the new element. A second save
  stores the same content. An svg text element has the exceptions below.
- The markup can hold both kinds of element. An element of `svg` or MathML then stays at the caret. Each
  later element of HTML and each later text go with the first element of HTML that leaves the `svg`
  element.
- The same applies to markup that a script sets at the selection.
- In a `text`, `tspan` or `textPath` element of `svg`, a formatting element of HTML becomes a `tspan`
  element with the attribute of its format. An example is `font-weight="bold"`. This applies to `b`,
  `strong`, `i`, `em`, `u`, `s`, `strike` and `span`, with the formatting elements in them. A page then
  draws the text with that format.
- The Bold, Italic, Underline and Strikethrough buttons give such a `tspan` element in an svg text
  element. A second press takes the format away, also for a `tspan` element of stored content.
- On a selection in an svg text element, the Text color button stores its colour in the `fill` property
  of a `tspan` element. A second use of that colour takes it away.
- A `br` element in an svg text element starts a new line. The content after it goes into a `tspan`
  element with `x` and `dy` attributes, which a page draws on a new line.
- The content of a `p` or `div` element in an svg text element goes on a new line of that kind. The
  content after that element starts on a new line too.
- Some elements of HTML get no `tspan` element, such as `img`. From an svg text element, such an element
  with no text goes after the `svg` element. The content around it stays, also a `b` element that held
  it.
- A save gives the same forms to an element that a script, a plugin or a key put into an svg text
  element.
- At a caret in an element that holds HTML, such as `foreignObject` or `mi`, an element of HTML stays at
  the caret, as today. A caret in an element of HTML gets no new result, and neither does the editor of a
  role that is not trusted.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `text-editor-trusted-markup`: six new requirements. One gives the place of an element that goes in
  at a caret in an element of `svg` or MathML. Three give the stored form of a format, of a line break
  and of a `p` or `div` element in an svg text element. One gives the stored form of a text colour
  there. One gives the place of an element with no form.

## Impact

- `app/assets/javascripts/camaleon_cms/admin/_data.js`.
- Specs: `spec/features/admin/text_editor_trusted_markup_spec.rb`.
- Docs: the 2.9.5 upgrade guide and `CHANGELOG.md`.
- No change of a hook, of a public helper or of a permission.
