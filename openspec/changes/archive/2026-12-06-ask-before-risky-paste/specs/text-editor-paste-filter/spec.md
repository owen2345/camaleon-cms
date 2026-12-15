## MODIFIED Requirements

### Requirement: A text editor does not change a paste with nothing to remove

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. The editor SHALL write the pasted markup again when it removes
something from the paste. It SHALL also write a paste with a `video`, `audio` or `object` element
again, when the editor has the media plugin. It SHALL also write a paste that holds the text
`data-mce-bogus` again. Each other paste SHALL go to the paste plugin as it was. Only what the
editor changes for TinyMCE SHALL differ.

#### Scenario: A paste with nothing to remove

- **WHEN** the author pastes a `p` element with an attribute value without quotes and a `br`
  element
- **THEN** the markup after the filter is the same as the markup before the filter

#### Scenario: A paste with nothing to remove and a character reference with no `;`

- **GIVEN** TinyMCE reads `&amp` before a space in another way than a browser
  (`text-editor-character-references`)
- **WHEN** the author pastes `<p title="Tom &amp Jerry">t</p>`
- **THEN** the markup after the filter holds `&amp;` in the place of `&amp`, and no other change

#### Scenario: A paste with a media element and nothing to remove

- **WHEN** the author pastes a `p` element with an attribute value without quotes, and a `video`
  element
- **THEN** the filter writes the markup again, with quotes around the attribute value

#### Scenario: A paste with the text data-mce-bogus and nothing to remove

- **WHEN** the author pastes a `p` element with an attribute value without quotes, and a `p` element
  with the text `data-mce-bogus`
- **THEN** the filter writes the markup again, with quotes around the attribute value

#### Scenario: A paste with a media element in an editor without the media plugin

- **WHEN** the editor does not have the media plugin
- **AND** the author pastes a `p` element with an attribute value without quotes, and a `video`
  element
- **THEN** the markup after the filter is the same as the markup before the filter

#### Scenario: A paste with nothing to remove in the editor of a trusted role

- **GIVEN** the editor of a trusted role gives the parser of TinyMCE another name for an
  attribute name such as `@click` (`text-editor-trusted-markup`)
- **WHEN** an administrator pastes a `p` element with an `@click` attribute and nothing to remove
- **THEN** a paste listener after the listener of Camaleon reads a `data-cama-name-` name in the
  place of `@click`
- **AND** the content holds the `p` element with the `@click` attribute

## ADDED Requirements

### Requirement: A text editor asks the author before a paste loses an item

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. An item is a part of a paste that this spec removes, and that can run
code or hide markup. When a paste holds an item, the editor SHALL insert nothing and open a dialog
box. A paste with no item, and a paste that an earlier paste filter cancelled, SHALL open no dialog
box. For a role with no keep button, the same SHALL apply when the filter changes nothing that
the editor inserts.

#### Scenario: A paste with an on* attribute that the editor keeps

- **WHEN** the author pastes a `div` element with an `onmouseover` attribute
- **THEN** the dialog box opens
- **AND** the content does not change while the dialog box is open

#### Scenario: A paste with nothing to remove

- **WHEN** the author pastes a `p` element with a `class` attribute
- **THEN** no dialog box opens, and the content holds the `p` element

#### Scenario: A paste with items that the editor of a role with no keep button removes itself

- **GIVEN** a user whose role gets no keep button
- **WHEN** the user pastes an `img` element with an `onerror` attribute, and a `script` element
  outside media content
- **THEN** no dialog box opens
- **AND** the content holds the `img` element without the `onerror` attribute, and no `script`
  element
- **AND** white space beside the `script` element makes no difference

#### Scenario: Such a paste of block elements into a pre element

- **GIVEN** a user whose role gets no keep button, and the caret in a `pre` element
- **WHEN** the user pastes two `div` elements, and one holds an `img` element with an `onerror`
  attribute
- **THEN** no dialog box opens
- **AND** the `pre` element holds the two lines and the `img` element without the `onerror`
  attribute

#### Scenario: The same paste for an administrator

- **WHEN** an administrator pastes an `img` element with an `onerror` attribute
- **THEN** the dialog box opens and shows the `img` item

#### Scenario: A paste with only attributes and helper elements of an editor

- **WHEN** the author pastes a `p` element with a `data-mce-selected` attribute, and a helper
  element with no item
- **THEN** no dialog box opens, and the content holds the `p` element without that attribute

#### Scenario: A drop of dragged markup

- **WHEN** the author drops dragged markup with a `div` element that has an `onclick` attribute
- **THEN** the dialog box opens

#### Scenario: The paste command

- **WHEN** a script runs `mceInsertClipboardContent` with a `div` element that has an `onclick`
  attribute
- **THEN** the dialog box opens, and the command returns before the insert

#### Scenario: A second paste while the dialog box is open

- **WHEN** the dialog box is open, and a script runs `mceInsertClipboardContent` with other markup
- **THEN** the editor does not insert that markup, and no second dialog box opens

#### Scenario: A paste that an earlier paste filter cancelled

- **GIVEN** a `paste_preprocess` filter of the page that cancels each paste
- **WHEN** an administrator pastes a `div` element with an `onclick` attribute
- **THEN** no dialog box opens, and the editor inserts nothing

#### Scenario: An element with very many items

- **WHEN** a role with no keep button pastes an `em` element with 150,000 `on*` attributes
- **THEN** the editor inserts the `em` element with no `on*` attribute, and no error stops the
  paste

#### Scenario: A dialog box that cannot open

- **GIVEN** an editor whose window manager stops with an error when it opens a window
- **WHEN** the author pastes markup with an item, and then pastes markup with no item
- **THEN** the editor inserts the second paste

### Requirement: The dialog box shows each item as plain text

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. The dialog box SHALL show each item that the default choice removes. It
SHALL show an attribute with the start tag of its element and the full value. It SHALL show a
`script` element, a comment and a raw text element with their whole text. It SHALL show each item
as plain text, and SHALL NOT put pasted markup into the admin page.

#### Scenario: A value with a character reference that TinyMCE reads in another way

- **WHEN** an administrator pastes a `div` element with the attribute `onclick="&#97lert(1)"`
- **THEN** the dialog box shows `<div onclick="alert(1)">`, as a browser reads the value
- **AND** after the keep choice, the content holds `onclick="alert(1)"`

#### Scenario: An on* attribute

- **WHEN** the author pastes `<div class="box" onmouseover="track()">text</div>`
- **THEN** the dialog box shows the text `<div onmouseover="track()">`

#### Scenario: Two items of one element

- **WHEN** the author pastes a `div` element with an `onclick` attribute before an `onmouseover`
  attribute
- **THEN** the dialog box shows the `onclick` item before the `onmouseover` item

#### Scenario: An item that holds markup

- **WHEN** the author pastes a `div` element whose `onclick` value holds an `img` tag with an
  `onerror` attribute
- **THEN** the dialog box shows that value as text
- **AND** the admin page gets no `img` element from it, and no pasted handler runs

#### Scenario: Items in media content

- **WHEN** the author pastes a `video` element whose content has a `source` element with an
  `onerror` attribute, and a `script` element
- **THEN** the dialog box shows the `source` item and the `script` item

#### Scenario: An item that the editor removes itself, beside an item that it keeps

- **WHEN** the author pastes a `div` element with an `onclick` attribute, and an `img` element
  with an `onerror` attribute
- **THEN** the dialog box shows both items

#### Scenario: A comment that hides markup

- **WHEN** the author pastes a `div` element with an `onmouseover` attribute after `<!--->`,
  which the editor reads as a comment
- **THEN** the dialog box shows the comment with the markup of that `div` element as its text

#### Scenario: A raw text element with markup, and a helper element with an item

- **GIVEN** a paste with a `style` element whose text holds a `div` tag
- **AND** a helper element that holds a `b` element with an `onclick` attribute
- **WHEN** the author pastes it
- **THEN** the dialog box shows the `style` element with its text, and the helper element with its
  markup

#### Scenario: A data: URL of a use element

- **WHEN** the author pastes a `video` element whose content has a `use` element with a `data:`
  URL
- **THEN** the dialog box shows the `use` element with that URL

### Requirement: The default choice pastes without the items

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. The first button of the dialog box SHALL be the default button. When
the author chooses it, the editor SHALL insert the paste as the other requirements of this spec say,
at the place of the paste. Each scenario of this spec that names no choice takes this choice.

When the filtered paste holds nothing that the editor inserts, the editor SHALL insert nothing,
and a selected text SHALL stay.

#### Scenario: The default button

- **WHEN** the author pastes a `div` element with an `onmouseover` attribute, and clicks the
  first button
- **THEN** the content holds the `div` element without the `onmouseover` attribute, after the
  text where the caret was

#### Scenario: The Enter key

- **WHEN** the dialog box opens, and the author presses the Enter key
- **THEN** the content holds the pasted elements without the items

#### Scenario: A filtered paste that the parser of TinyMCE cannot read

- **GIVEN** a paste of which the filter leaves an `li` element, and then a `ul` element with no
  content
- **WHEN** an administrator chooses the default button
- **THEN** the dialog box closes, and the content holds the `li` element

#### Scenario: One undo step

- **WHEN** the author chooses the default button, and then runs the undo command one time
- **THEN** the content is as it was before the paste

#### Scenario: A paste of which the filter leaves nothing

- **WHEN** the author selects a word, pastes only a `script` element, and chooses the default button
- **THEN** the content is as it was before the paste, with the word

#### Scenario: A paste of which the filter leaves only a meta element

- **GIVEN** a paste with a `script` element after the `meta` element that Chrome puts before
  copied markup
- **WHEN** the author selects a word, pastes, and chooses the default button
- **THEN** the content is as it was before the paste, with the word
- **AND** the content is the same when the filter leaves only white space

### Requirement: A trusted role can keep the paste as it came

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. The page tells the editor when the save scan trusts the role for the
field of the editor. The dialog box SHALL then have a keep button. When the author chooses it, the
editor SHALL insert the paste as the `PastePreProcess` event gave it, as content at the place of the
paste. No later rule of this spec, and no later paste filter of TinyMCE, of the page or of a plugin,
SHALL change it.

#### Scenario: An administrator keeps on* attributes

- **WHEN** an administrator pastes a `div` and an `a` element with `onclick` attributes, and
  chooses the keep button
- **THEN** the content holds both elements with their `onclick` attributes

#### Scenario: An administrator keeps a script in media content

- **WHEN** an administrator pastes a `video` element whose content has a `script` element with
  the text `if (a < b) track("<b>")`, and chooses the keep button
- **THEN** the content holds the `video` element with that `script` element and its text

#### Scenario: A kept paste on a page that turns the filter of the media plugin on

- **GIVEN** a page that gives `media_filter_html: true` to `cama_get_tinymce_settings`
- **WHEN** an administrator keeps a paste with a `video` element whose content holds a `script`
  element
- **THEN** the content holds the `video` element without the `script` tags, as the
  `text-editor-media-content` spec says

#### Scenario: A kept paste on a page that turns the URL filter of TinyMCE on

- **GIVEN** a page that gives `allow_script_urls: false` to `cama_get_tinymce_settings`
- **WHEN** an administrator keeps a paste with an `a` element that has a `javascript:` URL, in
  a `p` element with an `onclick` attribute
- **THEN** the content holds the `onclick` attribute, and the `a` element without the URL

#### Scenario: A kept paste with two attributes of one name

- **GIVEN** the editor removes the later attributes of a paste before the `PastePreProcess` event
- **WHEN** an administrator keeps a paste with a `div` element that has an `onclick` attribute
  and two `title` attributes
- **THEN** the content holds the `div` element with the `onclick` attribute and the first `title`
  attribute

#### Scenario: A paste that the paste plugin reads as content of Word

- **GIVEN** the Word filter of the paste plugin runs before the `PastePreProcess` event
- **WHEN** an administrator pastes a `p` element with the class `MsoNormal` and an `onclick`
  attribute, and a `script` element
- **THEN** no dialog box opens, and the content holds the `p` element with no attribute and no
  `script` element

#### Scenario: An administrator keeps a comment and a data: URL

- **WHEN** an administrator pastes a comment, and a `video` element whose content has a `use`
  element with a `data:` URL, and chooses the keep button
- **THEN** the content holds the comment, and the `use` element with that URL

#### Scenario: Markup that the paste plugin of TinyMCE removes

- **GIVEN** a paste with an `img` element that has an `onerror` attribute
- **AND** an `a` element with a `javascript:` URL, and a `meta` element with an `itemprop`
  attribute
- **WHEN** an administrator pastes it, and chooses the keep button
- **THEN** the content holds each of them

#### Scenario: The meta element that a browser puts before copied markup

- **WHEN** an administrator pastes markup that starts with a `meta` element with a `charset`
  attribute, and chooses the keep button
- **THEN** the content holds that `meta` element

#### Scenario: A style attribute, which a filter of the paste plugin removes

- **WHEN** an administrator pastes a `div` element with an `onclick` and a `style` attribute, and
  chooses the keep button
- **THEN** the content holds the `div` element with both attributes

#### Scenario: A paste_preprocess filter of the page that changes the paste

- **GIVEN** a `paste_preprocess` filter of the page that changes the text of each paste
- **WHEN** an administrator pastes a `div` element with an `onclick` attribute, and chooses the
  keep button
- **THEN** the content holds the `div` element with the text that the paste event gave

#### Scenario: A paste listener of a plugin that removes scripts

- **GIVEN** a paste listener after the listener of Camaleon that removes each `script` element
- **WHEN** an administrator pastes a `script` element, and chooses the keep button
- **THEN** the content holds the `script` element

#### Scenario: One undo step

- **WHEN** an administrator chooses the keep button, and then runs the undo command one time
- **THEN** the content is as it was before the paste

#### Scenario: The markup that a comment hides

- **WHEN** an administrator pastes a `div` element with an `onmouseover` attribute after `<!--->`,
  and chooses the keep button
- **THEN** the content holds that `div` element with its `onmouseover` attribute, as a browser
  reads the paste

#### Scenario: A role with the post content permission

- **GIVEN** a user whose role has `post_content_unfiltered_html` for the post type
- **WHEN** the user pastes an item into the content of a post, or into an `editor` custom field
  of that post
- **THEN** the dialog box has the keep button

#### Scenario: A role that the save scan trusts for a custom field of another record

- **WHEN** a user whose role has the `settings` permission pastes an item into an `editor` custom
  field of a category
- **THEN** the dialog box has the keep button

### Requirement: A role that is not trusted gets no keep button

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. From some roles, the save scan refuses unfiltered markup in the field
of the editor. For such a role, the dialog box SHALL have no keep button. The same SHALL apply when
the page does not tell the editor that the role is trusted. The dialog box SHALL keep its other two
choices.

#### Scenario: A role without the post content permission

- **GIVEN** a user whose role does not have `post_content_unfiltered_html` for the post type
- **WHEN** the user pastes a `div` element with an `onclick` attribute into the content of a post
- **THEN** the dialog box shows the item, and has the default button and the cancel button only

#### Scenario: The default choice of that role

- **WHEN** that user chooses the default button
- **THEN** the content holds the `div` element without the `onclick` attribute, and no pasted
  handler runs

#### Scenario: An editor on a page that does not mark its field

- **WHEN** a user who is not an administrator pastes an item into an editor whose page has no
  `data-cama-paste-keep` attribute around the field
- **THEN** the dialog box has no keep button

#### Scenario: An administrator on a page that does not mark its field

- **WHEN** an administrator pastes an item into such an editor
- **THEN** the dialog box has the keep button

### Requirement: The cancel choice inserts nothing

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. When the author chooses the cancel button, presses the Escape key or
closes the dialog box, the editor SHALL insert nothing of the paste. The content SHALL be as it was
before the paste.

#### Scenario: The cancel button

- **WHEN** the author pastes a `div` element with an `onclick` attribute, and chooses the cancel
  button
- **THEN** the content is as it was before the paste

#### Scenario: The Escape key

- **WHEN** the dialog box opens, and the author presses the Escape key
- **THEN** the content is as it was before the paste

#### Scenario: A cancelled drop

- **WHEN** the author drops dragged markup with an item, and chooses the cancel button
- **THEN** the content is as it was before the drop

### Requirement: The later paste filters read the filtered markup

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. A page or a plugin can add a paste listener after the listener of
Camaleon. After the default choice, the editor SHALL give the filtered markup to each such
listener. It SHALL also give that markup to the `paste_postprocess` filter of the page. Such a
listener SHALL also get the filtered markup of a paste that the editor does not insert.

#### Scenario: A later listener and a paste_postprocess filter

- **GIVEN** a paste listener after the listener of Camaleon, and a `paste_postprocess` filter
- **WHEN** the author pastes a `div` element with an `onclick` attribute, and chooses the default
  button
- **THEN** both get the `div` element without the `onclick` attribute

#### Scenario: A paste that the editor refuses while the dialog box is open

- **GIVEN** a paste listener after the listener of Camaleon
- **WHEN** the dialog box is open, and a script runs `mceInsertClipboardContent` with a `b` element
  that has an `onclick` attribute
- **THEN** the listener gets the `b` element without the `onclick` attribute
