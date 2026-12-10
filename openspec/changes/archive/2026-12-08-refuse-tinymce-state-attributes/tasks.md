# Tasks

## 1. Refuse TinyMCE state attributes

- [x] 1.1 Add `spec/requests/security/tinymce_internal_attributes_spec.rb`. Verify: it fails
  before the fix
- [x] 1.2 Refuse each `data-mce-` attribute in `UnsafeMarkup`, and the markup that TinyMCE reads in
  another way, as `design.md` D1 to D7 say.
  Verify: the request spec and `spec/lib/camaleon_cms/unsafe_markup_spec.rb` pass
- [x] 1.3 Change the `post-content-sanitization` spec. Verify: `openspec validate --all --strict`
  passes
- [x] 1.4 Describe the change in the 2.9.5 upgrade guide and in `docs/security/permissions.md`.
  Verify: the guide names the action for stored values
- [x] 1.5 Keep the first of two attributes with one name in the text editors, as `design.md` D8
  says. Verify: `spec/features/admin/text_editor_repeated_attribute_spec.rb` passes
- [x] 1.6 Keep each URL value in the text editors, as `design.md` D10 says. Verify: the new
  examples of `spec/features/admin/text_editor_repeated_attribute_spec.rb` pass
- [x] 1.7 Refuse a numeric character reference that TinyMCE reads in another way, as `design.md`
  D11 says. Verify: the new examples of `spec/lib/camaleon_cms/unsafe_markup_spec.rb` pass
- [x] 1.8 Refuse U+FEFF in an attribute value, as `design.md` D12 says. Verify: the new examples
  of `spec/lib/camaleon_cms/unsafe_markup_spec.rb` pass
- [x] 1.9 Refuse a named character reference that TinyMCE reads in another way, as `design.md`
  D13 says. Verify: the new examples of `spec/lib/camaleon_cms/unsafe_markup_spec.rb` pass
- [x] 1.10 Read each character reference in the text editors as a browser reads it, as
  `design.md` D14 says. Verify: `spec/features/admin/text_editor_character_reference_spec.rb` passes

## 2. Archive

- [x] 2.1 Archive the change on the branch, with the sync of the delta spec. Verify:
  `openspec validate --archived` passes
