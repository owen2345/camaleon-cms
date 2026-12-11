# Tasks

## 1. Refuse unsafe content in the draft save

This group is one fix. It goes in a commit of its own, before the other groups
(`docs/ai/workflows.md` Phase 3).

- [x] 1.1 Add `spec/requests/security/draft_content_scan_spec.rb`. It reproduces the finding. An
  editor with neither `post_content_unfiltered_html` nor `content_shortcodes` stores a script and a
  shortcode in a draft buffer. The preview then shows the script to an administrator. Verify: the
  spec fails before the fix
- [x] 1.2 Run the two content checks of `Post` in each draft save, create and update, as
  `design.md` D12 says. The checks run before the request writes to the database. Verify: the new
  spec passes. The two draft specs pass too: `spec/requests/admin/refused_draft_save_spec.rb` and
  `spec/features/admin/post_draft_autosave_spec.rb`
- [x] 1.3 Add examples for a draft buffer that an earlier release stored with a `script` element
  (`design.md` D13). Its draft save succeeds when the content does not change, and `scan_content`
  lists it. Add an example for a draft buffer that holds the stored content of its post. Such a
  buffer gets no check. Verify: the examples pass
- [x] 1.4 Correct the entry "Gates sit on models" of `docs/security/permissions.md`, which says
  that no controller path can skip a gate. Add an upgrade note to `docs/upgrading-to-2.9.5.md`.
  Verify: the note names the scan task that an operator must run

## 2. Name the refused parts in the save scan

- [x] 2.1 Add examples for `UnsafeMarkup.refused_parts` to
  `spec/lib/camaleon_cms/unsafe_markup_spec.rb`, one for each scenario of the
  `post-content-sanitization` delta. Verify: the examples fail before the method exists
- [x] 2.2 Add `UnsafeMarkup.refused_parts`, which uses the same checks as `unsafe_html?`, as
  `design.md` D6 and D7 say. Verify: the new examples pass, and each earlier example of the spec
  file passes
- [x] 2.3 Add an example that compares the result of `unsafe_html?` with the list that
  `refused_parts` gives, for each value of the spec file. Add an example that counts the parses of a
  value that passes. Verify: both examples pass
- [x] 2.4 Describe `refused_parts` in the `UnsafeMarkup` entry of `docs/security/permissions.md`.
  Verify: the entry says that `unsafe_html?` is true exactly when the list of `refused_parts` is not
  empty

## 3. One trust test for a record

- [x] 3.1 Move the trust test of a custom field value to a class method of
  `CustomFieldsRelationship`, as `design.md` D9 says. The method takes the record. Verify: the
  adjacent specs of `CustomFieldsRelationship` pass with no change
- [x] 3.2 Add `spec/models/custom_field_value_author_trust_spec.rb`. Its examples call the class
  method with no request context, and as an administrator. They call it for a post, a site, a
  theme, a record of another site, and another record, such as a category. Verify: the examples
  fail before the method exists

## 4. The check action

- [x] 4.1 Add `spec/requests/admin/markup_check_spec.rb`. It covers three requirements of the
  `refused-markup-confirmation` delta: the comparison with the stored value, the signed reference,
  and the draft buffer. Verify: the spec fails before the action exists
- [x] 4.2 Add the helper `cama_markup_check_reference`, the route and the `markup_check` action, as
  `design.md` D3 to D6 and D10 say. Verify: the request spec passes
- [x] 4.3 Add the keys under `camaleon_cms.admin.markup_check` to
  `config/locales/camaleon_cms/admin/en.yml`. Verify: the request spec finds each text of the
  answer in the locale file
- [x] 4.4 Add the translated keys to the other 11 admin locale files. Add a spec that compares the
  keys of each file with `en.yml`. Verify: the spec passes
- [x] 4.5 Add `CamaleonCms::MarkupCheck`, the class that the helper and the action call, and
  `CustomFieldsRelationship.markup_refused_parts`. Add
  `spec/helpers/camaleon_cms/admin/markup_check_reference_helper_spec.rb`. Verify: the helper spec
  passes

## 5. The data attributes, the script and the documents

- [x] 5.1 Put the data attributes of `design.md` D4 and D10 on the content textarea of the post
  form. Put them also on the textarea of the `editor` field partial. Verify: a request spec finds
  the attributes in the form of an administrator, and finds none in the form of a contributor
- [x] 5.2 Add `spec/features/admin/markup_confirmation_spec.rb` with the dialog box scenarios of the
  `refused-markup-confirmation` delta. They cover the post content, an `editor` field of a category
  and the two buttons. They cover a confirm dialog box that the author does not answer, and the
  warning dialog box of a check with no answer. They also cover a name with a markup character, the
  summary and the Spanish admin language. Clear `spec/dummy/tmp/cache` and
  `spec/dummy/public/assets` first. Verify: the spec fails before the script exists
- [x] 5.3 Add `_markup_check.js` and load it in the admin manifest, as `design.md` D8 says. Verify:
  the feature spec passes
- [x] 5.4 Add feature examples for a submit that `_post.js` stops while a draft save runs. Add
  examples for a form that `camaleon_admin_ajax` loads, and for the draft autosave. Verify: the
  examples pass, and `spec/features/admin/post_draft_autosave_spec.rb` passes
- [x] 5.5 Describe the confirm step in `docs/security/permissions.md`, below the remedy rule.
  Verify: the text says when the confirm dialog box opens, and gives the limits of `design.md`,
  "Risks / Trade-offs"
- [x] 5.6 Add a note to `docs/upgrading-to-2.9.5.md`, with a row in "At a glance". Verify: the note
  says what an administrator sees, and what a plugin form gets

## 6. Checks and archive

- [x] 6.1 Run the checks of `AGENTS.md`, "Verify before pushing", and
  `openspec validate --all --strict`. Verify: each check passes
- [x] 6.2 After the PR exists, add two changelog entries, as `docs/ai/workflows.md` Phase 4 says.
  One is a **Security fix** entry for the draft save, and one is for the confirm step. Verify: each
  entry has a maximum of 500 characters, and it links the PR and its upgrade note
- [ ] 6.3 Archive the change on the branch, and let the archive skill sync the delta specs. Then
  name the main spec, `openspec/specs/refused-markup-confirmation/spec.md`, in the confirm step
  section of `docs/security/permissions.md`. The user chose to archive after the review rounds of
  the PR (2026-12-11). Verify: `openspec validate --archived` passes
