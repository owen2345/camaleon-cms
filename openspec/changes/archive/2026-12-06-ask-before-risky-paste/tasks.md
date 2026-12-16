# Tasks

## 1. The page tells the editor if the role gets the keep button

- [x] 1.1 Add a request spec for the post form and for a custom field group of a post and of a
  category. Cases: an administrator, a role with the permission, a role without it. Verify: the
  spec fails, because the page has no `data-cama-paste-keep` attribute and no layout value
- [x] 1.2 Make the trust rules of `CamaleonCms::CustomFieldsRelationship` readable for a record
  through one class method, as `design.md` D6 says. The save scan calls the same method. Verify:
  the specs of the scan of a custom field value pass with no change
- [x] 1.3 Add the view helper and the value in the admin layout (D6). Add the attribute in the
  post form and in the partial of the custom field groups. Verify: the spec of 1.1 passes
- [x] 1.4 Describe the keep button and its roles in `docs/security/permissions.md`. Verify: the
  text names the attribute, the layout value and the permissions

## 2. The dialog box and the paste flow

- [x] 2.1 Change `spec/features/admin/text_editor_paste_handlers_spec.rb`. Its paste helper takes
  the default choice when the dialog box opens. Add examples for the three choices, for the role
  without the keep button and for the Enter and Escape keys. Add examples for a drop, the paste
  command and an item that holds markup. Add examples for the rules that the keep choice does not
  lift. Verify: the new examples fail
- [x] 2.2 Find the items for the list, and build the two markups (`design.md` D1, D2). Verify: the
  examples of the list of the dialog box pass
- [x] 2.3 Cancel the paste, open the dialog box and paste the chosen markup with the paste command
  (D3, D4, D5). Verify: the examples of the three choices, the drop and the undo step pass
- [x] 2.4 Read the attribute and the layout value for the keep button (D6). Verify: the examples
  of the roles pass
- [x] 2.5 Add the strings of D7 to the nine JavaScript locale files. Verify: the dialog box shows
  the German strings when the admin locale is `de`
- [x] 2.6 Open the dialog box for an editor inside a Bootstrap modal, as in the settings of a menu
  item. Verify: the three buttons and the Enter and Escape keys work, and `design.md` D5 records
  the result
- [x] 2.7 Change the Purpose of `openspec/specs/text-editor-paste-filter/spec.md` so that it names
  the dialog box. Verify: `openspec validate --all --strict` passes
- [x] 2.8 Describe the change in `docs/upgrading-to-2.9.5.md` and in `docs/ai/ecosystem.md`. The
  ecosystem note records the `data-cama-paste-keep` attribute and the surveyed editors. Verify:
  the guide tells a plugin author how to give the keep button to a field

## 3. The keep button pastes the markup as it came

- [x] 3.1 Change the keep examples of the spec. The keep choice keeps a comment, a `script`
  element whose text holds `<` and a `data:` URL. The list shows each removed item. Verify: the
  changed examples fail with the first version of the listener
- [x] 3.2 Make the keep choice paste the markup as it came, and record each removed item for the
  list (`design.md` D1 and D2). Verify: the spec passes
- [x] 3.3 Change the two strings of the dialog box in the nine locale files, and the documents of
  1.4 and 2.8. Verify: the upgrade guide says that the list is no guarantee

## 4. The editor of a trusted role keeps all markup

- [x] 4.1 Add `spec/features/admin/text_editor_trusted_markup_spec.rb`, and change the keep
  examples of the paste spec. Verify: the new examples fail before the change
- [x] 4.2 Give the editor of a trusted role the rules of `design.md` D9, and insert a kept paste
  with `insertContent` (D2, D3). Verify: both specs pass
- [x] 4.3 Add the `text-editor-trusted-markup` spec, and describe the change in the documents of
  1.4 and 2.8. Verify: `openspec validate --all --strict` passes
- [x] 4.4 Run the suite of `camaleon_editor` against the branch, and record the result in
  `docs/ai/ecosystem.md`. Verify: the note names each example that fails

## 5. The editor of a trusted role keeps an element that holds a block

- [x] 5.1 Add the examples of `design.md` D10 to
  `spec/features/admin/text_editor_trusted_markup_spec.rb`. Verify: the new examples fail before
  the change
- [x] 5.2 Give the editor of a trusted role the rules of D10. Verify: the spec passes
- [x] 5.3 Add the requirement to the `text-editor-trusted-markup` spec, and describe the change
  in the upgrade guide. Verify: `openspec validate --all --strict` passes

## 6. The rules of D11 to D19

- [x] 6.1 Keep the line feeds at the start of a `pre` element, for each role (D11). Verify:
  `spec/features/admin/text_editor_pre_line_feed_spec.rb` passes
- [x] 6.2 Paste plain text and blocks into a `pre` element as text and as lines (D12). Verify:
  `spec/features/admin/text_editor_pre_text_paste_spec.rb` passes
- [x] 6.3 Put each child of a list into a list item before a change of the list (D13). Verify: the
  examples of "a change of a list with a child that is no li element" pass
- [x] 6.4 Keep the white space beside an element that shows nothing (D14). Keep the white space
  after a `code` element in a `pre` element too (D15). Verify: the examples of both roles pass
- [x] 6.5 Store no `p` element around a top-level `script` element (D16). Verify: the example of
  a top-level `script`, `style` and `meta` element passes
- [x] 6.6 Store no empty paragraph that an insert leaves at the end (D17). Verify: its examples pass
  for both roles
- [x] 6.7 Keep the space beside a `script` or `style` element for a role that is not trusted (D18).
  Verify: its examples for content and for a paste pass
- [x] 6.8 Keep the value of the author in an attribute with the name of an editor mark (D19). Verify:
  its examples pass for both roles
- [x] 6.9 Keep a `template` element of a list at the Enter, Backspace and Delete keys (D13). Verify: the
  examples of a `template` element in a list pass
- [x] 6.10 Leave the `id` attribute of a split block on the part with its text (D17). Verify: the
  examples of the `id` attribute pass

## 7. Checks

- [x] 7.1 Run the checks of `AGENTS.md` "Verify before pushing" for each commit. Verify: the lint,
  the specs of the branch and the adjacent specs, Brakeman and `zeitwerk:check` pass

## 8. Workflow follow-up

- [x] 8.1 Open the PR after the go-ahead of the maintainer. Verify: PR #1384 is open
- [x] 8.2 Commit the changelog entries with the link of the PR. Verify: `CHANGELOG.md` names it
- [x] 8.3 Archive the change on the branch, with the sync of the delta spec, before the merge.
  Verify: `openspec validate --archived` passes
