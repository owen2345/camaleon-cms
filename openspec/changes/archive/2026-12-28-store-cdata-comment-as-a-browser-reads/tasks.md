# Tasks

## 1. Stored form of a comment that starts with [CDATA[

- [x] 1.1 Write `spec/features/admin/text_editor_cdata_comment_spec.rb` with the three scenarios of the
  delta spec, for content, an insert and a paste. Add the examples of the limits. They are a comment that an
  author moves into an `svg` element, a section of HTML as written, and the editor of another role. Verify: the
  examples of the first two scenarios fail before the fix
- [x] 1.2 Give the mark to each comment that a browser reads as a comment (`design.md` D2, D3). Make
  the serializer choose the stored form (`design.md` D1). Verify: the new spec file passes, and so do the
  other spec files of the text editor (`docs/ai/testing.md`, "Which specs to run")
- [x] 1.3 List such a comment in the paste dialog box in its stored form (`design.md` D4). Verify: an
  example of the new spec file reads the list of the dialog box
- [x] 1.4 Describe the change in the 2.9.5 upgrade guide, with the limits of `proposal.md`, and in
  `CHANGELOG.md`. Verify: the guide tells an author what a save changes

## 2. Archive

- [x] 2.1 Archive the change on the branch, with the sync of the delta spec. Verify:
  `openspec validate --all --strict` and `openspec validate --archived` pass
