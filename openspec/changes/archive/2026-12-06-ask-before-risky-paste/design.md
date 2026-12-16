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

- The editor asks before a risky paste, in a dialog box that shows what the paste holds.
- The choices are: paste without the items (the default), keep them, or cancel.
- Only a role that the save scan lets store such content gets the keep choice.
- The keep choice pastes the markup as it came. The code does not judge that markup (D2).
- TinyMCE also removes nothing that a trusted role wrote or chose to keep (D9).

The mark "(probe)" stands after a fact that a probe in headless Chrome 158 gave.

## Goals / Non-Goals

**Goals:**

- A trusted role loses nothing of a paste, when that role chooses so.
- The default choice gives the paste that the filter of PR #1381 gives.
- A paste with nothing to ask about goes through the editor in the same call, as before.

**Non-Goals:**

- No promise that the list of the dialog box holds each thing that can run after the keep choice
  (D2).
- No dialog box for content that the author writes in the editor or in the source view.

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

For a trusted role, the listener opens the dialog box when the filter removed an item. The editor of
that role keeps the items (D9).

For a role with no keep button, a second condition applies: the default choice must change the
content. The listener parses the paste as it came, and the filtered paste. It parses them as the
paste plugin does after the event: with the schema of the editor and without `meta` elements. When
the two results are the same, the editor removes each item itself, and no dialog box opens. The
editor of such a role removes the `onerror` attribute of an `img` element and a `script` element
outside media content (probe).

The test ignores white space, which is no item. The filter also removes the white space beside a
`script` element at the start or the end of a block. With that white space in the test, the dialog box
opened for such a paste (probe). Without its items, a paste at the end of a line can hold nothing but
white space, which goes there. The dialog box then still opens, because its default choice keeps a
selected text.

A part that the filter removes and the editor keeps makes the two results differ, so the dialog box
opens. An example is the `data-mce-selected` attribute beside an item that the editor removes
itself (probe).

Else the listener gives the filtered markup to the event, as before this change.

Alternative: a mark in each item, to find the items that the editor keeps (the first version of
this change). The list then showed only those items. With the keep choice of D2, the list must show
what the default button removes, so the marks have no use.

### D2: The keep choice pastes the markup as it came

After the keep choice, the listener inserts the markup as the `PastePreProcess` event gave it,
with `insertContent`. A first listener of Camaleon records that markup, before the other
listeners of that event: those of TinyMCE, of the page and of a plugin. No rule of the filter
applies. The paste plugin removes each script URL and each `meta` element from a paste, and in
Chrome each `style` attribute (probe). The editor of a trusted role keeps the markup (D9).

Two steps run before that event, so they also change a kept paste (probe):

- The editor removes the later attributes of a repeated name from the text of a paste
  (`text-editor-paste-filter`). A browser reads only the first one.
- The paste plugin gives a paste with a mark of Word to its Word filter. An example of such a
  mark is a `class` attribute that starts with `Mso`. That filter keeps only the elements and the
  attributes of a list of its own, so it removes each item. Such a paste thus opens no dialog
  box, and the keep choice cannot keep its items. `master` filtered such a paste the same way.

A scan of the clipboard text before the Word filter was not chosen. Markup from Word holds
conditional comments, so each paste from Word then opened the dialog box (probe).

The first version of this decision inserted the markup as it came to the main listener of Camaleon,
after the earlier paste filters. A kept paste then lost its `style` attributes in Chrome. The
maintainer decided on 2026-12-06 that the keep choice inserts the markup of the paste event. The
list of the dialog box still comes from the markup after the earlier paste filters. A part that an
earlier filter removed comes back with the keep choice, and the list does not show it.

The insert does not have the `paste` flag of TinyMCE. With that flag, the paste plugin removes an
image with a `data:` URL.

Chrome puts a `meta` element with the charset before copied markup, and a kept paste stores that
element (probe). The maintainer decided on 2026-12-07 that it stays. Alternative: the keep choice
removes a first `meta` element that has only a `charset` attribute. That is a filter of the kept
markup, and the keep choice has none.

The code does not judge what the kept markup holds (intended). The reasons of the maintainer:

- A role with the keep button is permitted to store such markup. It can write the same markup in
  the source view, which is no paste and has no filter.
- A rule that removes markup from a trusted role also removes markup that the role needs.

The first version of this change kept only the items that the dialog box showed. It applied each
other rule of the filter with each choice. It always removed a `script` element whose text holds
`<`, and a `data:` URL of a `use` element. The maintainer refused those removals on 2026-12-06.

So the list of the dialog box informs the author, and it is no guarantee. The list shows what the
filter found. The editor and a browser can read the kept markup in another way than the filter:

- The editor reads the markup after `<!--->` as the text of a comment, and a browser reads it as
  markup. The dialog box shows that markup as the text of the comment. After the keep choice, it is
  markup in the document of the editor, and its handlers can run.
- In the content of a `video` element, the editor ends that content at the first `</video` of the
  text of a `script` element. It reads the text after that as markup.
- The document of a `data:` URL holds handlers, and the dialog box shows only the URL.
- The parser of the filter can skip an element whose first attribute is `data-mce-bogus="all"`
  (F-D7). The list does not show an item inside such an element.
- The parser of TinyMCE reads some character references in another way than a browser. For
  `onclick="&#97lert(1)"`, the list showed `a(1)`, and the kept paste held `alert(1)` (probe).
  The maintainer decided on 2026-12-13 that the list shows the value that a browser reads. So
  the paste listener gives the filter the paste with each such reference written again
  (`text-editor-character-references`).
- A paste that the filter did not change still went to the paste plugin as it came. The parser
  of that plugin then read such a reference as TinyMCE reads it: a paste of `a &#8217s b`
  lost the `s` (probe). The maintainer decided on 2026-12-13 that each paste reads such a
  reference as a browser reads it. So the paste plugin gets each paste in the same form as
  the filter.

For this reason, the list shows each comment and each raw text element with its whole text. An
author who reads the list sees the markup that such a node hides.

Alternative: keep only the items that the filter can show as they run (the first version).
Alternative: read the kept markup with `DOMParser` as a browser reads it, and refuse the keep
choice when the two readings differ. Both alternatives still remove markup from a trusted role.

### D3: Cancel the paste, ask, then paste the filtered markup with the paste command

When it must ask (D1), the listener calls `preventDefault`. It keeps the selection, the `internal`
flag and the two markups: the paste as the paste event gave it, and the filtered paste. It opens the
dialog box. The probe confirmed that the content and the undo levels do not change then.

After each choice, the listener puts the selection back. After the keep choice, it inserts the
paste as D2 says. After the default choice, it runs `mceInsertClipboardContent` with the filtered
markup.

When the filtered paste holds nothing that the editor inserts, the listener runs no command after
the default choice. A selected text thus stays. The author chose a paste without the items, and a
delete of the selected text is no paste. A paste that opens no dialog box still replaces the
selected text with nothing, as before this change (intended).

For that test, the listener reads the filtered paste as the paste plugin reads it (D1). That
plugin removes each `meta` element, and Chrome puts such an element before copied markup (D2). A
paste with only that element and an item thus deleted the selected text before this test (probe).
White space alone counts as nothing.

The command fires `PastePreProcess` again. In that second event, the listener of Camaleon sets
`e.content` to the filtered markup. It writes that markup as it writes each paste: with the
attribute names of D9, the line feed of D11 and the lines of D12. In the editor of a trusted
role, it also starts the second set of child rules (D10). The listener filters nothing again. It
knows the second event from a variable that it sets only for the time of its own call of the
command.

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
  the dialog box closes.
- The insert of the chosen markup makes one undo level, as a paste without a dialog box does.
- For a drop, the paste plugin sets the selection to the drop point before the event. The range
  that the listener keeps is thus the drop point. After the cancel choice, the content is as before
  the drop.
- While the dialog box of an editor is open, that editor inserts no other paste. The listener
  cancels a second paste, with or without items. A second insert moves the content under the range
  that the listener keeps.
- TinyMCE still calls each later paste listener for that second paste. So the listener of Camaleon
  filters each paste before it cancels one.
- An earlier listener, such as the `paste_preprocess` filter of a page, can cancel a paste.
  TinyMCE still calls the listener of Camaleon, which then opens no dialog box. The editor inserts
  nothing of that paste.
- When the editor is removed while the dialog box is open, the listener inserts nothing.
- `mceInsertClipboardContent` returns before the insert when the dialog box opens. A script that
  reads the content directly after the command reads the content before the paste.
- The parser of TinyMCE stops with an error for some markup, for example an `li` element before
  a `ul` element with no content. The test of D3 for the filtered paste then counts that paste
  as content, and the paste command gets it. Without this, the error left the dialog box open
  after the default choice (probe).
- The listener marks the dialog box as open only after the window manager opened it. A theme
  with no window manager stops with an error there. With the mark set before, the editor then
  refused each later paste (probe).
- The filter adds the items of one element to the list one by one. One call with each item as
  an argument stopped with a `RangeError` for about 125,000 items of one element (probe).

### D5: A dialog box of the TinyMCE window manager

The dialog box is a window of `editor.windowManager`. It shows a short text, the list of the items
and the buttons.

- An attribute item shows the start tag of its element with only that attribute and its value. A
  `script`, a `base` and a `meta` element show the whole start tag. A `script` element and a raw
  text element also show their text and end tag.
- A comment, a CDATA section and a processing instruction show their whole text. A helper element
  shows its markup, as the serializer writes it.
- The text shows a value with its character references decoded, as a browser reads them. For
  this, the filter gets the paste with each reference in a form that TinyMCE and a browser
  read in the same way.
- The listener writes each item with `editor.dom.encode`, in a `pre` element. The probe confirmed
  that an item with the text `<img src=x onerror=…>` makes no element in the admin page.
- The list shows each value in full, in a box of a fixed size that scrolls. A cut value hides code
  from the author. Without a fixed size, the window takes the width of the longest item.
- The dialog box also works for an editor inside a Bootstrap modal, such as the settings of a menu
  item. A probe with an editor in such a modal confirmed the three buttons and the Enter and
  Escape keys. The modal stayed open.
- The first button is "Paste without them". It is the primary button and has the focus, so the
  Enter key chooses it (probe). The second button is "Keep them", only for a trusted role (D6).
  The third button is "Cancel". The Escape key and the close button cancel too (probe).
- For a trusted role, the text says that the keep button pastes all the markup as it is.

Alternative: `open_modal`, the Bootstrap modal of the admin panel. A text editor in full screen
covers it. An editor on a page without the admin scripts has no `open_modal`.

Alternative: `window.confirm`. It has two choices and cannot show a list.

### D6: The keep button and the rules of D9 follow the trust of the save scan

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
- Without the attribute and without the layout value, the dialog box has no keep button.
- The setup of the editor reads the answer one time, for the keep button and for the rules of D9.
  The field of the editor is in the page at that time (probe).

A role without the keep button gets the same dialog box with two buttons. The dialog box tells that
role what the paste loses. The save scan refuses the same items from that role, so the keep choice
has no use there.

The attribute is no security control of its own. The save scan still decides what a role stores.
The attribute decides only if a handler can run in the editor of that role before a save.

Alternative: one value in the admin layout for all editors of the page. The layout does not know
the post type or the record of each field.

Alternative: an Ajax request that asks the server at each paste. It adds an endpoint and a delay
for an answer that the page already has.

### D7: The strings come from the JavaScript locale files

The listener reads each string with `I18n()`, with the English text as the default. The files
under `config/locales/camaleon_cms/admin/js` get the strings, one file for each of nine locales.
Another admin locale has no JavaScript locale file and shows the English text, as for each other
JavaScript string.

| Key | English text |
|---|---|
| `paste.title` | Paste with code |
| `paste.intro` | The paste holds these items. They can run code or hide other markup. |
| `paste.keep_hint` | The keep button pastes all the markup as it is. Use it only if you know what each item does. |
| `paste.no_keep_hint` | Your role cannot keep them. |
| `paste.remove` | Paste without them |
| `paste.keep` | Keep them |
| `paste.cancel` | Cancel |
| `editor.format_failed` | The editor cannot do this format here. The content did not change. |

### D8: An editor with its own setup, and the editors of plugins and themes

- A page that gives its own `setup` replaces the setup of Camaleon. It gets no filter and no
  dialog box, as before. No surveyed caller does this (`docs/ai/ecosystem.md`).
- An editor of a plugin or a theme with the settings of Camaleon gets the dialog box. Its page has
  no `data-cama-paste-keep` attribute, so only an administrator gets the keep button there.
- A plugin whose save trusts a role for unfiltered markup can put the attribute on its field. An
  example is `cama_contact_form` with `contact_form_unfiltered_html`. `docs/ai/ecosystem.md`
  records the attribute as a contract.

### D9: The editor of a trusted role keeps each element, each attribute and each script URL

TinyMCE removes what its schema does not permit, in three places. The paste plugin parses a
paste. The editor inserts markup. At each save, the editor writes its document as markup. So a
rule for one paste cannot keep the markup: the next save removes it. The same applied to markup
that a trusted role wrote in the source view.

So the setup gives the editor of a trusted role (D6) wider rules, for all its content:

- No rule for a script URL of an attribute. The setup gives each editor `allow_script_urls: true`,
  unless the page gives that setting (`text-editor-repeated-attributes`). So a page that gives
  `allow_script_urls: false` gets the URL filter of TinyMCE also for a trusted role.
- At `PreInit`, the schema gets the rule `*[*]` for the elements that it does not know, such as
  `script`, `svg` and a custom element. The setup does not write the rule into
  `extended_valid_elements`: a plugin can read that setting.
- At `PreInit`, each element that the schema knows takes each attribute.
- A plugin can call `editor.schema.addValidElements` after the setup. That call replaces the
  rule of an element, and with it the pattern for each attribute (probe). So the setup wraps
  that method, and each element with an exact name gets the pattern again after the call.
- A rule with a wildcard in its element name, such as `x-*[foo]`, is in a list that the setup
  cannot read. So the setup also wraps `editor.schema.getElementRule`. Each rule that the
  schema gives then gets the pattern, and keeps its other flags (probe).
- For the name `constructor`, that method gives the `Object` function of the page, which is no rule. The
  wrapper leaves it as it is.
- A page can give `valid_elements`, `invalid_elements` or `valid_children`. Those settings then
  remove or move no element in the editor of a trusted role, because the schema permits each
  element. A rule of the page that needs an attribute still removes an element (probe). So does
  the rule of TinyMCE for a `span` element that the settings of the page do not name.
- At `PreInit`, each element takes each element of the head of a page as a child, such as `meta`,
  `style` and `script`. The schema permits most of them only in the `head` element, and the editor
  removed them. The schema permits a `script` element in a `div` or a `p` element, and not in
  each element, for example not in a `ul` element.
- An `svg` and a `math` element are content. Without this rule, the editor empties a paragraph
  that holds only such an element (probe). TinyMCE gives all the schemas of a page one map of
  the elements that are content, unless the `non_empty_elements` setting names them (probe). So
  the setup writes that setting for a trusted editor, before TinyMCE makes the schema. The
  setting holds the elements of that map, and `svg` and `math`.
- After the Enter key, TinyMCE puts the caret before an element of a second map, such as an
  `img` element. The setup writes the `move_caret_before_on_enter_elements` setting the same
  way, with `svg` and `math`. Without that setting, the caret went into the `svg` or `math`
  element (probe).
- TinyMCE removes an element of some kinds when it has no content, for example `strong`, `em`,
  `sub`, `blockquote` and `table`. That rule stays on. For the rule, TinyMCE calls the `isEmpty`
  method of its node class at the end tag of each such element. It calls the method again
  after it removes the last `br` element of a block. At `PreInit`, the setup wraps that method
  once for the page.
- For an element of those kinds, the wrapper answers that the element has content when it has
  an attribute. It answers the same when the element holds an element with an attribute. Else
  the method of TinyMCE answers, so an element with no attribute goes at the same time as in
  each other editor.
- TinyMCE also fills a block of some kinds with a space when it has no content, for example
  `td` and `h2`. It then removes what the block holds. It asks the same method. For such a
  block, the wrapper answers that the block has content when it holds an element with an
  attribute.
- The caller of that rule gives the method a test of its own. A filter of the editor puts a
  `br` element into a heading with no text, for the caret. It gives no test, and the wrapper
  gives it the answer of TinyMCE (probe).
- In an insert at the caret, TinyMCE moves a block out of an inline element around the caret
  (D10). For the content before the block, it makes a copy of that element and asks the method
  about the copy. The copy has the attributes of the
  element and no parent. The wrapper gives a node with no parent the answer of TinyMCE. Else
  the editor stored the copy with no content beside the element (probe). An element with an
  attribute and no content before that block goes with the copy.
- TinyMCE also moves a block out of an element that cannot hold it, such as a `p` element, and
  splits that element at the block. It then asks the method if each part has content, with a
  test, and removes a part with none. A part lost an element with an attribute and no content.
  An example is `<div class="clearfix"></div>` after a block in a `p` element (probe).
- The maintainer decided on 2026-12-12 that an element with an attribute stays there. So the
  wrapper answers a caller with a test for each element. Before, it answered only for an
  element that TinyMCE removes or fills when it has no content. Outside an insert, the wrapper
  also answers for a node with no parent.
- In an insert, a node with no parent keeps the answer of TinyMCE (above). An element that
  TinyMCE neither removes nor fills gets a narrower answer there. A part of it has content only
  when it holds an element of the insert with an attribute. TinyMCE marks each element of an
  insert with a `data-mce-fragment` attribute.
- TinyMCE also removes a part of the `p` element that holds only a `br` element. TinyMCE tests
  that part by the name of its one child, so the `isEmpty` wrapper cannot answer. TinyMCE thus
  removed a `br` element with an attribute, for example `<br style="clear: both">` after a
  floated block (probe).
- The maintainer decided on 2026-12-12 that a `br` element with an attribute stays in that
  part. So the function that puts the names in adds a comment with the mark of the editor
  after that `br` element. The function adds the comment only before an end tag, a block or
  the end of the markup. The part of the `p` element then holds two nodes, and TinyMCE keeps
  it. The editor removes the comment from the tree.
- A `br` element whose attributes all have a `data-mce-` name gets no comment. TinyMCE still
  removes a part that holds only a `br` element with no attribute, as in each other editor.
- TinyMCE reads a comment start with no end as text. A comment of the editor after such a start gave it
  an end, and the content then held that comment, for each role (probe). So no comment of the editor
  goes after such a start.
- Alternative: a wrapper of the `empty` method of the node class. TinyMCE calls
  `empty().remove()` on that part, so the part goes also when `empty` does nothing.
- The wrapper is on a class, so each editor of the page calls it. It changes the answer only
  for the schema of a trusted editor. Each caller gives the method the map of the elements
  that are content. The schema of a trusted editor has a map of its own, as above, and the
  setup puts a mark on that map. The editor of another role and the schema of the paste filter
  thus get the answer of TinyMCE.
- An attribute that Camaleon or TinyMCE adds for its own use is no attribute of the content.
  Those attributes are the marks of Camaleon and each attribute with a name that starts with
  `data-mce-`, except `data-mce-tabindex` (below). An example is the mark that TinyMCE gives
  each element of an insert.
  `camaleon_editor` tests with a `data-mce-kept-tag` attribute if the editor removes an element.
  When that attribute was content, four more examples of its suite failed. An element with a `data-mce-type` attribute is an element of TinyMCE,
  such as a selection mark, and the method of TinyMCE reads it.
- An attribute of the content is an attribute that the editor writes at a save. TinyMCE gives a
  table and an anchor in its document a `class` attribute with a `mce-item-` name. It writes no
  `style` attribute that has no declaration. With those attributes as content, the editor
  stored a `table` element with no content and no attribute (probe).
- TinyMCE keeps a `tabindex` attribute of the content as `data-mce-tabindex` in its document. So
  that attribute is content. Without this rule, the editor removed a `strong` element with only
  a `tabindex` attribute (probe).
- At each save, the serializer of TinyMCE removes the last `br` element of a block, and does not
  read its attributes. An example is `<br style="clear: both">` at the end of a `div` element
  (probe). The maintainer decided on 2026-12-08 that the editor of a trusted role keeps such a
  `br` element when it has an attribute of the content.
- No hook runs before that rule: it is the first `br` filter of the serializer. So the wrapper of
  `editor.serializer.serialize` gives the serializer a copy of the content when the content
  holds such a `br` element. In the copy, a `wbr` element with the mark of the editor follows
  that `br` element, and the `br` elements directly after it. The rule then finds no last `br`
  element there. The wrapper removes those `wbr` elements from the result.
- The copy is in a document with no window. Such a copy loads no image and runs no handler of
  the content (probe). Two `br` elements at the end of a block stay, as before (probe).
- For a role that is not trusted, a save removed such a `br` element, as before this change
  (probe). The maintainer decided on 2026-12-13 that the editor of each role keeps such a `br`
  element.
- TinyMCE also removes the last `br` element of a block when it reads markup. So for such a
  role, the parse function of the editor puts a comment with the mark of the editor after
  such a `br` tag. The parse function does so when an end tag, a block or the end of the
  markup follows the tag. The parse function removes those comments from the tree.
- For such a role, a second wrapper of `editor.serializer.serialize` gives the serializer a
  copy of the content with the same `wbr` elements. An attribute that the editor of that role
  removes is no attribute of the content, so a `br` element with only such an attribute goes.
- A script can also give the serializer a `DocumentFragment`. The wrapper of each role changed only
  an element. So the result for a fragment had no last `br` element. In the editor of a trusted
  role, it also had `click` for `@click` (probe). Now each wrapper puts a copy of the nodes into a
  `div` element, makes its changes there, and gives TinyMCE a fragment again.
- That wrapper tests the attributes as the wrapper of a trusted role does. A `tabindex`
  attribute counts, under the name `data-mce-tabindex` of the document. A `class` attribute
  that holds only `mce-item-` names does not (probe).
- TinyMCE does not count a selection mark between two `br` elements. So the `wbr` element goes
  after the last `br` element that follows directly, also behind such a mark (probe).
- The page gives the document for the copy, and not the document of the editor. An `img` element
  with the name `implementation` in the content stands for that property of the document of the
  editor (probe). The format commands below take their copy the same way.
- A form control with the name `attributes` stands for that property of its form. So the code
  reads and writes the attributes of an element with the methods of the class (probe).
- An insert also calls `querySelector` and `getElementsByTagName` on an element of the content.
  With a form control of that last name, an insert stopped with an error (probe). So the code
  calls those two methods of the class too.
- Alternative: the `remove_trailing_brs` setting off, and a copy of the rule in Camaleon. The
  copy needs functions that TinyMCE does not give to a page.

- The parser of TinyMCE reads only letters, digits, `_`, `:` and `-` in an attribute name. It
  made `click` of `@click`, and two attributes of `x-on:click.prevent` (probe). It does this for
  each role, at each read of markup. The maintainer decided on 2026-12-08 that the editor of a
  trusted role keeps such a name.
- No setting and no hook of TinyMCE 4.9.11 reaches the pattern of that parser. So the parser gets
  another name for such an attribute: `data-cama-name-`, the mark of the editor and the code of
  each character. The parser reads each character of that name.
- The wrapper of `editor.parser.parse` puts those names into the markup, and puts the names of
  the author back into the tree. The copy of the content for the serializer has those names
  too. The wrapper of the serializer puts the names of the author back into the result.
- A `template` element keeps its children in a fragment of its own, and the markup of the
  document holds them. So the copy for the serializer also gets the new names and the `wbr`
  elements in that fragment (probe).
- The paste plugin parses a paste after the paste listeners. So the paste filter and the paste
  listener of Camaleon put those names into a paste. A paste listener that a plugin adds after
  them reads those names, and not the names of the author (probe).
- The editor removes the later attributes of a paste before the paste plugin reads it
  (`text-editor-paste-filter`). That rule reads the text of the paste with the attribute
  pattern of TinyMCE, which read `@click` beside `@click.outside` as a second `click`
  attribute. The paste then lost that attribute (probe). So for the editor of a trusted role,
  the rule reads the markup with the new names. It then gives the names of the author to the
  paste plugin.
- The Word filter of the paste plugin reads each name as TinyMCE reads it, and keeps no such
  name. So a paste with a mark of Word keeps the rule of the editor of another role. For that
  mark, the setup has a copy of the test of the paste plugin of TinyMCE 4.9.11.
- The names of the author can make the function read the changed text in another way. Such a
  paste stays as it was, and the paste filter then keeps the first attribute (probe).
- A plugin adds an attribute filter of the parser or of the serializer by the name of the
  attribute in the document. Such a filter runs while the attribute has its new name, so it ran
  for no element. The editor thus adds a filter for such a name under the new name, and the
  filter gets that name as its name argument. Without this, `camaleon_editor` stored a protected
  part in the value of such an attribute as an escaped comment (probe).
- The function that puts the names in reads a start tag as the HTML parser of a browser reads
  it. It changes a start tag only when the start tag pattern of TinyMCE 4.9.11 gives the same
  end. A comment and the raw text of an element such as `script` stay as they are (probe).
- TinyMCE uses that pattern on the markup with a `>` after it, and reads a start tag with no end
  as text. The function does the same. On the markup alone, the pattern needed hours for a start
  tag with no end and many words (probe). As for TinyMCE, a comment ends at `-->` or at `--!>`,
  and a comment start with no end is text.
- The parser of TinyMCE can read such a start tag as text. The new name is then in a text or in
  a value. So the wrapper also puts the names back into each text and each value of the tree.
- The function tests the pattern only at the index of each start tag. A pattern with the `g`
  flag searches the rest of the markup after a failed match. With 20,000 start tags of the form
  `<a"q" @b>`, the editor then needed many seconds (probe). So the pattern has a second
  alternative, which takes one character at that index.
- That pattern can end a quoted value at its first `>`. It does so when only one white-space
  character stands between the value and the end of the tag. It also does so when another
  character directly follows the value. TinyMCE then cut the value and changed the attribute
  names of the tag, for each role (probe). The maintainer decided on 2026-12-08 that the editor
  of a trusted role reads such a tag to its end.
- So the function removes that white-space character, or puts a space after the value. A browser
  reads the same attributes from the changed tag. The function does this only when the pattern
  then gives the same end, and not for a tag with a quote outside a value (probe).
- A character such as U+00A0 is white space for that pattern, and the start of an attribute name
  for a browser. So the function also puts a space after a quoted value before such a name. Else
  the new name followed the value directly, and TinyMCE cut the tag (probe).
- A quote outside a quoted value can start a value for TinyMCE: a quote in a name, or in a value
  with no quotes. TinyMCE then read the tag with another end, for example
  `<div a"b title="x>y" >` (probe). The maintainer decided on 2026-12-12 that the editor of a
  trusted role reads such a tag to its end too.
- For such a tag, the function writes each `>` of a quoted value as a character reference. It
  does the same for each quote of a value with no quotes. Each name gets its new name. The tag
  then holds a `>` only at its end, and a quote only around a value. So TinyMCE reads the tag
  to that end.
- A browser reads the same attributes in the changed tag as in the tag of the author. The
  function tests the changed tag alone against the pattern, so the cost is one pass over the
  tag.
- A quote in a name can pair with a quote in a value with no quotes. TinyMCE then read the
  tag of the author to its end, and the function left that value as it was. The new name has
  no quote, so TinyMCE read the changed tag to a later quote. The markup after the tag then
  became attributes (probe). So each tag with a quote in a value with no quotes gets those
  references.
- A browser reads a `/` directly after the name of the element as white space, unless the tag
  ends there. TinyMCE read such a tag as text, for example `<div/class="k">` (probe). The
  maintainer decided on 2026-12-12 that the editor of a trusted role reads it as a browser
  reads it. So the function writes a space in the place of that `/`.
- A `/` directly before the end of a start tag makes TinyMCE read an element with no content.
  A browser ignores that `/` for an element that is not void, and keeps the element open. An
  example is `<i class="fa fa-check" /> Done` (probe). A save then moved the text out of the
  element that the page showed it in.
- The maintainer decided on 2026-12-13 that the editor of a trusted role reads that `/` as a
  browser reads it. The decision of 2026-12-12 was that the rule of TinyMCE stays.
- TinyMCE reads the first `/` of the attributes as the end of the element when it is their last
  character. So the function writes a space in the place of each `/` after the last attribute.
  When the `/` is the end of a value with no quotes, the function writes a space after that
  value.
- A void element keeps that `/`, and so does an element with raw text. In an `svg` or `math`
  element, that `/` ends the element for a browser too, so a start tag there keeps it.
- A part of an `svg` or `math` element can hold HTML, such as a `foreignObject` or an `mtext`
  element. In such a part, a browser reads an element as an HTML element, and ignores a `/`
  before the end of its start tag (probe). The maintainer decided on 2026-12-13 that the
  editor of a trusted role reads an element in such a part as a browser reads it.
- So the function finds the namespace of each element as the HTML standard gives it. The
  function holds a list of the open elements from the first `svg` or `math` element. A
  browser also moves some HTML elements out of an `svg` or `math` element, such as a `div`
  element. The function reads such an element as an HTML element.
- An `svg` or `math` element takes the namespace of its parent, unless that parent holds HTML.
  So a `math` element in an `svg` element is an SVG element, and its `mi` element holds no HTML
  (probe).
- The function reads the `encoding` attribute of an `annotation-xml` element from the
  attributes of the start tag. It reads the `color`, `face` and `size` attributes of a `font`
  element in the same way. Text in the value of another attribute is no attribute.
- An end tag ends the nearest open element with its name. As for a browser, an end tag in
  HTML content does not end an element outside that content.
- For an SVG or a MathML element, TinyMCE read the end of the element in another way than a
  browser. With a `/` in a value or between two attributes, TinyMCE read no end of the
  element. TinyMCE then put the next elements into that element, for example after
  `<use xlink:href="/s.svg#a"/>` (probe). The function now writes a space in the place of the
  last `/` of such a tag, and an end tag after the tag.
- TinyMCE also read an end when the `/` is the end of a value with no quotes, and a browser
  reads none. The function writes a space after that value, as for an HTML element.
- A probe compared 500 random `svg` and `math` elements with a browser, for each of two
  seeds. Before, the nesting was different for 255 of the first 500. Now it is the same for
  each. The probe held no `a` element in an `a` element, which TinyMCE moves by another rule.
- TinyMCE reads the content of a `title` element as raw text, also in an `svg` element. A
  `title` element with HTML content in an `svg` element keeps that rule. TinyMCE writes that
  content again as it is.
- The maintainer decided on 2026-12-13 that each other role gets the rule for a `/` before the
  end of a start tag too.
- For such a role, a second function reads each start tag with the token expression of
  TinyMCE. The second function writes a space after that `/`, or in its place when the `/`
  directly follows the name of the element. TinyMCE then keeps the element open, and reads
  the same attributes as a browser.
- The second function changes the markup in the parse function of the editor, in the paste
  filter and in the paste listener. The second function finds the namespace of each element
  with the same list of open elements. It changes no start tag of an SVG or a MathML element.
- A probe compared 600 random documents with a browser for such a role, for each of two seeds.
  Before, the nesting was different for 280 of the first 600. Now it is the same for each.
- For such a role, TinyMCE read some tags as text. In such a tag, a `/` directly follows the
  name of the element, and the tag does not end there. An example is `<br/ >`. The maintainer
  decided on 2026-12-13 that each other role gets the rule for that `/` too.
- The second function writes a space in the place of that `/`, only where TinyMCE then reads a
  start tag. Text that is no tag for TinyMCE stays as it is. The text of a comment and of a
  raw text element stays too.
- The second function runs the pattern of TinyMCE for the rest of a tag on the markup with a
  `>` after it. The parser does the same. With no `>` after the last value, that pattern did
  not return in 120 seconds for a short tag with a quote in it (probe). A tag that needs the
  added `>` is text.
- The paste plugin reads a paste with such a tag and no other markup as plain text, before the
  paste listeners. Such a paste goes in as text, for each role.
- A second probe compared 600 random documents that hold such tags with a browser, for each of
  two seeds. Before, the nesting was different for 115 of the first 600. Now it is the same
  for each.
- TinyMCE reads the content of some elements as raw text, to the end tag of that name or to
  the end of the markup. Examples are `title` and `style`. A browser ends an SVG or a MathML
  element with such a name at a `/` before the end of its start tag. So `<title/>` in an
  `svg` element took the rest of the content as its text (probe). For a role that is not
  trusted, the editor showed no content for such markup (probe).
- The maintainer decided on 2026-12-13 that each editor ends such an element as a browser ends
  it. Each of the two functions writes a space in the place of that `/`, and an end tag after
  the tag.
- A browser opens an `i` or `b` element with no end tag again in each later block. TinyMCE
  closes such an element at the end of its parent, with or without that `/`.
- The function reads a comment, a CDATA section, a doctype and a processing instruction as
  TinyMCE reads them. So it changes no start tag in the text of such a token (probe). Because
  of the added `>`, a token that lacks only its last `>` is a token too.
- Alternative: `&gt;` for each `>` of each quoted value. It changes each tag with such a value,
  and not only the tags that TinyMCE cuts. So only a tag with a quote outside a quoted value
  gets those references.
- Alternative: a stated limit of the requirement. The maintainer refused it on 2026-12-08.
- At each of those places, the editor writes the markup from a tree. A name of the author is
  thus one whole attribute name in the markup that a browser gets. Such a name is no `on*` name,
  so the paste filter does not read it. In the probe, a paste with the name `a"onmouseover` kept
  one attribute with that name.
- The media plugin keeps an attribute of a media element in its placeholder, under `data-mce-p-`
  and the new name. That name stays in the document. At a save, the media element gets the new
  name, and the wrapper puts the name of the author back (probe).
- A placeholder from another editor has the mark of that editor in such a name. The copy for the
  serializer gives it the mark of this editor, and the paste filter reads the name of the author
  from it (probe).
- Content of another role, and a paste, can hold a name of that form with the codes of any text.
  The save scan permits such a `data-` name. The first code put back a name with any mark, and
  wrote the text of its codes into the markup. The codes of `onerror` thus gave an `onerror`
  attribute with no dialog box, and codes with a `>` gave a `script` element (probe).
- So the editor puts back only a name with its own mark. The mark is a new random value for each
  editor, so markup from another role or from another page does not hold it. The codes must also
  give one attribute name that the parser of TinyMCE cannot read. Such a name has no white
  space, `/` or `>`, and has `=` only as its first character. Each other name of that form stays
  as it is (probe).
- The mark of another editor counts only in a `data-mce-p-` name of a media placeholder, at a
  save and in the paste filter. There too, the codes give only a name that the parser of TinyMCE
  cannot read, so no `on*` name.
- A browser writes the letters A to Z of a name in lower case, and the function does the same.
- About 1,800 random documents of correct markup with no such name gave the same content before
  and after this rule (probe).
- Alternative: a stated exception of the requirement. The maintainer refused it on 2026-12-08.

- TinyMCE parses each `style` attribute. Its style parser removes a script URL and an SVG `data:`
  URL, and cuts a URL with no quotes at `;` (probe). At `PreInit`, the setup gives the style
  object of the editor a parser with `allow_script_urls`. That parser gets each URL with no
  quotes in quotes. The text `url(` in a CSS string is no URL, also after a quote with a
  backslash, and the string stays as it is.
- A loop over the characters of the value puts those quotes, and reads each character one time.
  The first version was a regular expression. It needed seconds for a long value with many
  `url(` starts and no `)` (probe). A CSS string or a URL with no end stays as it is.
- A comment of the value stays as it is. With quotes around a URL in a comment, the style parser
  of TinyMCE removed the declaration after that comment (probe).
- In a URL with no quotes, a backslash and the character after it stay as they are. The first
  version put a second backslash before `\'`, and a browser then ignored the declaration (probe).
- A white-space character after a backslash is a part of the URL too. The function trimmed
  that character at the end of a URL and kept the backslash, which then took the closing quote
  (probe).
- TinyMCE makes a `span` element of a `font` or `strike` element, with a style parser of its
  own. The setup wraps those node filters, and puts back each declaration that they removed. The
  declaration goes back at its place in the style: after a longhand such as `background-color`,
  the `background` shorthand resets that longhand.
- The function tests each name as an own property of its list. A name such as `constructor` is
  a property of each object, and the function stored the text of a function as its value
  (probe).

The maintainer decided on 2026-12-06 that the editor of a trusted role keeps the URLs of a
`style` attribute too. No setting of TinyMCE 4.9.11 reaches the two style parsers. So the setup
replaces the `parse` function of `editor.dom.styles`, and wraps the filters in the list of
`editor.parser.getNodeFilters()`. The new parser also keeps a `behavior` declaration, an
`expression()` value and a comment in a value. A URL with no quotes and an unescaped bracket stays
cut: it is not valid CSS, and Chrome ignores its declaration (probe).

The maintainer decided on 2026-12-06 that an element with no content stays when it has an
attribute. With the rule off and no filter, the editor stored the `strong` element that it puts
into the new paragraph after the Enter key (probe). After the Enter key, TinyMCE also copies a
format element with its attributes into the new paragraph. That copy stayed when it had no
content, and a page showed no empty line for such a paragraph (probe).

The maintainer decided on 2026-12-13 that the editor of a trusted role stores no such copy. The
copy holds only a `br` element of TinyMCE, which an element of the author does not hold. The
serializer gets the content with that `br` element in the place of the format element. The
paragraph is then empty. For another role, TinyMCE gives that result only for a kind that it
removes when empty, such as `strong`. It still keeps such a copy of a `span` or a `code` element.

The maintainer decided on 2026-12-07 that a wrapper of `isEmpty` keeps such an element.
Alternative: the rule off in the schema, and node filters that remove such an element when it
has no attribute. A node filter cannot run at the time of the rule, and other filters changed
an element before it. The cost of the wrapper is a change of a TinyMCE class for each editor of
the page.

With the node filters, the editor of a trusted role did not return the markup of TinyMCE for
some elements with no attribute. It removed a `blockquote` element that holds only a paragraph
with a `br` element, after a `br` element earlier in the content. It kept a `strong` element
that holds only a selection mark (probe).

An `href` or `src` attribute with an empty value:

- A filter of the serializer of TinyMCE removes such an attribute at each save, for each role,
  and no setting stops it. An example is `<a href="" onclick="go()">go</a>` (probe). A browser
  reads such a value as the URL of the page.
- The maintainer decided on 2026-12-12 that the editor of a trusted role keeps such an
  attribute.
- So in the copy for the serializer, such an attribute has a text with the mark of the editor
  as its value. Its `data-mce-` copy has that value too. The filter then writes that text, and
  the wrapper of the serializer removes it from the result.
- Such an attribute is now an attribute of the content, so an element with no content keeps it.
- That filter also writes each `style` attribute again, from the declarations that TinyMCE
  reads. A `style` attribute with no declaration thus goes. This exception stays: the editor
  also writes each other `style` value again.

An empty `class` attribute:

- In its document, TinyMCE keeps a class of its own on a `table` element and on an `a` element
  with no `href` value. An example is `mce-item-table`. Each time TinyMCE sets or clears that
  class, it removes a `class` attribute that is then empty (probe). So an empty `class`
  attribute went from those two elements at a save, for each role.
- The maintainer decided on 2026-12-13 that the editor of a trusted role keeps an empty `class`
  attribute on those two elements too. On the same day, the maintainer decided that the
  editor of each other role keeps that attribute too.
- The parser of each editor gives a `table` or `a` element with an empty
  `class` attribute a `data-cama-class` attribute. That attribute holds the mark of the
  editor, and stands directly after the `class` attribute. At a save, the `data-cama-class`
  attribute becomes the empty `class` attribute again, unless the element has a class of the
  author by then.
- Each editor removes that mark at a save (D19).

The text `data-mce-type` in a start tag:

- TinyMCE gives its own elements a `data-mce-type` attribute, such as a selection mark. Its
  parser searches the text of each start tag for that name. When it finds the text, also in a
  value, it removes each URL attribute and each `on*` attribute of the element (probe).
- The parser does this at the read, at each save and in the paste filter. The paste filter then
  found no item, and the dialog box did not open (probe).
- The maintainer decided on 2026-12-12 that the editor of a trusted role keeps those attributes.
- So the function that puts the names in also gives the parser another text in that place.
  The text is `data-cama-type-` and the mark of the editor. The copy for the serializer gets
  that text too. The editor puts the text of the author back where it puts the names back.
- An element of TinyMCE has a `data-mce-type` attribute with the value `bookmark` or
  `format-caret`. A start tag with such an attribute stays as it is.
- A `data-mce-type` attribute with another value comes from a copy of an editor document. The
  function that puts the names in removes that attribute at the read. The element then keeps
  its other attributes. TinyMCE removes a `data-mce-type` attribute at each save.
- The function writes a character such as U+00A0 in a value with no quotes as a character
  reference. It writes none in the value of a removed `data-mce-type` attribute. With that
  reference, the function wrote the rest of the removed value again, and TinyMCE read that
  rest as attributes (probe).
- A `/` before a removed last `data-mce-type` attribute then stands directly before the end of
  the tag. TinyMCE reads it there as the end of the element (probe). So the test for such a
  `/` reads the tag without the removed attributes.
- A browser also ends the name of an element only at a white-space character of HTML. TinyMCE
  ended it at a character such as U+00A0, and read the rest of the name as attributes. A
  browser reads such a tag as one element with no attribute. A save by a trusted role made a
  live `img` element with a handler of it (probe).
- The maintainer decided on 2026-12-15 that the editor keeps such a name. The parser and the
  serializer of TinyMCE get another name for the element, which starts with `cama-tag-`. The
  editor puts the name of the author back, as for an attribute name. The document of the
  editor holds the name of the author.
- A `cama-tag-` name ends with the code of each character of the name of the author. The editor
  puts a name back only when those codes give an element name that holds a character such as
  U+00A0. Each other name that starts with `cama-tag-` stays as it is.
- Such a name can hold the text `data-mce-type` too. The first version changed that text in the name,
  and it also gave the element its new name. The two changes of one place wrote the text after the
  name two times, and TinyMCE read the second copy as attributes. After the default choice of the
  dialog box, a pasted element then had a live `onmouseover` attribute (probe). Now the function
  changes that text only in the attributes of a start tag.
- The function tests a start tag in the form that TinyMCE gets, with the `cama-tag-` name. With the
  name of the author, that test gave another result. TinyMCE then read a tag with a `/` directly
  after the name as text, and it made `click` of `@click` (probe).
- TinyMCE removes each U+FEFF from its undo levels. So an undo also removes that character from such a
  name (a limit of TinyMCE, probe).
- TinyMCE writes each `font` element as a `span` element, in the parser and in the serializer. A
  browser moves a `span` element out of an `svg` or `math` element, with each element after it
  (probe). A browser reads a `font` element there as an SVG or a MathML element, unless it has a
  `color`, `face` or `size` attribute.
- So the `font` filter of the parser does not get such an element. A page cannot change the
  filters of the serializer. The serializer thus gets such an element under a `cama-tag-` name.
- The filter that keeps the first of two attributes with one name still gets such an element. The first
  version left it out too, and a save stored the last `style` attribute (probe).
- A browser ends an `svg` element before a `div` element in it. A `font` element after that is an HTML
  element, and the serializer made a `span` element with an empty `style` attribute of it (probe). So
  a filter of the serializer removes that attribute.
- Each other element name that TinyMCE cannot read stays text, as before. An example is
  `<user@example.com>` (probe).
- The editor does not store a `data-mce-type` attribute. In the editor of another role, an
  element with that attribute skips the attribute rules of TinyMCE. Without the media plugin,
  a script in the `srcdoc` attribute of an `iframe` element then ran in that editor (probe).
  The maintainer decided on 2026-12-12 that the editor removes the attribute.
- Alternative: a stated exception of the requirement. The maintainer refused it on 2026-12-12.

An `a` element with an `id` or a `name` attribute and no `href` value:

- TinyMCE moves the content out of such an element, for each role. An example is
  `<a id="open" class="btn" onclick="go()">Open</a>`, which lost its text (probe). The maintainer
  decided on 2026-12-12 that the editor of a trusted role keeps the content in the element.
- The setup gives the editor of a trusted role `allow_html_in_named_anchor: true`, unless the
  page gives that setting. The parser and the serializer of the editor then have no such rule.
- In its document, TinyMCE gives such an element the `mce-item-anchor` class. That class shows
  the element as a box of 9 pixels, which the author cannot edit (probe). A listener of the
  `VisualAid` event removes that class from an element with content.
- The paste plugin parses a paste with a parser of its own, which has the rule. So the paste
  filter gives the `id` and `name` attributes of such an element a `data-cama-name-` name. The
  parse function of the editor puts the two names back before it reads the markup.
- Alternative: a stated exception of the requirement. The maintainer refused it on 2026-12-12.

The other rules of the editor stay. For example, a `b` element becomes a `strong` element, and
the editor writes each attribute name in lower case.

A page that gives `media_filter_html: true` keeps the filter of the media plugin, for each role
(the `text-editor-media-content` spec). That filter removes the `script` tags and the `on*`
attributes of media content, also from a kept paste. The example of that setting in the suite
runs as an administrator.

Two elements act on the document of the editor itself:

- A `base` element changes the URLs of that document. In the probe, an image with a relative URL
  then loaded from the other path.
- A `meta` element with a refresh loads another page into the frame of the editor. In the probe,
  the frame showed the other page after the time of the refresh.

The maintainer decided on 2026-12-06 that the editor of a trusted role keeps both, and that they
act in the document of the editor (intended). After a refresh, the frame shows the other page, and
the author cannot change the content there. The editor still returns the content that it had
before that page, so a save stores it (probe). The author removes the element in the source view.

Alternative: other element names for the two elements in the document of the editor, so that they
do not act there. The maintainer refused it on 2026-12-06.

The editor of another role keeps its rules. When such a role saves content of a trusted role, its
editor removes what its rules do not permit, as before this change.

Some rules of this design apply to each role, and each such rule says so. Examples:

- the rule for a `/` before the end of a start tag
- the rule for an empty `class` attribute
- the rule for one line feed after the start tag of a `pre` element (D11)

Alternative: `verify_html: false`, which turns the rules of the schema off. In the probe, a `b`
element then stayed a `b` element, and the editor still removed `link`, `style` and `meta`
elements.

### D10: The editor of a trusted role keeps an element that holds a block

TinyMCE removes an element that holds a block where its rules permit none. An example is an `a`,
`span`, `ul` or `h2` element around a `div` element. The attributes of the element go with it.
TinyMCE also splits an inline element around a block, and it nests a copy of the element in the
first part (probe). The maintainer decided on 2026-12-07 that the editor of a trusted role (D6)
keeps such an element.

The rules:

- The setup makes a second set of child rules. In that set, each element can also hold each
  element that the HTML parser of a browser keeps there.
- The first version of the second set added only the blocks that a `div` element can hold. The
  editor then still removed a `dt` element in a `div` element, and moved a `span` element out
  of a `ul` element (probe). The maintainer decided on 2026-12-07 that the second set holds each
  pair that a browser keeps.
- A probe parsed each pair of the element names of the schema in Chrome 158. The browser can
  move or ignore the children of this list, and the rules of TinyMCE stay for these pairs:
  - each child of a part of a table or of a `keygen` element
  - a part of a table outside a table, and an `html`, `head` or `body` element in each parent
  - an element that ends a `p` element, in a `p` element
  - an `a`, `form` or `li` element in an element of the same name
  - a heading in a heading, and a `dd` or `dt` element in a `dd` or `dt` element
  - a `select` or `input` element in a `select`, `optgroup` or `option` element
  - an `hr` or `optgroup` element in an `optgroup` or `option` element
  - an `option` element in an `option` element
- The setup decides a pair by the names of the parent and the child. So the rules of TinyMCE
  also stay where Chrome keeps such a pair. An example is an `input` element in an `option`
  element outside a `select` element (probe).
- The schema of TinyMCE does not know the `search`, `listing`, `plaintext` and `xmp` elements,
  so the probe did not read them. A browser also ends a `p` element before each of them. The
  editor of a trusted role keeps them, and TinyMCE puts a `p` element around a `search` element
  at the top level. Each save then added `br` elements around that element (probe). So these
  four names are blocks for the rule of a `p` element that holds a block, below.
- Before each use, the setup makes the two sets again when the child rules of the schema
  changed. A plugin can change those rules after the setup, for example with
  `addCustomElements`. With two sets from `PreInit`, the editor of a trusted role removed such
  a custom element (probe).
- The parse function gives the rule of a `div` element to each element name that the schema
  does not know. One second rule serves all those names. With a second rule for each name, the
  two sets had the square of the number of names, and 8,000 names took 40 seconds (probe).
- An element with raw text, such as `script`, does not get the rule of a `div` element. At an insert,
  TinyMCE puts a `span` element as a marker into the last block, when that block permits it.
  `camaleon_editor` makes a `script` element a block. With the rule of a `div` element, a save then
  stored the marker in the text of the script.
- A plugin can also change the child rules while the second set applies. Examples are a paste
  listener, a `PreProcess` listener and a node filter. The change then went into the second
  set, and the rules of TinyMCE lost it when that set ended (probe). The maintainer decided on
  2026-12-15 that such a call keeps its change.
- So the setup wraps `addValidChildren` and `addCustomElements` of the schema. Such a call
  runs against the rules of TinyMCE, and the setup makes the two sets again after it. A first
  try copied the changed rules from the second set. It also copied rules that the plugin did
  not add (probe).
- The `setValidElements` method of the schema removes each rule and puts the child rules of TinyMCE
  back. After such a call, the editor of a trusted role removed a custom element again (probe). So
  the setup wraps that method too, and adds its own rules again after the call.
- The second set applies while the editor reads content, writes content or inserts at the caret.
  For this, the setup wraps `editor.parser.parse` and `editor.serializer.serialize` of that
  editor. At other times the rules of TinyMCE apply, so the commands of the editor do not change.
- The paste plugin parses each paste with a parser of its own, after the paste listeners
  (Context). With the rules of TinyMCE, that parser removed such an element from a paste
  (probe). So the paste listener of Camaleon starts the second set, and the insert of the paste
  ends it. A timer ends it when a later listener cancels the paste.
- A later paste listener can run another command before that insert. In the first version, each
  command ended the second set, and the paste then lost such an element (probe). Now that
  command gets the rules of TinyMCE, and the second set applies again after its `ExecCommand`
  event. After a command with no such event, the paste gets the rules of TinyMCE.
- A later paste listener can call `getContent`, and a listener of that save can insert a paste.
  That insert ended the second set for the paste, and the end of the save then started that set
  again. The rules of TinyMCE did not come back (probe).
- So the setup keeps a list with one entry for each open paste, save, parse and command. The last
  entry gives the rules that apply. The end of a paste, or of a save, removes only its own entry
  from the list.
- TinyMCE joins a pasted list with the list of the caret, and takes only the `li` elements of
  the pasted list. With the second set, a pasted list kept a child that is no `li` element.
  TinyMCE then lost that child, or stopped with an error and split the list item (probe). So
  for a paste into a list item, a `ul` and an `ol` element keep the rules of TinyMCE in that
  parse. Those rules move most such children out of the pasted list, for example a `span` element.
- A paste of a list into a list item can still lose a child of that list that is no `li` element (a limit).
  Examples are a text directly in the list, a `style` element, and an `img` or `hr` element after the last
  `li` element. The `master` branch loses them too (probe).
- A browser moves a block out of a `p` element, and each child out of a part of a table. With
  such a pair in the second set, the browser made copies of the elements around the block
  (probe).
- A `select` element takes the second set. Chrome 158 keeps a block in a `select` element, also
  in a `p` element (probe). The first version kept the rules of TinyMCE for a `select` element.
  The editor then removed that element, or made copies of it around the block (probe). The
  maintainer decided on 2026-12-07 that the second set applies there.

A `p` element that holds a block:

- TinyMCE puts a `p` element around an inline element at the top level, also when that element
  holds a block. A browser then ends the `p` element before the block.
- So a node filter makes a `div` element of a `p` element that holds a block in an inline
  element. It gives that `div` element a `data-cama-block` attribute with the mark of the editor.
- At a save, a `div` element with that mark and no other attribute goes when each of its children
  holds a block. The content then is as it was stored. Else the `div` element stays, with no mark.
- Each editor removes the attribute at a save, because a copy can bring it to another editor.
- With a `PastePostProcess` listener, the paste plugin puts a paste into a document of its own before
  the insert. The browser moved the block out of the `p` element there, and the paste lost the
  element around the block (probe). So for such a paste, the paste listener of Camaleon makes the
  `div` element in the markup. It reads the markup with the child rules of that paste.
- A plugin can add a child rule such as `+p[article]`. For a role that is not trusted, the document then
  got an empty `p` element before and after the block (probe). So the parser of that editor makes the
  same `div` element. It removes a `p` element that has no attribute and holds only blocks.
- TinyMCE puts an `li` element with no list around it into a new `ul` element, after it split each `p`
  element at its blocks. So the `p` element still holds that list, and the document got the same empty
  `p` elements (probe). The parser of that editor splits the `p` element there, as TinyMCE does for
  each other list.
- Such a `p` element can hold nothing but the list. With an attribute, it then stays before the list, with
  no content, as a browser reads it. The first version removed it with its attributes (probe).
- An inline element can stand between the two, such as a link around the `li` element. That `p` element
  stays, and the browser copies the link into the list item. The first version removed the `p` element,
  and a save then lost the link (probe).
- A `p` element of the content that holds such a block gets the same change. With an attribute,
  it thus becomes a `div` element with that attribute.
- In a browser, a `button`, `select` or `object` element keeps its block in a `p` element. A `p`
  element with a block only in such an element stays.
- An `svg` or `math` element keeps a block only in a part that holds HTML, such as a
  `foreignObject` element. A browser moves each other block out of that element, and then ends
  the `p` element around it. The document then got an empty `p` element, and the first save added
  a `br` element for it (probe). So the `p` element around such an element becomes a `div`
  element too.
- At the next read, inline elements side by side get one `p` element from TinyMCE. So at a save, such a
  run keeps its `div` element when each of its elements keeps its blocks. Without that rule, the second
  save stored a `p` element around an `svg` element (probe).
- A save writes an empty paragraph as a `br` element. At the next read, that `br` element is in such a
  run. It keeps no `div` element, and a save writes it as before. Without that rule, the second save
  stored a `div` element around it and the inline element after it (probe).
- TinyMCE removes a `br` element at the end of such a run at the next read. So a run that ends with a
  `br` element keeps its `div` element. So does a run before an empty paragraph, which a save writes as a
  `br` element. Without that rule, each save stored one empty line less (probe).

The end of an open element:

- A browser ends an open heading at a heading end tag of each level. TinyMCE ends an element
  only at an end tag with its own name. So `<h3>Title</h4>` kept each later block in the
  heading, where the rules of TinyMCE moved it out before (probe). The function that puts the
  names in gives such an end tag the name of the open heading.
- A browser ignores such an end tag when a table cell, a `caption` element or a `template`
  element is open in the heading. So the function leaves that end tag as it is (probe).
- Each start tag with a `/` before its end keeps its element open. So thousands of them made
  thousands of nested elements, and TinyMCE stopped with an error (probe). Chrome keeps 512
  open elements at most. Past that number, such a tag keeps the rule of TinyMCE, for each role.
- The count for that number follows the open elements as TinyMCE keeps them. A start tag of
  some elements ends an open element of the same name, such as a second `p` start tag. With no
  such rule, 600 `p` elements with no end tag reached the limit (probe).
- An end tag with no open element of its name ends nothing. A count of each open name tells
  that with no search of the list. With that search, 40,000 such end tags took 42 seconds
  (probe).

An insert at the caret:

- TinyMCE parses the markup of an insert. When the caret element cannot hold it, TinyMCE parses
  the top block of the caret again, with the markup in it. That parse reads each element of the
  top block, so the second set applies to the two.
- An insert of a block must still split the inline elements around the caret. So the names of
  those elements keep the rules of TinyMCE for the time of the insert. The names end at the first
  element around the caret that is a block or holds a block.
- A heading, a `pre` element and a `summary` element take text and no block in the rules of
  TinyMCE. A `caption` element takes no `table` element. With the second set, an insert of a
  paragraph into the text of a heading put the paragraph into the heading (probe).
- So the first block around the caret keeps the rules of TinyMCE too, when it holds no block.
  This applies to a block in which those rules permit text, and not each block of the second
  set.
- A block in an inline element must not go into a `p` element. For a caret in a `p` element, the
  setup tells TinyMCE that the caret element cannot hold such an insert. TinyMCE then parses the
  top block again, and the node filter makes a `div` element of the `p` element.
- In an insert, only a `p` element that held no content before the insert gets the mark.
- After an insert, TinyMCE empties the block of the caret when `editor.dom.isEmpty` finds no
  content there. The last block of an insert thus lost an element with an attribute and no
  content (probe). For the time of an insert, a wrapper of that method finds content in a block
  that holds an element with an attribute.
- A `template` element keeps its children in a fragment of its own. So that wrapper also finds
  content in a block that holds a `template` element with content (probe).
- TinyMCE marks each element of an insert with a `data-mce-fragment` attribute, and takes the
  marks off the document after the insert. It does not read the content of a `template`
  element there, and a save stored those marks (probe). So the editor takes them off.
- The time of an insert is from the `BeforeExecCommand` event of `mceInsertContent` to its
  `ExecCommand` event. A timer ends it when the command stops with an error.
- A listener of an insert can start another insert, so each insert has a time of its own. In
  the first version, the inner insert ended the time of the outer insert (probe).
- The names that keep the rules of TinyMCE come from the parse that TinyMCE makes for the
  insert, which has a `context` argument. A listener of the `BeforeSetContent` event can call
  the parser before that parse, and before TinyMCE removes the selected content.
  `camaleon_editor` has such a listener. The names then came from the selection as it was
  before that removal, and a block went into an inline element (probe).
- TinyMCE puts a marker after the markup of an insert. It moves the marker into the last block
  when a `span` element is a valid child there. A document reads the content of a `noscript`
  element as text, so the marker stayed in that text, and a save stored it (probe). So a
  `span` element is no valid child of a `noscript` element, for each role.

A media element in an `svg` or `math` element:

- The media plugin shows a `video`, `audio`, `iframe` or `object` element as a placeholder: an
  `img` element, or a `span` element for an `iframe` element. A browser moves such a
  placeholder out of an `svg` or `math` element, so the editor moved the media element out
  (probe).
- There, a browser reads the element as an SVG or a MathML element, which is no media element.
  The maintainer decided on 2026-12-12 that the editor of a trusted role keeps it in its place.
- So a node filter that another script adds to the parser for one of those four names does not
  get such an element. The setup wraps the filters that the parser has, and the
  `addNodeFilter` method of `editor.parser`.
- A part of an `svg` or `math` element can hold HTML, such as a `foreignObject` element. A media
  element there keeps its placeholder (probe).
- Alternative: a stated exception of the requirement.

A list directly in a list:

- The settings of Camaleon give each editor `fix_list_elements: true`. TinyMCE then moves a `ul`
  or `ol` element that is directly in a `ul` or `ol` element into the `li` element before it.
  A browser keeps such a list in its place (probe).
- The maintainer decided on 2026-12-12 that the editor of a trusted role keeps it there. So the
  setup turns the setting off for that editor, unless the page gives the setting.
- TinyMCE joins a pasted list with the list of the caret, and reads only the `li` elements of
  the pasted list. With the setting off, such a paste lost the inner list, or stopped with an
  error (probe).
- So a node filter of the parser makes the repair of TinyMCE for the markup of a paste into a
  list item. TinyMCE parses that markup with the element of the caret as its context.
- Alternative: a stated exception of the requirement. The maintainer refused it on 2026-12-12.

The line feeds of the serializer:

- The serializer of TinyMCE writes a line feed before and after each element of its indent
  lists, such as a `div` element. The parser of TinyMCE reads each line feed in a `pre` or
  `code` element as content. So each save added line feeds to a `pre` or `code` element that
  holds a block. A browser shows them as lines in a `pre` element (probe).
- The maintainer decided on 2026-12-12 that the editor adds no line feed there.
- A node filter of the serializer finds each element of those lists in a `pre` or `code`
  element. For each one, it adds two `wbr` elements with the mark of the editor. One goes
  before the element and one after it. Each line feed of the serializer is then beside such a
  `wbr` element. The wrapper of the serializer removes each of those `wbr` elements with the
  line feed beside it.
- The `wbr` elements stand directly beside the tags of their element, so a line feed of the
  author stays. The filter that removes a `div` element with the `data-cama-block` mark also
  removes the two `wbr` elements beside it.
- A result as a tree has no line feed of the serializer, and gets no such `wbr` element.
- The indent lists also hold `title` and `style`. In an `svg` element, a save thus added a line
  feed before and after such an element. A second save made a space of the first line feed
  (probe). The maintainer decided on 2026-12-14 that the editor adds no white space in an
  `svg` or `math` element. So the node filter also runs for those two elements.
- The parser of TinyMCE removes the white space directly before a block, also in a `pre`
  element, and has no setting for it. A blank line before a block then went from the page
  (probe). The maintainer decided on 2026-12-12 that this white space stays in a `pre` or
  `code` element.
- So the function that puts the names in also adds a comment with the mark of the editor. The
  comment goes between that white space and the start tag of the block. The parser then finds
  no white space directly before the block. The copy for the serializer gets the same comment.
  The editor removes each such comment from the tree and from the markup of each result.
- A comment is valid in each element, and TinyMCE puts no paragraph around a comment at the
  top level. So a comment in a wrong place changes no structure.
- The function counts the `pre` and `code` tags in the text, and TinyMCE can read broken
  markup in another way. So the tree of TinyMCE decides where a comment is correct. The editor
  removes a comment with no `pre` or `code` element around it, and the white space before that
  comment. Outside a `pre` or `code` element, the rule of TinyMCE stays.
- TinyMCE ignores an end tag with no open element of its name. So white space before such a
  tag is directly before the next tag for the parser, and the comment goes there too (probe).
- The paste listener of Camaleon puts the same comments into the markup that the paste plugin
  parses. The paste filter gets those comments too, and shows none of them as an item.
- A plugin can put a paste into the document with no parse. The table plugin does so for a
  table that goes into a table cell. The texts and the comments then stayed in the document
  (probe). So the insert of a paste gets its markup without them, and the parse function
  writes them again.
- TinyMCE can read a start tag as text, and a name of the author can hold a `<`. In the first version,
  such a text got the name as it is, and that name then made a tag of its own. The parse function read
  the next start tag in another way. TinyMCE then made an `onerror` attribute of a name that is no
  handler for a browser, and no dialog box opened (probe).
- So the listener gives both forms of the markup to the function that puts the names in. The insert of a
  paste gets the names of the author only when the two results are the same. Else the names of the
  editor stay in the markup, and the parse function puts the names of the author back in its tree.
- The parser of TinyMCE has one state for the white space of a `pre` element and of the other
  white-space elements of its schema. A `code` element is one of them. The end tag of each
  white-space element sets that state off, also inside another white-space element. After an
  inner `code`, `pre` or `script` element, the parser thus made one space of each group of
  white space in the outer element (probe). The parser also removed the indent of the first
  line and the last line feed of the outer element.
- The maintainer decided on 2026-12-12 that the white space of the outer element stays for a
  trusted role. That state of the parser has no setting. Without `code` in the
  `whitespace_elements` setting, a `code` element outside a `pre` element lost its white space,
  for each role (probe).
- So the function that puts the names in finds each outer white-space element that holds an
  inner one. In such an outer element, the function writes each group of white space of the
  text as a text with the mark of the editor. That text holds one letter for each character
  of the group, and the parser finds no white space in it. The copy for the serializer gets
  the same texts. The editor puts the white space back in the tree and in the markup of each
  result.
- The function counts the tags in the text, and TinyMCE can read broken markup in another way.
  So the tree of TinyMCE decides if a text with the mark is correct. When such a text is in no
  white-space element, the editor parses the markup again without the texts with the mark.
- The counts follow the open elements as TinyMCE keeps them. An end tag with no open element
  of its name changes no count, and an end tag ends each open element in its element. So a
  `code` element with no end tag ends with its `pre` element (probe).
- A character reference can give a white-space character, such as `&#10;`. The parser reads it
  as that character, so a group of white space in markup holds those references too (probe).
- A numeric reference with no `;` can stand directly before such a group. The parser read the
  first letters of the text of the editor as a part of that reference. The rest of that text
  stayed in the content (probe). So each such text starts with `_`, which ends the reference. The
  first version put a `;` before the text. That did not help after `&#` or `&#x` with no digit (probe).
- The second version started each such text with `-`. After `<!-`, that text then made the start of a
  comment (probe). So each such text now also ends with `_`.
- The paste filter gets the texts with the mark and the comments of the editor. The filter
  shows each other comment as an item, and no comment of the editor. So a paste without its
  items keeps each white space that the texts and the comments keep (probe).
- Alternative: a wrapper element of the editor after each inner element. In a part of a table,
  TinyMCE moves such an element out, with the cells after it.
- TinyMCE parses an insert at a caret in a `pre` element with no `pre` element around it
  (probe). D12 has the rules for the white space of such an insert.
- Alternative: the rules of TinyMCE for a `pre` and a `code` element. The editor then moved the
  block out of the element.
- Alternative: no indent for the editor of a trusted role. The editor then wrote all its content
  on one line.

The format commands:

- TinyMCE cannot take a format off a format element that holds a block, when the selection ends
  at the end of that block. Examples are a `strong`, an `em` or a `code` element, and a bold
  `span` element, around a `p` element.
- The command then stopped with an error. Before the error, it cut the paragraph and removed the
  element, and an undo did not put them back (probe). The Clear formatting command did the same.
- So the `remove` and `toggle` methods of the formatter put back the content and the selection
  when they stop with an error. The command then changes nothing, and the console shows the
  error. The maintainer decided this on 2026-12-08.
- For such an error, the author got no message. The maintainer decided on 2026-12-13 that the
  editor shows a message. The message is a notification of TinyMCE with a string of the
  JavaScript locale files (D7). A second error shows no second notification while the first
  one is open.
- The content before the command is a copy in a document with no window. Such a copy loads no
  image and runs no handler. In the probe, only those two methods stopped with an error.
- TinyMCE fires the `NodeChange` event in those methods after the format is done. An error after
  the start of that event comes from a listener of a plugin or a page, and not from the format.
  The methods then keep the content, and the error goes to the caller, as before this change
  (probe).
- A script can give the editor a selection that starts outside the body, for example at the
  `html` element. The methods read the place of a node in the body only for a node of the body
  (probe).
- An error of a call that changed no content goes to the caller, as before this change. An
  example is a format name that the editor does not know. The first version hid that error
  (probe).
- The methods put back only the top-level blocks that differ from the copy. The first version
  put back each block. Each element of the content then got a new node, and the frame of a
  media preview loaded again (probe).
- The methods read the child nodes of an element with the method of the class. A form control
  with the name `childNodes` stood for that property of its form (probe).

Alternative: the rules of TinyMCE for a format element around a block. A bold `span` element and
an `a` element still failed, and the editor removed such a format element again.

Alternative: a stated limit with no guard. The author then lost the paragraph.

Alternative: the second set at all times. An insert of a `div` element into bold text then put
the block into the `strong` element (probe).

Alternative: no `div` element around an inline element at the top level. TinyMCE then put a `p`
element around that element in its document, after a change of the selection (probe).

Alternative: a stated limit of the requirement. The maintainer refused it on 2026-12-07.

Real keys in Chrome gave these results (probe). The Enter key, a letter, the Backspace key and
the Delete key in the block of such an element keep the element. An undo gives the markup as it
was.

### D11: A text editor keeps a line feed at the start of a pre element

- A browser ignores one line feed directly after the start tag of a `pre` or `textarea`
  element. The serializer of TinyMCE writes the text of such an element as the
  document holds it. So a load and a save removed one line feed from the start of that text
  (probe). That loss applied to each role, and also to plain text.
- The maintainer decided on 2026-12-12 that this line feed stays. A node filter of the
  serializer now writes one more line feed before a first text that starts with a line feed.
  The cause is a rule of a browser, so the filter applies to the editor of each role.
- One line feed that the author wrote directly after the start tag is not in the document of
  the editor, because a browser ignores it. A browser shows the element in the same way with
  that line feed and without it. Before, that line feed went at a save.
- The maintainer decided on 2026-12-13 that the editor of a trusted role keeps that line feed.
  On the same day, the maintainer decided that the editor of each other role keeps that line
  feed too.
- The parser of each editor gives a `pre` element with that line feed a `data-cama-lf`
  attribute with the mark of the editor. The serializer then writes one line feed at the start
  of that element, and removes the mark (D19).
- The line feed can come as a carriage return, with or without a line feed after it. In a `pre`
  element that holds a white-space element, the parser reads a text of the editor in the place
  of that white space. That text has one letter for each character: `n` for a line feed and
  `r` for a carriage return. The test of each role accepts the two letters (probe).
- TinyMCE removes an element with no content of some kinds, such as a `b` element. A line feed
  after such an element at the start of a `pre` element is then the first text of the tree. The
  document lost that line feed, which is content (probe). The maintainer decided on 2026-12-15
  that the editor keeps it.
- The parse function marks each `pre` start tag that another tag follows directly. For this, it adds
  an attribute whose name is `data-cama-first-` and the random value of the editor. For such an
  element, a first text with a line feed gets one more line feed, which the browser ignores. The
  parser filter removes the attribute.
- The paste plugin parses a paste before the parse function, and removes the same elements. The paste
  filter also removes an item there, such as a comment. So the paste listener of Camaleon first writes a
  text of D12 in the place of such a line feed, with the letter `f`. The insert of the paste makes a line
  feed of that text, and writes the one that a browser ignores before it (probe).
- The first version parsed such a paste one more time and wrote it again. It did not see the items of the
  filter. Beside a `code` element in the `pre` element, the paste still lost the line feed (probe).
- A format command can give a marked `pre` element another name, such as `p`. So each editor
  removes the mark from each element, and not only from a `pre` element.
- A browser keeps the line feed after the start tag of an SVG or a MathML element with the
  name `textarea`. So the serializer adds no line feed to such an element.
- The editor of another role removes an `svg` element and keeps a `textarea` element in it. With a
  `PastePostProcess` listener, the paste plugin puts a paste into a document of its own. There,
  that `textarea` element is an HTML element, and lost a line feed (probe). So the paste listener
  reads the content of an `svg` or `math` element as HTML when the schema has no rule for that
  element.
- TinyMCE keeps each undo level as the markup of its document, and a browser reads that markup
  again at an undo. So an undo removed one line feed from an empty first line (probe). The
  markup of a level now gets one more line feed after such a start tag.
- The first version changed each stored level. TinyMCE compares a stored level with the markup
  of its document. So a key that changes nothing then fired `change` and turned the Undo
  button on (probe). The maintainer decided on 2026-12-15 that a stored level stays as TinyMCE
  made it. The level gets the line feed when TinyMCE writes it into the document. That is at an
  undo, at a redo and in the `extra` call of the undo manager.
- TinyMCE keeps content with an `iframe` element as fragments, and writes them with no event.
  So those fragments still get the line feed when TinyMCE stores them. Content with an `iframe`
  element and such a `pre` element thus keeps that `change` event (a stated limit).
- At a reset of the form, TinyMCE writes its `startContent` property into the document in the same way.
  The Cancel command of the `save` plugin gives that property to the parser of the editor. So the
  property gets the line feed at the start of the editor (probe).
- The rule does not name the `listing` element. TinyMCE removes that element for a role that is
  not trusted, and makes one space of its white space for a trusted role (probe).
- A page or a plugin can have a `PastePostProcess` listener. The paste plugin then puts a paste
  into a document of its own, and reads the markup back. Such a paste lost one line feed at the
  start of a `pre` element (probe). That line feed was an empty first line, or the one line
  feed that a browser ignores.
- The maintainer decided on 2026-12-13 that a paste through that document keeps a line feed at
  the start of a `pre` element. The paste listener of Camaleon writes one more line feed in
  the text of the paste. That line feed goes directly after each start tag of a `pre` or
  `textarea` element that a line feed follows. The markup that the paste plugin
  reads back then holds the line feeds of the paste.
- The paste listener adds that line feed only when a page or a plugin has a `PastePostProcess`
  listener. Without such a listener, a paste does not go through the document of the paste
  plugin.
- Before, a listener of Camaleon for the `PastePostProcess` event wrote one more line feed in
  the document of the paste plugin. That document did not hold the one line feed that a
  browser ignores, so the listener of Camaleon kept only an empty first line.
- Alternative: a line feed after the start tag of each `pre` element. That changes the markup
  of each `pre` element at its first save.

### D12: A paste of plain text into a pre element goes in as text

- The paste plugin writes a paste of plain text as markup: a `br` element for each line feed and
  a block for each empty line. TinyMCE then parses that markup two times, and removes the
  indent of each line. With an empty line in the text, TinyMCE also split the `pre` element
  (probe).
- The maintainer decided on 2026-12-12 that plain text pasted into a `pre` element keeps its
  lines and indents as text, for each role.
- The paste plugin gives no sign of a paste of plain text. So the paste listener of Camaleon
  reads the form that the plugin gives a paste of plain text. That form is text, `br` elements
  and the blocks of `forced_root_block`, with no other tag. The plugin writes each `<` of the
  text as a character reference, so that form holds no markup of the author.
- The paste listener cancels a paste of that form. The listener puts the text into the
  document with `editor.selection.setContent` in the `raw` format, in one undo level. No
  parser reads that text.
- The paste goes in as text only when the selection is in one `pre` element that the author
  can edit. A paste that TinyMCE marks as internal is no paste of plain text.
- The `smart_paste` setting of the paste plugin does not apply to a paste of plain text into a
  `pre` element. A URL in the pasted text stays text.
- TinyMCE parses markup that goes in at the caret two times, and the second time with no
  element around it. The paste plugin also parses a paste with a parser of its own, after the
  paste listeners. So markup that went into a `pre` element got one space for each group of
  white space (probe). Lines of pasted code became one line.
- The maintainer decided on 2026-12-13 that markup that goes into a `pre` element keeps its
  white space when it holds no block element. In markup with a block element, the white space
  between two blocks is often no content. So markup with a block element gets no text in the
  place of its white space.
- TinyMCE cannot put a block element into a `pre` element. For such an insert, TinyMCE parses
  the top block of the caret again. TinyMCE then splits the `pre` element and puts the blocks
  between the two parts (probe). Code that is copied from an editor has a `div` element for
  each line. So such a paste left the `pre` element, and lost its indents at a save.
- The maintainer decided on 2026-12-13 that a paste with a block element goes into the `pre`
  element as lines. The first decision of 2026-12-13 was for `div` and `p` elements only. The
  inline elements of the paste stay.
- The paste listener removes the tags of the blocks from the text of the paste. A line starts
  at each tag of a block. A `p` element also gets an empty line before it and after it, as in
  the text that the paste plugin makes of plain markup. A `br` element is a line feed.
- The cells of a table row are one line, with a tab character between two cells. An `li`
  element is one line, with no list mark.
- In a `pre` element of the paste, each white-space character is content. A browser ignores
  one line feed directly after the start tag of a `pre` element, so that line feed goes.
- A `code` element in a `pre` element of the paste is only a wrapper of the lines, so its tags
  go. D15 keeps the white space after a `code` element in a `pre` element for a role that is
  not trusted.
- White space between the tags of two blocks is formatting of the markup, so it goes. White
  space with a line feed directly after or before such a tag goes too. Each other white space
  stays, such as the indent of a line.
- The paste filter reads the lines, which do not hold the tags of the blocks. So a second call
  of the filter reads the paste as it came, and gives the items for the dialog box. The keep
  button inserts the paste as it came, with the rule of TinyMCE (D2).
- An insert of a block by a command keeps the rule of TinyMCE. A menu item of Camaleon inserts
  a `p` element as a new block.
- The parse function of each editor writes each group of white space of the text as a text
  with the mark of the editor. That function puts the white space back in the tree. The text
  between two tags is the text that the parser of TinyMCE reads there. The paste listener and
  the paste filter write the same texts, so the parser of the paste plugin keeps that white
  space too.
- A text with that mark starts with `_cama-in-`. A `_cama-in-` text is another text than the
  `_cama-ws-` text of D10, because the parse function of each role puts a `_cama-in-` text back.

### D13: A change of a list puts each child of the list in a list item

The list plugin of TinyMCE reads each child of a `ul` or `ol` element as a list item. It gave
the name `li` to a child element with another name (probe). The editor of a trusted role keeps
an inline element directly in a list (D10). So a list command on
`<ul class="nav"><a href="/x">one</a></ul>` made `<li href="/x">one</li>`, and the link went. At
a text or a comment directly in a list, the plugin stopped most list commands with an error, for
each role (probe).

**Decision** (the maintainer, 2026-12-14): the editor puts each such child into an `li` element
before the plugin reads the list, for each role.

- The listeners are the first ones of the `BeforeExecCommand` event and of the `keydown` event.
  The commands are Indent, Outdent, RemoveList and the three commands that make a list.
- The keys are Tab, Enter, Backspace and Delete. The plugin has a listener for three of them,
  and TinyMCE splits the list at the Enter key (probe).
- A block gets an `li` element of its own. Inline nodes that follow one another share one, as
  they share one line of a page.
- An `li` element that shows nothing gives its nodes to the nearest `li` element of the list.
  That is the one before it, else the one after it. Such nodes are a comment, white space, and
  a `script`, `style` or `template` element. A list between the two elements does not end that
  search. In a list with no other `li` element, the new `li` element stays (probe).
- A `template` element between two list items can hold the items of a script of the page, such
  as an Alpine `x-for` list. At the Enter, Backspace and Delete keys, TinyMCE leaves that
  element in its place (probe). The maintainer decided on 2026-12-15 that the editor leaves it
  there too.
- The Backspace and the Delete key can join a paragraph with the last item of the list before it. A browser
  removes what stands between the two, such as a `template` element at the end of that list (probe). So the
  editor reads the `template` elements before a delete of no text, and puts a removed one back beside its
  neighbour. When the join removes the list, the element goes with it (a limit). A comment at that place
  goes, as before.
- Some keys of macOS and of a touch screen delete with another key code. So the editor also reads the
  `template` elements at the `beforeinput` event of a browser (probe).
- TinyMCE can move the caret after a key, a mouse click or a change of the focus. From the start of a text, it
  goes into the node before that text. Examples are a comment, a processing instruction, and a `template` or
  `style` element. The next insert then stopped with an error, or broke the element (probe). So the editor
  leaves such a caret in its place.
- At the Tab key and at most list commands, the list plugin deletes the content of such a
  `template` element (probe). A command that only changes the type of the list keeps it. At that key
  and at each list command, the element still goes into the `li` element before it.
- At the Backspace key at the start of a list, the plugin makes a paragraph of the first item. It then
  reads each child of the list as an item, and deletes the content of a `template` element (probe).
  So there the element goes into the `li` element beside it too.
- For TinyMCE, a list or an item that holds only a `template` element is empty. The Backspace or the
  Delete key can join the last item of an inner list with the item around it. The plugin then
  removed the inner list with the `template` element (probe).
- So each `template` element in a list gets a `data-mce-bookmark` attribute with the mark of the editor.
  For TinyMCE, an element with that attribute is content. A save removes the mark, as each other mark of
  the editor.
- The element gets the mark when content goes into the document, and at the end of a list command. With a
  mark only at the next key, that key added an undo level that changes nothing (probe).
- The first version gave the name to the `addTempAttr` method of TinyMCE. That method also removed an
  attribute and a text of the author with that name (probe).
- A list can start with a text or a block that is no list item. The caret is at the start of an item only
  after the editor put that child into an `li` element. So the editor tests the place of the caret after
  that change (probe).
- That change leaves a `template` element in its place, and can move a comment past it. When the element
  then goes into an `li` element too, the editor puts it back beside its neighbours (probe).
- The plugin reads an item only to the first list in it, and drops what stands after that list
  (probe). So a node that goes into an `li` element stands before the first list in it.
- The lists are those that the selection touches, each with its outer list and its inner lists.
  The plugin reads the whole outer list for a command (probe).
- The move of a node resets a range that ends in it, so the editor sets the selection again. An
  undo level before the change keeps the list as written.
- A `form` element gives each control as a property under the name of the control, also under
  a name such as `parentNode`. So this code reads the tree with the getters of the `Node`
  class. With the property, the walk to the parents of a list did not end (probe).
- A `ul` or `ol` element directly in a list stays, because the plugin reads it as a list in a
  list. A `dl` element stays as written too: the plugin keeps each child of it (probe).

Two options lost. A refusal of the command, with a message, leaves the author with no list
command for such a list. The rule of TinyMCE for a child of a list contradicts D10.

### D14: The editor of a trusted role keeps the white space beside an element that shows nothing

The parser of TinyMCE reads a `script`, `style`, `title`, `meta` or `param` element as a block.
So it removed the white space before and after such an element (probe). The serializer writes a
line feed before and after a `script`, `style` or `title` element. Between two words, the two
rules hid each other: a space that the author wrote came back as a line feed. Where the author
wrote no space, a page showed one. A `meta` element between two words lost its spaces (probe).

**Decision** (the maintainer, 2026-12-14): the editor of a trusted role keeps that white space
and adds no line feed there.

- The function that puts the names in adds the comment of D10 between such an element and
  white space that is content. The parser then finds no white space directly beside the
  element. The copy for the serializer gets the same comment.
- White space is content when a text or the tag of an inline element stands at its other side.
  White space between such an element and a block is formatting, and goes as before.
- The markup of an insert or a paste can start or end with such an element. So the function also reads if
  a text or an image stands beside the caret on its line. Without that rule, the space went (probe).
- At the end of a paste, TinyMCE makes a non-breaking space of the last space. With another space in the
  same gap, or directly before the caret, a page showed two spaces (probe). So the last one goes then. In an
  element such as `code`, it stays as a non-breaking space, because that element keeps each space.
- For an insert, TinyMCE makes that character before the editor reads the markup, so a page still shows two
  spaces (a limit). The same applies to a paste that the author keeps in the dialog box. It also applies
  to a paste with only a `param` element, or only an element that TinyMCE removes, between two spaces.
- TinyMCE moves a loose text out of a `table` element, and a comment of D10 can then stand between two blocks.
  The serializer wrote a line feed at each side of it (probe). So the filter for the line feeds puts its
  mark beside such a comment too.
- TinyMCE removes an element of some kinds with no attribute and no content, such as `<b></b>`. It also
  ignores an end tag with no start tag. The function reads through the two. Without that rule, the space
  beside them went (probe). It does not read through two such elements, one in the other (a limit).
- White space can be a character reference such as `&#32;`. The first version read only the characters,
  and that space went (probe). The pattern now reads a run of characters in one step. One step for each
  character stopped with an error at ten million spaces. Three million references in one run still stop it
  (probe, a limit).
- A `br` element ends a line, and a page shows no white space there. With that element read as content,
  the second save of two `script` elements before a `br` element stored one more empty line (probe).
- The function that removes the comments from the tree keeps the white space before such an
  element. It still removes the white space before a comment of D10 that stands before another
  element, with no `pre` or `code` element around it.
- TinyMCE can read the markup after an instruction such as `<?php ?>` into that instruction. So the same
  function also removes the comments of D10 from the text of an instruction (probe).
- A text or an inline element can stand at a side of a `script`, `style` or `title` element.
  A serializer filter puts the `wbr` mark of D10 at that side. The line feed of the serializer
  goes with the mark. Beside a block, the line feed stays, so stored content keeps its lines.
- TinyMCE removes a last `br` element with no attribute after that filter. So the filter reads such an
  element as the end of its block. Else the second save stored one more line feed (probe).
- At the next read, TinyMCE keeps a line feed between such an element and a `title` element as a space.
  So the filter writes no line feed there before a text (probe).
- An insert can leave white space alone between two such elements at the end of a line. The next read
  removes it. So the filter reads through it. Else the second save stored one more line feed (probe).
- Each node that the filter reads through keeps the answer. Without that rule, a save of 4,000 `script`
  elements side by side took 4 seconds (probe).
- The parser makes one space of each group of white space, as for each other text.
- A line feed that an earlier save wrote between two words becomes a space. A page showed that
  line feed as a space, so the page does not change.
- Such elements can stand side by side, also with a comment between them. Each test reads
  through them to the text or the element at the other side. With the neighbour read as a
  block, a space went, and two `script` elements between two words got a line feed (probe).
- The answer for one such element serves the next one beside it. The first version read the whole run for
  each element. A save of 2,000 `noscript` elements with a space between them took 7 seconds (probe).
- A `noscript` element is such an element too. TinyMCE reads it as a block, and removed the
  white space beside it (probe).
- The name of the next element can hold a hyphen. The test reads the whole name, so an element
  such as `my-tag` is no block.

Two options lost. The marks alone remove a space that the author wrote. A stated limit leaves a
space on the page that the author did not write.

### D15: The editor of another role keeps the white space of a pre element that holds a code element

The parser of TinyMCE ends its state for white space at the end tag of a white-space element.
So in a `pre` element, each line feed and each indent after an inner `code` element became one
space (probe). That loss came at each read and at each save.

D10 gives the editor of a trusted role a rule for that white space. D12 puts a paste into a
`pre` element as text, for each role. A save then stored text that a role with no trust
pasted after a `code` element on one line. Before D12, the `br` elements of the paste plugin
kept those lines.

**Decision** (the maintainer, 2026-12-14): the editor of each other role keeps that white space
too.

- The parse function writes the `_cama-in-` texts of D12 in each `pre` element that holds a
  white-space element. It puts the white space back in the tree.
- That function counts the tags of the markup, and TinyMCE can read broken markup in another
  way. So the tree decides, as in D10. With such a text outside each white-space element, the
  editor parses the markup again without the texts.
- That function keeps the same list of open elements as the function of D10. So a stray end
  tag and a `code` element with no end tag change no line of a `pre` element (probe).
- The parsers of the paste filter and of the paste plugin make one space of that white space
  too. So the paste listener and the parse of the paste filter write the same texts, also for
  a paste outside a `pre` element (probe).
- The serializer wrapper of that role writes the same texts in its copy of the document. It
  puts the white space back in the result.
- The rule of D11 reads such a text in the place of a line feed at the start of a `pre` element.
- The editor of a trusted role keeps the texts of D10. The function that puts the names in
  writes them, and a role with no trust does not have that function.

One option lost: the stated limit, which stored pasted lines on one line.

### D16: The editor of a trusted role stores no p element around a top-level script element

TinyMCE puts a `p` element around each top-level node that is no block for it, at each change
of the selection. The editor of a trusted role keeps a `script`, `style`, `title`, `meta` or
`param` element at the top level (D9). So a save stored a `p` element around such an element
(probe). TinyMCE also set the selection again with the offsets from before its change. With
two such elements side by side, Select all then stopped with an error (probe).

**Decision** (the maintainer, 2026-12-15): the document of the editor keeps that `p` element,
with a mark, and a save removes it.

- A listener of the `NodeChange` event runs before the listener of TinyMCE. It puts each run
  of such elements into a `p` element with a `data-cama-root` attribute. TinyMCE then finds no
  node to move, so it sets no selection again.
- At a save, a `p` element with the mark and no other attribute goes when it holds only such
  elements. Else only the mark goes, for example after the author typed text into it.
- A `p` element of the author that holds only a `script` element has no mark, and stays.
- With the `forced_root_block` setting off, TinyMCE puts no element there, and the listener puts none
  either. The first version put a `p` element into a line of text, and a save then removed the white
  space beside the `script` element (probe).
- The Enter key copies the mark too. The author wants the new line, so the editor removes the marks of
  D10 and of this decision from each new block (probe). An insert of a horizontal line after a `script`
  element copies the mark into the empty paragraph after the line. After the Enter key there, that
  paragraph loses the mark too.
- Each editor removes the mark at a save, because a copy can bring it there.

Two options lost. The `block_elements` setting makes `dom.isBlock` true for those five
elements, which a plugin can see. A stated limit keeps the `p` element in the stored content.

### D17: A text editor stores no empty paragraph that an insert leaves at the end

An insert of a block at the end of a paragraph splits that paragraph. TinyMCE moves the caret to
the next place for text, and removes the empty second part. With no such place, TinyMCE keeps that
part. Examples are an insert of an `hr` element, and of a list whose items have no text. A save
stored that part as a `<br />` element, or as an empty `p` element with the attributes of the first
part (probe). The `master` branch did the same.

**Decision** (the maintainer asked for this fix on 2026-12-15): the paragraph stays in the document,
and a save does not store it.

- After the insert, the empty paragraph gets a `data-cama-rest` attribute with the mark of the
  editor. At a save, a paragraph with that mark goes when it holds nothing, only white space or
  only one `br` element. Else only the mark goes, for example when the insert put a comment there.
- With an empty paragraph of the author after the block, TinyMCE moves the caret into that paragraph. The
  first version gave it the mark too, and a save removed it with its attributes (probe).
- So for the time of an insert, the editor gives an attribute to some elements. They are the block at the
  caret, the elements around it and the element before it. Each paragraph to which TinyMCE can move the caret
  gets the attribute too. TinyMCE copies that attribute to each part of a split block, and to each new element
  that it makes of an old one. After the insert, the attribute thus tells which elements the author had.
- The second version knew the elements of the author from before the insert. In a container such as a `div`
  element, TinyMCE makes new elements at an insert. That version thus removed the paragraph there (probe).
- The third version counted the elements before and after the caret. At an insert, TinyMCE can remove an
  empty `strong` element, and a browser can remove a `div` element. The count was then wrong (probe). In a
  document with 50,000 paragraphs, the count took 9 seconds (probe).
- The elements get the attribute after the delete of the selected content, and before the insert. At that
  delete, a browser removes an empty `div` element, but not one with an attribute (probe).
- The name of the attribute is `data-cama-insert-` and the random value of the editor. TinyMCE has a list of
  attributes that no save and no undo level holds. The editor adds the name to that list.
- TinyMCE fires no event after an insert that stops with an error. So the editor wraps the `execCommand` method
  of TinyMCE, and removes the attribute there. Else a copy of the document gave it to another editor (probe).
- A comment or a `script` element after the paragraph is no place for the caret. TinyMCE then keeps the empty
  part before it (probe). So the node after that part does not decide.
- An element with `contenteditable="false"` can hold an editable paragraph. After an insert in that paragraph,
  TinyMCE selects the outer element, and the editor does not find the empty part (a limit).
- A non-breaking space is content. The first version read it as white space, and a save removed the
  paragraph that a script inserted as `&nbsp;` after a block (probe).
- TinyMCE makes a non-breaking space of a space at the end of an insert. So after an insert that ends with
  such a space, a paragraph with only that character gets the mark too (probe).
- TinyMCE gives the `id` attribute of a split block to the last part. It drops the attribute when no last
  part stays, for example before another paragraph (probe). A link to the block then had no target. So the
  editor gives the attribute back to the first part, for each block.
- A paste of a list into an `li` element splits that element, and TinyMCE gave the `id` attribute to the two
  parts (probe). Now one part has it.
- After an insert in an empty paragraph, there is no first part. The last part then stays with its `id`
  attribute. A last part with content of the author also keeps the attribute, as before.
- After a command such as Bold, TinyMCE puts an element of its own at the caret. That element is no
  content. The text that the author then types goes into it, and that text is content (probe).
- An empty inline element with no attribute, such as `span`, is also no content, because a browser shows
  nothing for it. TinyMCE removes some other empty elements when it splits the block, such as `small`. When
  the last part is then empty, the editor gives the `id` attribute to the first part (probe).
- The Enter key copies the attributes of a paragraph. The author then wants the empty lines. So at the
  `NewBlock` event, the editor removes the mark from the new paragraph and from the one before it.
- The first version removed the mark from each paragraph. After the Enter key at another place, a
  save then stored the empty line after a horizontal line again (probe).
- When the inserted markup itself ends with an empty `p` element, the paragraph gets no mark. The
  caller of the insert wants that empty line. The text `{$caret}` in that markup tells TinyMCE where to put
  the caret. With other markup after that text, no paragraph gets a mark.
- The paragraph is not in the stored content. So it goes when the author opens the content again, and
  also after a save of the Source code dialog box (probe). The author then uses the menu item "New line
  at the end".

One option lost: no empty paragraph in the document. The author then has no place to type after a
horizontal line at the end of the content.

### D18: The editor of another role keeps the white space beside an element that shows nothing

The parser of TinyMCE reads six elements that show nothing as blocks (D14). It removes the white
space beside a block. The editor of a role that is not trusted also removes most of these elements.
So a paste of `a<script>x()</script> b` gave `ab`, and a read of content with a `style` element did
the same (probe). The `master` branch did so too.

**Decision** (the maintainer asked for this fix on 2026-12-15): one space stays between the two words,
also for a role that is not trusted.

- Before a parse, a text that starts with `_cama-gap-` takes the place of such white space. The
  parser finds no white space in it. After the parse, the editor makes one space of that text.
- White space is content only between two parts of one line that show something. Such a part is a text,
  an element such as `img`, or an inline element with no content that TinyMCE keeps. An example is
  `<i class="icon"></i>`. A `br` element and the tag of a block end a line.
- The test reads through each other part. Examples are a comment, a `script` element and the tag of an
  inline element. The first version read each inline tag as content. The editor then removed an
  element such as `<b></b>`, and a save stored an empty line for the space beside it (probe).
- One function has that test, for the markup and for the copy of the document. With a test for each of
  them, the second save of some content removed a space that the first save kept (probe).
- Between two such parts, one space stays, and each other white space goes. The first version kept each
  white space beside such an element. In nested elements, the first save then stored two or more spaces,
  and the second save one (probe).
- The space stays in the text with the fewest elements around it. At the end of a `button` element, a
  browser draws no space before the next text (probe). So a text in a `button` element comes last, also
  when no other text has fewer elements around it.
- A processing instruction shows something too, because the page can write a text there. TinyMCE writes a
  line feed after it. Before a `noscript` element, that line feed is no white space of a gap. Else the
  second save stored one more space (probe).
- An element such as `svg`, which that editor removes, can hold a `title` element. The test reads each
  element that shows nothing between the two parts, also in an `svg` element. Without that rule, the two
  words beside an icon stood together (probe).
- As in D14, the test also reads if a text or an image stands beside the caret of an insert or a paste.
  For this role, a processing instruction there counts too.
- A `noscript` element is a block for TinyMCE, and TinyMCE keeps it in a `pre` element. So an insert with
  such an element into a `pre` element gets the texts of D12 too (probe).
- A character reference such as `&#32;` gives white space too.
- At the top level, white space alone beside a `noscript` element gets no such text. TinyMCE makes a
  paragraph of it there (probe).
- The paste filter and the paste listener write the same texts. The test of D1 compares the default
  choice with the paste as it came, and both now keep the space. So a paste whose only item is a
  `script` element between two words opens no dialog box for that role.
- That editor keeps a `noscript` element. A `param` element in a table cell also stays in its document
  (probe). So the copy for the serializer gets the same texts beside each element that shows nothing.
- A caret in a `pre` element keeps the rules of D12. In a `pre` or `code` element of the markup,
  each white-space character stays, through the `_cama-in-` text of D12. The same applies to an insert
  at a caret in a `code` element (probe).

### D19: An attribute of the author with the name of an editor mark keeps its value

The editor marks some elements of its document with one of six attributes: `data-cama-block`,
`data-cama-root`, `data-cama-rest`, `data-cama-class`, `data-cama-lf` and `data-mce-bookmark` (D13).
A copy can bring such a mark to another editor, which does not know the mark of the first one. So at
first, each editor removed the five `data-cama-` attributes at a save, whatever their value was. An
attribute that the author wrote, such as `data-cama-block="hero"`, then went too (probe).

**Decision** (the maintainer, 2026-12-15): a save removes only a mark, and the value of the author
stays, for each role.

- The value of a mark is `cama-mark-` and the random value of the editor. So an editor knows the mark
  of each other editor by its start.
- Sometimes the editor must mark an element on which the author wrote the same attribute. The mark
  then holds the value of the author after a colon, and a save writes that value again.
- A value of the author can have the form of a mark, such as `cama-mark-hero`. The editor cannot know
  the difference, so a save removes that value (a limit).
- The attribute that the parse function puts into a `pre` start tag (D11) has the random value in its
  name. So it cannot have the name of an attribute of the author.

Three options lost:

- A save removes each value. An attribute of the author then goes with no message.
- A save removes only the mark of its own editor. A mark that a copy brought then stays in the
  content.
- The save scan refuses these attributes. It then refuses content that an author copied from one
  editor to another.

## Risks / Trade-offs

- The pairs of the second set come from Chrome 158 (D10). Another browser can move an element
  that Chrome keeps. An example by the HTML standard is a `button` element in a `button`
  element.
- A browser with the older rules of the HTML standard ignores the tags of a block in a `select`
  element (D10). Such a browser keeps the text of the block. The probe ran only in Chrome 158.
- A key that joins two blocks can change an element that holds a block (D10). The browser does
  that join when the two blocks have different parents. An example is the Delete key at the end
  of a paragraph before a top-level `a` element. It moved the block out of that element, and the
  `onclick` attribute went (probe). The Backspace key at the start of the paragraph after it put
  the `a` element into the block (probe).
- The browser still changes markup that HTML does not permit (D10). An example is an `a` element
  in an `a` element: the browser makes copies of the outer element (probe).
- An insert of a block into an inline element still nests a copy of that element in the first
  part (D10, probe). An element with the same name that holds a block in the same top block loses
  that block (probe).
- A format command that TinyMCE cannot do on a format element that holds a block changes nothing
  (D10). The author gets a message, and the console shows the error.
- A browser reads a `<` character in a start tag as a part of an attribute name. The editor of a
  trusted role now keeps that attribute, for example `<=""` after `<div class="a"</p>` (D9,
  probe). Before, the parser of TinyMCE ignored the character.
- A paste listener of a plugin that reads attribute names reads the `data-cama-name-` names in
  the editor of a trusted role (D9). No surveyed plugin reads attribute names there.
- An insert of a block into the text of a heading splits that heading (D10). A second heading in
  the same top block that holds a block then loses that block, and goes when it then holds no
  content (probe).

- A `meta` refresh in the content loads another page into the frame of the editor of a trusted
  role (D9). This occurs each time such a role opens the content. A hostile page that a trusted
  role keeps in a paste can thus show its own page in that frame.
- A handler that needs no action of the user runs in the editor of a trusted role. An example is
  the `onerror` attribute of an `img` element whose image does not load (probe). It runs each time
  such a role opens the content, with the session of that role. Before, the editor removed it.
- The editors of plugins and themes with the settings of Camaleon get the rules of D9 for an
  administrator. A plugin that relies on a removal by the editor loses that removal there. Eight
  examples of `camaleon_editor` fail against this change, and four of them are only on the branch of its
  PR #32 (`docs/ai/ecosystem.md`).

- The list of the dialog box is no guarantee (D2). After the keep choice, markup that the list shows
  as text, or does not show, can run in the editor and on the page. The design accepts this risk.
  The default button removes the items, and only a role that is permitted to store such markup
  gets the keep button.
- An author who cannot read the code can still click "Keep them". A hostile page can tell the
  author to do so.
- A hostile page can put many items in a paste, to hide one item in a long list. The list shows
  each item in full and has no limit.
- After the keep choice, a kept handler can run in the editor of the trusted role. That role is
  permitted to store the handler, and it then runs on each page that shows the content.
- A paste with a comment now opens the dialog box, also for a role without the keep button. The
  paste before this change gave no sign.
- TinyMCE pastes markup with only `p`, `div`, `br` and `span` elements as plain text. Such a paste
  loses its comments before the filter, and opens no dialog box.
- The paste plugin filters a paste with a mark of Word before the paste event (D2). Such a paste
  loses its items with no dialog box, also for a trusted role, as before this change.
- The paste filters before the listener of Camaleon run two times for a paste with a dialog box
  (D3). A `paste_preprocess` filter of a page with an effect outside the markup has that effect two
  times.
- A script that calls `mceInsertClipboardContent` and reads the content in the same call reads the
  old content when the dialog box opens (D4).
