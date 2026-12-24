# Tasks

## 1. The browser reading of the text editor of a trusted role

- [x] 1.1 Read content, an insert and a paste in an inert document. Give TinyMCE that reading when
  its elements differ (`design.md` D1, D2, D6, D8). Verify:
  `spec/features/admin/text_editor_browser_reading_spec.rb` passes
- [x] 1.2 Keep the reading of TinyMCE above 10,000 open elements, and for many tags after thousands of
  them (`design.md` D7). Keep it also for many formatting elements that a browser opens again.
  Verify: the limit examples of `spec/features/admin/text_editor_browser_reading_spec.rb` pass
- [x] 1.3 Read the content of a `noscript` element as a page reads it. Read a `video` or `audio`
  element with a block in its content as a block (`design.md` D5). Verify: the `noscript` example
  and `spec/features/admin/post_editor_empty_paragraph_spec.rb` pass
- [x] 1.4 Change the examples that the decisions D3 to D6 change, in
  `spec/features/admin/text_editor_trusted_markup_spec.rb`,
  `spec/features/admin/text_editor_paste_handlers_spec.rb`,
  `spec/features/admin/text_editor_character_reference_spec.rb`,
  `spec/features/admin/post_editor_empty_paragraph_spec.rb` and
  `spec/features/admin/post_editor_media_content_spec.rb`. Verify: each editor spec file passes
- [x] 1.5 Change the `text-editor-trusted-markup`, `text-editor-paste-filter` and
  `text-editor-empty-paragraphs` specs. Verify: `openspec validate --all --strict` passes
- [x] 1.6 Describe the change in the 2.9.5 upgrade guide and in `docs/ai/ecosystem.md`. Verify: the
  guide names each change that an author sees

## 2. Archive

- [x] 2.1 Archive the change on the branch, with the sync of the delta specs. Verify:
  `openspec validate --archived` passes
