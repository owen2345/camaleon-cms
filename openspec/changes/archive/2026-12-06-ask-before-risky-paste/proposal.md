# Ask the author before a paste with markup that can run

## Why

The TinyMCE text editors of Camaleon remove from a paste what can run a script, and they tell the
author nothing (`text-editor-paste-filter`, PR #1381). An administrator who moves a `div` with an
`onclick` attribute thus loses the attribute and does not know it. The role is permitted to store
that attribute, so the silent removal is too strict for that role.

So the editor now asks the author before such a paste (`design.md` holds the decision). PR #1381
ships the silent removal as the safe default. This change must land before the 2.9.5 release.

## What Changes

- An item is a part of a paste that the filter removes and that can run code or hide markup.
  Examples are an `on*` attribute, a `script` element, a script URL and a comment. Before the
  filter removes an item, the editor inserts nothing and opens a dialog box.
- The dialog box shows each item as plain text, for example `<div onmouseover="track()">`. It does
  not show the other pasted markup.
- The dialog box has three choices: paste without the items (the default button), keep them, or
  cancel.
- The keep button pastes the markup of the paste event, and no later paste filter changes it. The
  code does not judge what that markup holds: the choice is of the author. A trusted role thus
  keeps each item that the dialog box shows.
- The editor of a trusted role keeps each element, each attribute and each script URL of its
  content. Before, TinyMCE removed such markup at the paste and at each save. Examples are the
  `onerror` attribute of an `img` element, a `script` element and a `javascript:` URL. This also
  applies to content that the role writes in the source view.
- The editor of a trusted role also keeps a `base` element and a `meta` refresh. They act in the
  document of the editor: a refresh loads another page into the frame of the editor.
- A kept handler can run in the editor, with the session of the author, before any save scan. So
  only a role that the save scan lets store such markup in that field gets the keep button.
- A paste with no item opens no dialog box. For a role with no keep button, the same applies when
  the filter changes nothing that the editor inserts. For example, the editor removes the `onerror`
  attribute of an `img` element itself.
- A drop of dragged markup and the `mceInsertClipboardContent` command open the same dialog box. The
  command returns before the insert when the dialog box opens.

Non-goals:

- No change of the save scan or of a permission.
- No new permission. The dialog box reads the permissions that the save scan reads.
- No dialog box and no filter for an editor that gives its own `setup`, as before.
- No promise that the list of the dialog box holds each thing that can run after the keep choice
  (`design.md` D2).

## Capabilities

### New Capabilities

- `text-editor-trusted-markup`: the text editor of a trusted role keeps each element, each
  attribute and each script URL of its content. Some of its requirements apply to each role, such as
  the one on a change of a list.
- `text-editor-pre-line-feed`: a text editor keeps a line feed at the start of a `pre` element at
  a save.
- `text-editor-pre-text-paste`: a text editor pastes plain text into a `pre` element as text, and
  markup with a block element as lines.

### Modified Capabilities

- `text-editor-paste-filter`: new requirements for the dialog box and its three choices. They also
  say which role gets the keep button, and what the keep button pastes.
- `text-editor-character-references`: a paste now reads a character reference as a browser reads
  it.
- `text-editor-empty-paragraphs`: a text editor stores no empty paragraph that an insert leaves
  after the inserted block. After an insert at the end of the text of a block, that block keeps its
  `id` attribute.

## Impact

- `cama_get_tinymce_settings` in `app/assets/javascripts/camaleon_cms/admin/_data.js` holds the
  dialog box, in the paste listener of its `setup`.
- The post form, the custom field groups and the admin layout tell the editor if the role gets the
  keep button. A new view helper reads the trust rules of `CamaleonCms::CustomFieldsRelationship`.
- The JavaScript locale files under `config/locales/camaleon_cms/admin/js` get the strings of the
  dialog box.
- An editor of a plugin or a theme with the settings of Camaleon gets the dialog box. There, only an
  administrator gets the keep button and the wider rules, unless the page marks the field
  (`design.md` D6).
- Eight examples of `camaleon_editor` fail against this change. Four are on its `master` branch, and
  four are only on the branch of its open PR #32. Three paste examples now meet the dialog box, and
  five rely on a removal by the editor of an administrator (`docs/ai/ecosystem.md`). That PR takes the
  change of the specs of the plugin, after this change is on `master`.
- The specs are five `text_editor_*_spec.rb` files under `spec/features/admin`, and
  `spec/requests/admin/paste_keep_mark_spec.rb`. The feature specs have these names:
  - `paste_handlers` and `trusted_markup`
  - `pre_line_feed` and `pre_text_paste`
  - `character_reference`
- The 2.9.5 upgrade guide, `docs/security/permissions.md`, `docs/ai/ecosystem.md` and the changelog
  describe the change.
