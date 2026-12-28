# Tasks

## 1. End of an element with raw text in an svg or math element

- [x] 1.1 Add examples to `spec/features/admin/text_editor_script_end_spec.rb` for the scenarios of the
  delta spec: each raw text name with a comment that holds its end tag, a start tag that ends the
  element, an element of HTML with raw text, and a second save. Verify: the examples with a comment fail
  before the fix
- [x] 1.2 Record each such element in the search, and give the schema one object for each name
  (`design.md` D1, D2, D3). Verify: the new examples pass
- [x] 1.3 Correct the three cases that `design.md` names under "Risks / Trade-offs": the `noscript` element
  in a `title` element of svg, the `plaintext` element in a `noscript` element of svg, and the insert with
  a tag with no end. Verify: the examples of those cases pass. Two keep their expected value, and the
  example of the `noscript` element returns the markup as written
- [x] 1.4 Give the three examples with an old result their new expected value, and correct the comments of
  the code that state the old limit. Verify: the spec files of the text editor pass
  (`docs/ai/testing.md`, "Which specs to run")
- [x] 1.5 Add an example for a plugin that sets an object, and one for the `RegExp` of the media plugin.
  Verify: both pass
- [x] 1.6 Describe the change in the 2.9.5 upgrade guide, in `docs/ai/ecosystem.md` and in
  `CHANGELOG.md`. Remove the limit for a comment in a `style` element of svg from the guide. Verify: the
  guide tells a plugin developer what `getSpecialElements` gives

## 2. Archive

- [x] 2.1 Archive the change on the branch, with the sync of the delta spec. Verify:
  `openspec validate --all --strict` and `openspec validate --archived` pass
