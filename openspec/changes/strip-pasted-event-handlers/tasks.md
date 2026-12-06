# Tasks

## 1. Filter pasted markup

- [x] 1.1 Add `spec/features/admin/text_editor_paste_handlers_spec.rb`. Verify: it fails before the
  filter
- [x] 1.2 Add the filter to the setup of `cama_get_tinymce_settings`, as `design.md` D1 to D5 say.
  Verify: the spec passes
- [x] 1.3 Add the `text-editor-paste-filter` spec. Verify: `openspec validate --all --strict` passes
- [x] 1.4 Describe the change in the 2.9.5 upgrade guide and in `docs/ai/ecosystem.md`. Verify: the
  guide names what a paste loses
- [x] 1.5 Make the media element from a pasted media placeholder again, as `design.md` D6 says.
  Verify: the spec passes
- [x] 1.6 Read a helper element in pasted markup as the editor reads it, as `design.md` D7 says.
  Verify: the spec passes
- [x] 1.7 Remove a `data:` URL from a pasted SVG `use` element and from an SVG animation, as
  `design.md` D3 says. Verify: the spec passes
- [x] 1.8 Write a paste that holds the text `data-mce-bogus` again, as `design.md` D7 says. Verify:
  the spec passes

## 2. Archive

- [ ] 2.1 Archive the change on the branch, with the sync of the delta spec. Verify:
  `openspec validate --archived` passes
