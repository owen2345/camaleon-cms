# Tasks

## 1. An element that goes in at a caret in an element of svg or MathML

- [x] 1.1 Add examples to `spec/features/admin/text_editor_trusted_markup_spec.rb` for the scenarios of
  the delta spec. Use an insert and a paste. Put the caret in a `g`, a `text` and an `mrow` element.
  Verify: the examples fail before the fix
- [x] 1.2 Leave each element of `svg` and MathML out of the names that keep the rules of TinyMCE
  (`design.md` D1). Verify: the examples with an element of `svg` pass
- [x] 1.3 Give the step that reads the tags the elements around the caret (D2). Give them to the reading
  of a paste too. Verify: the example with `<circle r="1"/><rect width="1"/>` passes for each way
- [x] 1.4 Put each element that a page moves out after the outer `svg` or `math` element (D3, D4). Do
  the same for a set at the selection (D5). Verify: the examples with `<b>bold</b>` pass. The `circle`
  element after the caret stays in the `g` element. A second save returns the same markup
- [x] 1.5 Store a formatting element of HTML as a `tspan` element at a caret in an svg text element
  (D6). Do so for an insert, a paste and a set at the selection. Verify: the examples with `<b>`, with a
  nested format and with a `sub` element in a `b` element pass
- [x] 1.6 Give the format commands the same result in the document of the editor (D8). Verify: examples
  for the four buttons pass. They cover a second press, a stored `tspan` element, the selection after
  the command and an undo
- [x] 1.7 Store a `br` element in an svg text element as a line (D7). Verify: the examples pass for one
  line and for two lines. They also pass for a `br` element in a `b` element and for one with no content
  after it. A last `br` element with text after the caret gives a line too
- [x] 1.8 Give an element in an svg text element its form at a save (D9). Take away the marks for a line
  feed (`indentMark`) beside an element that leaves its place. Verify: the examples pass for an element
  that a script appends. They also pass for the line break of the Shift and Enter keys
- [x] 1.9 Store a `p` or `div` element in an svg text element as a line (D10). Verify: the examples pass
  for one such element between text and for one before all the text. They also pass for two such
  elements and for a save
- [x] 1.10 Put an element with no form and no text after the outer `svg` element (D11). Keep the content
  around it. Verify: the examples pass for an `img` element in a `b` element, for an insert and for a
  save. They also pass for an `img` element with no formatting element around it
- [x] 1.11 Add an example for a caret in a `foreignObject` element and for a caret in a `p` element. Add
  one for a role that is not trusted. Verify: each gives the result of today. The spec files of the text
  editor pass (`docs/ai/testing.md`, "Which specs to run")
- [x] 1.12 Fuzz 280 inserts at seven carets with a second save, and 300 inserts at a caret in a `p`
  element. Compare the new code with the code before it. Verify: no insert is worse than before, and no
  second save stores other content. No result at a caret in a `p` element changes
- [x] 1.13 Describe the change in the 2.9.5 upgrade guide and in `CHANGELOG.md`. Remove the limit for an
  element that goes in at such a caret from the guide. Verify: the guide tells where an element of HTML
  goes. It lists the `tspan` forms of the formats, of a line break and of a `p` or `div` element
- [x] 1.14 Store the colour of the Text color command in the `fill` property of its `tspan` element
  (D6). Verify: the examples pass for the command and for a second use. They also pass for no colour, for
  a part of a stored `tspan` element and for a `span` element of a script

## 2. Archive

- [x] 2.1 Archive the change on the branch, with the sync of the delta spec. Verify:
  `openspec validate --all --strict` and `openspec validate --archived` pass
