## MODIFIED Requirements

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

- **WHEN** a role that is not trusted pastes a `div` element with an `onmouseover` attribute after
  `<!--->`, which the editor reads as a comment
- **THEN** the dialog box shows the comment with the markup of that `div` element as its text
- **AND** for an administrator, the dialog box shows the `div` element with its `onmouseover`
  attribute, as a browser reads the paste (`text-editor-trusted-markup`)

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

#### Scenario: A kept paste with an i element with no end tag

- **GIVEN** the editor of a trusted role reads a paste as a browser reads it
  (`text-editor-trusted-markup`)
- **WHEN** an administrator pastes `<p>a <i onclick="x()">b</p><p>c</p>`, and chooses the keep
  button
- **THEN** the content holds `c` in an `i` element with the `onclick` attribute, as a page shows it

#### Scenario: A role with the post content permission

- **GIVEN** a user whose role has `post_content_unfiltered_html` for the post type
- **WHEN** the user pastes an item into the content of a post, or into an `editor` custom field
  of that post
- **THEN** the dialog box has the keep button

#### Scenario: A role that the save scan trusts for a custom field of another record

- **WHEN** a user whose role has the `settings` permission pastes an item into an `editor` custom
  field of a category
- **THEN** the dialog box has the keep button
