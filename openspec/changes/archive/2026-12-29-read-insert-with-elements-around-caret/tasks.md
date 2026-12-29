# Tasks

## 1. An insert at a caret in an element of svg or MathML

- [x] 1.1 Add examples to `spec/features/admin/text_editor_script_end_spec.rb` for the scenarios of the
  delta spec. Use an insert, a paste and a set at the selection. Put the caret in a `g`, a `text` and an
  `mi` element. Verify: the examples with a comment fail with a `TypeError` before the fix
- [x] 1.2 Give the search the elements around the caret, and keep them open (`design.md` D1, D2). Set
  them in the `BeforeSetContent` listener and in the parse of a trusted role (D4). Verify: the new
  examples of the listener pass
- [x] 1.3 Parse an insert of the browser reading in a copy of the elements around the caret (D3).
  Verify: the example with the whole form `<style>x<!--y</style>z--></style>` passes
- [x] 1.4 Add an example for a caret in a `p` element and one for a role that is not trusted. Verify:
  both give the result of today, and the spec files of the text editor pass (`docs/ai/testing.md`,
  "Which specs to run")
- [x] 1.5 Fuzz 320 inserts at a caret in eight elements, and compare the new code with the code before
  it. Verify: no insert stops with an error, no insert adds a marker, and no result at a caret in a
  `p` element changes
- [x] 1.6 Describe the change in the 2.9.5 upgrade guide and in `CHANGELOG.md`. Verify: the guide names
  the limits of `design.md`, Non-Goals

## 2. Archive

- [x] 2.1 Archive the change on the branch, with the sync of the delta spec. Verify:
  `openspec validate --all --strict` and `openspec validate --archived` pass
