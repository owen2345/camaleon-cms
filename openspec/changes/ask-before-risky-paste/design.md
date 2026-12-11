# Design

## Context

See `proposal.md`, "Why". The design of the paste filter is
`openspec/changes/archive/2026-12-06-strip-pasted-event-handlers/design.md`. This document calls it
"the filter design", and names its decisions F-D1 to F-D7.

The paste plugin of TinyMCE 4.9.11 fires `PastePreProcess` and reads the result in the same call.
A listener cannot wait for an answer there. When a listener calls `preventDefault`, the plugin
inserts nothing and does not fire `PastePostProcess`. After the event, the plugin parses the markup
with the schema of the editor, removes each `meta` element, and calls `insertContent`.

The maintainer (texpert) made these decisions on 2026-12-05 and 2026-12-06. This design does not
open them again.

- The editor asks before a risky paste, in a dialog that shows what the paste holds.
- The choices are: paste without the items (the default), keep them, or cancel.
- Only a role that the save scan lets store such content gets the keep choice.
- The keep choice pastes the markup as it came. The code does not judge that markup (D2).

A probe in headless Chrome 158 gave the facts that D1, D3, D4 and D5 name.

## Goals / Non-Goals

**Goals:**

- A trusted role can keep a paste as it came, when that role chooses so.
- The default choice gives the paste that the filter of PR #1381 gives.
- A paste with nothing to ask about goes through the editor in the same call, as before.

**Non-Goals:**

- No promise that the list of the dialog holds each thing that can run after the keep choice (D2).
- No dialog for content that the author writes in the editor or in the source view.

## Decisions

### D1: Ask when the filter removes an item, and the choice changes the content

The filter is the filter of PR #1381, with no change of what it removes. It now also records each
item that it removes. An item is a removed part that can run code or hide markup:

- An `on*` attribute, a `srcdoc` attribute, and an attribute with a script URL (the attributes of
  F-D3). An attribute with a `data-mce-` name is an item only with a script URL.
- A `data:` URL of a `use` element or an SVG animation.
- A `script` element, a `base` element and a `meta` element with a refresh.
- A comment, a CDATA section and a processing instruction.
- A raw text element whose text holds `<`.
- A helper element of an editor that the filter removes with its content, when it holds an item.

The other removed parts are no items: an attribute with a `data-mce-` name and no script URL, and a
helper element with no item. A paste from another text editor holds many of them, and a question
about them tells the author nothing.

For a trusted role, the listener opens the dialog when the filter removed an item.

For a role with no keep button, a second condition applies: the default choice must change the
content. The listener parses the paste as it came, and the filtered paste. It parses them as the
paste plugin does after the event: with the schema of the editor and without `meta` elements. When
the two results are the same, the editor removes each item itself, and no dialog opens. The editor
of such a role removes the `onerror` attribute of an `img` element and a `script` element outside
media content (probe).

A part that the filter removes and the editor keeps makes the two results differ, so the dialog
opens. An example is the `data-mce-selected` attribute beside an item that the editor removes
itself (probe).

Else the listener gives the filtered markup to the event, as before this change.

Alternative: a mark in each item, to find the items that the editor keeps (the first version of
this change). The list then showed only those items. With the keep choice of D2, the list must show
what the default button removes, so the marks have no use.

### D2: The keep choice pastes the markup as it came

After the keep choice, the listener inserts the markup as the paste event gave it, with
`insertContent`. A first listener of Camaleon records that markup, before the paste filters of
TinyMCE, of the page and of a plugin. No rule of the filter applies. The paste plugin removes each
script URL and each `meta` element from a paste, and in Chrome each `style` attribute (probe). At
the insert, TinyMCE still removes from the markup what its rules do not permit.

The first version of this decision inserted the markup as it came to the main listener of
Camaleon, after the earlier paste filters. A kept paste then lost its `style` attributes in
Chrome. The maintainer decided on 2026-12-06 that the keep choice inserts the markup of the paste
event. The list of the dialog still comes from the markup after the earlier paste filters. A part
that an earlier filter removed comes back with the keep choice, and the list does not show it.

The insert does not have the `paste` flag of TinyMCE. With that flag, the paste plugin removes an
image with a `data:` URL.

The code does not judge what the kept markup holds (intended). The reasons of the maintainer:

- A role with the keep button is permitted to store such markup. It can write the same markup in
  the source view, which is no paste and has no filter.
- A rule that removes markup from a trusted role also removes markup that the role needs.

The first version of this change kept only the items that the dialog showed, and applied each
other rule of the filter with each choice. It always removed a `script` element whose text holds
`<`, and a `data:` URL of a `use` element. The maintainer refused those removals on 2026-12-06.

So the list of the dialog informs the author, and it is no guarantee. The list shows what the
filter found. The editor and a browser can read the kept markup in another way than the filter:

- The editor reads the markup after `<!--->` as the text of a comment, and a browser reads it as
  markup. The dialog shows that markup as the text of the comment. After the keep choice, it is
  markup in the document of the editor, and its handlers can run.
- In the content of a `video` element, the editor ends that content at the first `</video` of the
  text of a `script` element. It reads the text after that as markup.
- The document of a `data:` URL holds handlers, and the dialog shows only the URL.
- The parser of the filter can skip an element whose first attribute is `data-mce-bogus="all"`
  (F-D7). The list does not show an item inside such an element.

For this reason, the list shows each comment and each raw text element with its whole text. An
author who reads the list sees the markup that such a node hides.

Alternative: keep only the items that the filter can show as they run (the first version).
Alternative: read the kept markup with `DOMParser` as a browser reads it, and refuse the keep
choice when the two readings differ. Both alternatives still remove markup from a trusted role.

### D3: Cancel the paste, ask, then paste the filtered markup with the paste command

When it must ask (D1), the listener calls `preventDefault`. It keeps the selection, the `internal`
flag and the two markups: the paste as the paste event gave it, and the filtered paste. It opens the dialog. The
probe confirmed that the content and the undo levels do not change then.

After each choice, the listener puts the selection back. After the keep choice, it inserts the
paste as D2 says. After the default choice, it runs `mceInsertClipboardContent` with the filtered
markup.

When the filtered paste holds nothing that the editor inserts, the listener runs no command after
the default choice. A selected text thus stays. The author chose a paste without the items, and a
delete of the selected text is no paste. A paste that opens no dialog still replaces the selected
text with nothing, as before this change (intended).

For that test, the listener reads the filtered paste as the paste plugin reads it (D1). That
plugin removes each `meta` element, and Chrome puts such an element before copied markup (D2). A
paste with only that element and an item thus deleted the selected text before this test (probe).
White space alone counts as nothing.

The command fires `PastePreProcess` again. In that second event, the listener of Camaleon sets
`e.content` to the filtered markup. It does nothing else. It knows the second event from a variable that
it sets only for the time of its own call of the command.

The paste plugin then does its own steps with the filtered markup: the parse with the schema of
the editor, `PastePostProcess` and the insert. A paste listener that a plugin adds after the
listener of Camaleon reads the filtered markup too, as before this change.

The filters before the listener of Camaleon run two times. The listener does not use their second
result, so they cannot add markup to the filtered markup.

Alternative: `insertContent` for the default choice too. It skips the later paste listeners and
the `paste_postprocess` filter of the page. A filter that a plugin relies on thus does not run.

Alternative: no replacement in the second event. The first filters then change the chosen markup a
second time, and a filter that is not made for its own output can damage it.

### D4: The selection, the undo levels, a drop and a second paste

- The listener keeps a copy of the selection range at the first event. Before the insert, it gives
  the focus to the editor and sets that range. The probe confirmed that the range is the same after
  the dialog closes.
- The insert of the chosen markup makes one undo level, as a paste without a dialog does.
- For a drop, the paste plugin sets the selection to the drop point before the event. The range
  that the listener keeps is thus the drop point. After the cancel choice, the content is as before
  the drop.
- While the dialog of an editor is open, that editor inserts no other paste. The listener cancels
  a second paste, with or without items. A second insert moves the content under the range
  that the listener keeps.
- TinyMCE still calls each later paste listener for that second paste. So the listener of Camaleon
  filters each paste before it cancels one.
- An earlier listener, such as the `paste_preprocess` filter of a page, can cancel a paste.
  TinyMCE still calls the listener of Camaleon, which then opens no dialog. The editor inserts
  nothing of that paste.
- When the editor is removed while the dialog is open, the listener inserts nothing.
- `mceInsertClipboardContent` returns before the insert when the dialog opens. A script that reads
  the content directly after the command reads the content before the paste.

### D5: A dialog of the TinyMCE window manager

The dialog is a window of `editor.windowManager`. It shows a short text, the list of the items and
the buttons.

- An attribute item shows the start tag of its element with only that attribute and its value. A
  `script`, a `base` and a `meta` element show the whole start tag. A `script` element and a raw
  text element also show their text and end tag.
- A comment, a CDATA section and a processing instruction show their whole text. A helper element
  shows its markup, as the serializer writes it.
- The text shows a value as the browser reads it, with its character references decoded. The
  text is thus the code that runs.
- The listener writes each item with `editor.dom.encode`, in a `pre` element. The probe confirmed
  that an item with the text `<img src=x onerror=…>` makes no element in the admin page.
- The list shows each value in full, in a box of a fixed size that scrolls. A cut value hides code
  from the author. Without a fixed size, the window takes the width of the longest item.
- The dialog also works for an editor inside a Bootstrap modal, such as the settings of a menu
  item. A probe with an editor in such a modal confirmed the three buttons and the Enter and
  Escape keys. The modal stayed open.
- The first button is "Paste without them". It is the primary button and has the focus, so the
  Enter key chooses it (probe). The second button is "Keep them", only for a trusted role (D6).
  The third button is "Cancel". The Escape key and the close button cancel too (probe).
- For a trusted role, the text says that the keep button pastes all the markup as it is.

Alternative: `open_modal`, the Bootstrap modal of the admin panel. A text editor in full screen
covers it. An editor on a page without the admin scripts has no `open_modal`.

Alternative: `window.confirm`. It has two choices and cannot show a list.

### D6: The keep button follows the trust of the save scan

The page tells the editor if the role gets the keep button. The answer comes from the rules that
the save scan uses, so the two cannot disagree:

| Editor | The role gets the keep button when |
|---|---|
| Content of a post | it has `post_content_unfiltered_html` for the post type |
| `editor` custom field of a post | the same |
| `editor` custom field of another record | `trust_abilities_for` trusts it for the record of the value |
| Each editor | the user is an administrator |

- A new view helper gives the answer for a record. It reads the trust rules through one class
  method of `CamaleonCms::CustomFieldsRelationship`, which the save scan calls too. It returns
  false when it cannot read the user or the site.
- The post form puts the attribute `data-cama-paste-keep` on the element around the content
  field. The partial of the custom field groups puts it on the panel of each group. The listener
  looks for the attribute on the field of the editor and on the elements around it.
- For an administrator, the admin layout sets `tinymce_global_settings.paste_keep` to `true`. An
  administrator thus gets the keep button in each editor, also in an editor of a plugin.
- Without the attribute and without the layout value, the dialog has no keep button.
- The setup of the editor reads the answer one time, for the keep button.
  The field of the editor is in the page at that time (probe).

A role without the keep button gets the same dialog with two buttons. The dialog tells that role
what the paste loses. The save scan refuses the same items from that role, so the keep choice has
no use there.

The attribute is no security control of its own. The save scan still decides what a role stores.
The attribute decides only if a handler can run in the editor of that role before a save.

Alternative: one value in the admin layout for all editors of the page. The layout does not know
the post type or the record of each field.

Alternative: an Ajax request that asks the server at each paste. It adds an endpoint and a delay
for an answer that the page already has.

### D7: The strings come from the JavaScript locale files

The listener reads each string with `I18n()`, with the English text as the default. The nine files
under `config/locales/camaleon_cms/admin/js` get the strings: de, en, es, it, nl, pt-BR, ru, uk and
zh-CN. Another admin locale has no JavaScript locale file and shows the English text, as for each
other JavaScript string.

| Key | English text |
|---|---|
| `paste.title` | Paste with code |
| `paste.intro` | The paste holds these items. They can run code or hide other markup. |
| `paste.keep_hint` | The keep button pastes all the markup as it is. Use it only if you know what each item does. |
| `paste.no_keep_hint` | Your role cannot keep them. |
| `paste.remove` | Paste without them |
| `paste.keep` | Keep them |
| `paste.cancel` | Cancel |

### D8: An editor with its own setup, and the editors of plugins and themes

- A page that gives its own `setup` replaces the setup of Camaleon. It gets no filter and no
  dialog, as before. No surveyed caller does this (`docs/ai/ecosystem.md`).
- An editor of a plugin or a theme with the settings of Camaleon gets the dialog. Its page has no
  `data-cama-paste-keep` attribute, so only an administrator gets the keep button there.
- A plugin whose save trusts a role for unfiltered markup can put the attribute on its field. An
  example is `cama_contact_form` with `contact_form_unfiltered_html`. `docs/ai/ecosystem.md`
  records the attribute as a contract.

## Risks / Trade-offs

- The list of the dialog is no guarantee (D2). After the keep choice, markup that the list shows
  as text, or does not show, can run in the editor and on the page. The design accepts this risk.
  The default button removes the items, and only a role that is permitted to store such markup
  gets the keep button.
- An author who cannot read the code can still click "Keep them". A hostile page can tell the
  author to do so.
- A hostile page can put many items in a paste, to hide one item in a long list. The list shows
  each item in full and has no limit.
- After the keep choice, a kept handler can run in the editor of the trusted role. That role is
  permitted to store the handler, and it then runs on each page that shows the content.
- A paste with a comment now opens the dialog, also for a role without the keep button. The paste
  before this change gave no sign.
- TinyMCE pastes markup with only `p`, `div`, `br` and `span` elements as plain text. Such a paste
  loses its comments before the filter, and opens no dialog.
- The paste filters before the listener of Camaleon run two times for a paste with a dialog (D3).
  A `paste_preprocess` filter of a page with an effect outside the markup has that effect two
  times.
- A script that calls `mceInsertClipboardContent` and reads the content in the same call reads the
  old content when the dialog opens (D4).
