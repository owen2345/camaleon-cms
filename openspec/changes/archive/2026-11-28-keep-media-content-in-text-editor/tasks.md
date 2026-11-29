# Tasks

## 1. Turn the filter off

- [x] 1.1 Add `spec/features/admin/post_editor_media_content_spec.rb`. Verify: the `video` and
  `audio` examples fail with the filter on
- [x] 1.2 Set `media_filter_html: false` in `cama_get_tinymce_settings`, as `design.md` D1 says.
  Verify: the spec passes
- [x] 1.3 Read the media plugin of tinymce-rails 4.9.11 for `design.md` D2. Verify: the spec
  example of the editor document passes
- [x] 1.4 Change the media example of `spec/features/admin/post_editor_empty_paragraph_spec.rb` to
  `<P></P>`. Verify: the example passes
- [x] 1.5 Add the `text-editor-media-content` spec and the change of `text-editor-empty-paragraphs`.
  Verify: `openspec validate --all --strict` passes
- [x] 1.6 Add spec examples for the Preview, a resize and an OK in the media dialog. Verify: the
  examples pass
- [x] 1.7 Add spec examples for a page value and a settings handler that turn the filter on.
  Verify: the examples pass
- [x] 1.8 Add the `text-editor-empty-paragraphs` requirement for the filter on, and its spec
  example. Verify: the example passes, and `openspec validate --all --strict` passes
- [x] 1.9 Describe the change in the 2.9.5 upgrade guide. Verify: the guide names the page value
  and the handler

## 2. Archive

- [x] 2.1 Archive the change on the branch, with the sync of the delta spec. Verify:
  `openspec validate --archived` passes
