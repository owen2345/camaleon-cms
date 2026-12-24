# text-editor-paste-filter Specification

## Purpose

The TinyMCE text editors of Camaleon remove from pasted markup what can run a script. A paste brings
markup from another page, which the author did not write and does not see. Before the editor removes
such markup, it shows the markup in a dialog box, and a trusted role can keep the paste as it came.
Content that the author writes does not change (the remedy rule of `docs/security/permissions.md`).
The editors also keep the first of two attributes with one name in pasted markup, as a browser does.

## Requirements

### Requirement: A text editor removes event handlers and scripts from pasted markup

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. At a paste, the editor SHALL remove from the pasted markup each `on*`
attribute, each `script` element, and each comment, CDATA section and processing instruction. It
SHALL also remove each attribute whose name starts with `data-mce-`. It SHALL do this after the
filters of the paste plugin and of the page.

#### Scenario: A paste with on* attributes

- **WHEN** the author pastes a `div`, a `p`, a `span` and an `a` element with `on*` attributes
- **THEN** the content holds these elements without the `on*` attributes, and no pasted handler
  runs in the document of the editor

#### Scenario: A real copy and paste through the clipboard

- **WHEN** the author copies a selection with an `onmouseover` attribute from a page, pastes it,
  and moves the mouse over the pasted text
- **THEN** the content holds no `onmouseover` attribute, and the handler does not run

#### Scenario: A paste with a repeated attribute

- **WHEN** the author pastes a `div` with two `onmouseover` attributes
- **THEN** the content holds neither of them

#### Scenario: A paste of media content

- **WHEN** the author pastes an `object`, a `video` or an `audio` element whose content has an
  `onerror` attribute
- **THEN** the content holds no `on*` attribute

#### Scenario: A paste of markup that a comment, a CDATA section or a processing instruction hides

- **WHEN** the author pastes a `div` with an `on*` attribute after `<!--->`, `<![CDATA[ >` or
  `<?x >`
- **THEN** the content holds no `on*` attribute

#### Scenario: A paste of a media placeholder with an on* attribute

- **WHEN** the author pastes a media placeholder with a `data-mce-p-onerror` attribute
- **THEN** the content holds no `on*` attribute

#### Scenario: A paste with a script URL in a data-mce-href attribute

- **WHEN** the author pastes an `a` element whose `data-mce-href` attribute holds a script URL
- **THEN** the content holds no script URL

#### Scenario: A paste with a media end tag in an attribute value or in raw text

- **WHEN** the author pastes a `video`, an `audio` or an `object` element with its end tag in its
  content
- **AND** that end tag is in an attribute value, or in the text of an `iframe` or a `style` element
- **AND** a `div` with an `on*` attribute follows that end tag
- **THEN** the content holds no `on*` attribute as a browser reads it, and no pasted handler runs
  in the document of the editor

#### Scenario: A paste of scripts in an editor that keeps scripts

- **WHEN** a page adds `script[*]` to the valid elements, and the author pastes a `script` element
  and a `video` element with a `script` element
- **THEN** the content holds no `script` element

#### Scenario: The filter of a page adds an on* attribute

- **WHEN** the `paste_preprocess` filter of a page adds a `div` with an `onclick` attribute
- **THEN** the content holds the `div` without the `onclick` attribute

### Requirement: A text editor removes raw text elements that hold markup from pasted markup

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. At a paste, the editor SHALL remove from the pasted markup each raw
text element whose text holds `<`. Examples of a raw text element are `style`, `title`, `textarea`,
`noscript` and `iframe`.

#### Scenario: A paste with markup in raw text inside an svg or a math element

- **WHEN** the author pastes a `video`, an `audio` or an `object` element with an `svg` or a `math`
  element in its content
- **AND** the `svg` or `math` element has a `style`, a `title`, a `textarea` or a `noscript` element
- **AND** the text of that raw text element holds a `div` with an `on*` attribute, or a `script`
  element
- **THEN** the content holds no `on*` attribute as a browser reads it, and no `script` element
- **AND** no pasted handler runs in the document of the editor

### Requirement: A text editor removes script URLs from pasted markup

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. At a paste, the editor SHALL remove each `src`, `href`, `data`,
`background`, `formaction`, `poster`, `xlink:href` and `action` attribute that holds a script URL.
A script URL is a `javascript:`, `vbscript:` or `mhtml:` URL. The same SHALL apply to a `to`,
`from`, `by` or `values` attribute. The editor SHALL read the URL without white space and control
characters, and with decoded %-escapes.

#### Scenario: A paste of a script URL in media content

- **WHEN** the author pastes an `a` or a `source` element with a script URL in the content of a
  `video`, `audio` or `object` element
- **THEN** the content holds no script URL

#### Scenario: A script URL with a tab or a %-escape in its scheme

- **WHEN** the author pastes an `a` element whose `href` attribute has a tab or a %-escape in the
  `javascript:` scheme
- **THEN** the content holds no script URL

#### Scenario: A paste of a form with a script URL

- **WHEN** the author pastes a `form` element with a `javascript:` action
- **THEN** the content holds no script URL

#### Scenario: A paste of an SVG animation with a script URL

- **WHEN** the author pastes an SVG `set` or `animate` element that puts a script URL into `href`
- **THEN** the content holds no script URL

### Requirement: A text editor removes data: URLs from the use elements of pasted markup

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. At a paste, the editor SHALL remove each `href` and `xlink:href`
attribute of an SVG `use` element that holds a `data:` URL. It SHALL also remove each `to`, `from`,
`by` or `values` attribute that holds a `data:` URL. The filter SHALL NOT remove another attribute
because it holds a `data:` URL.

#### Scenario: A paste of a use element with a data: URL

- **WHEN** the author pastes a `video` or an `object` element whose content has an SVG `use`
  element with a `data:` URL in `href` or `xlink:href`
- **THEN** the content holds the `use` element without that attribute

#### Scenario: A paste of an SVG animation with a data: URL

- **WHEN** the author pastes a `use` element with a `set` or an `animate` element that puts a
  `data:` URL into `href`
- **THEN** the content holds no `data:` URL

#### Scenario: A data: URL in another attribute

- **WHEN** the author pastes a `video` element whose `poster` attribute holds a `data:` URL of an
  image
- **THEN** the content holds that URL

### Requirement: A text editor removes srcdoc attributes from pasted markup

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. At a paste, the editor SHALL remove each `srcdoc` attribute from the
pasted markup.

#### Scenario: A paste of a srcdoc attribute

- **WHEN** the author pastes an `iframe` with a `srcdoc` attribute in the content of an `object`
  element
- **THEN** the content holds no `srcdoc` attribute

### Requirement: A text editor removes base elements and meta refresh elements from pasted markup

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. At a paste, the editor SHALL remove from the pasted markup each `base`
element, and each `meta` element with an `http-equiv` attribute that holds `refresh`. In the content
of a `video`, `audio` or `object` element, the editor SHALL keep a `meta` element with no such
attribute. The paste plugin of TinyMCE removes each `meta` element that is not in such content.

#### Scenario: A paste of a base element or a meta refresh element in media content

- **WHEN** the author pastes a `video` or an `object` element whose content has a `base` element,
  or a `meta` element with a refresh
- **THEN** the content holds no `base` element and no `meta` element

#### Scenario: A meta element with two http-equiv attributes

- **WHEN** the author pastes an `audio` element with a `meta` element whose first `http-equiv`
  attribute holds `refresh`
- **THEN** the content holds no `meta` element

#### Scenario: A meta element with no refresh

- **WHEN** the author pastes a `video` element whose content has a `meta` element with no
  `http-equiv` attribute
- **THEN** the content holds that `meta` element

### Requirement: A text editor keeps the media element of a pasted media placeholder

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. At a paste, the editor SHALL replace each media plugin placeholder
for a `video`, `audio`, `object`, `embed` or `iframe` element with that element. It SHALL then
filter the element as any pasted media element. A placeholder that names another element SHALL
lose its `data-mce-` attributes, and SHALL NOT become that element.

#### Scenario: A paste of the markup of another editor

- **WHEN** the author pastes the DOM markup of a text editor that holds a `video`, an `audio`, an
  `iframe`, an `object` and an `embed` element
- **AND** the `video` element has a `source` element with an `onerror` attribute
- **THEN** the content holds the five media elements and no placeholder
- **AND** the content holds no `on*` attribute, and no pasted handler runs

#### Scenario: A placeholder that names a script element

- **WHEN** a page adds `script[*]` to the valid elements, and the author pastes a placeholder whose
  `data-mce-object` attribute is `script`
- **THEN** the content holds no `script` element

### Requirement: A text editor reads a pasted helper element as the editor reads it

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. A helper element is an element with a `data-mce-bogus` attribute that
has a value. At a paste, the editor SHALL remove each helper element and keep its content. It SHALL
remove the element with its content when the value is `all`, or when the content is raw text for
the editor.

#### Scenario: A paste of a mark of the editor

- **WHEN** the author pastes a `span` element with `data-mce-bogus="1"` around a `b` element with
  an `onclick` attribute
- **THEN** the content holds the text of the `b` element
- **AND** the content holds no `span` element and no `on*` attribute

#### Scenario: A helper element with the value all

- **WHEN** the author pastes a `div` element whose second attribute is `data-mce-bogus="all"`
- **THEN** the content holds neither the `div` element nor its text

#### Scenario: A helper element with raw text

- **WHEN** the author pastes a `textarea` element with `data-mce-bogus="1"`
- **THEN** the content holds neither the `textarea` element nor its text

#### Scenario: A helper element that the parser of the filter skips

- **WHEN** the author pastes an element whose first attribute is `data-mce-bogus="all"`, after an
  element that has an attribute and that the editor does not know
- **AND** the helper element holds a `div` with an `on*` attribute
- **THEN** the content holds no `on*` attribute, and no pasted handler runs in the document of the
  editor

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

### Requirement: A text editor keeps the on* attributes of content that is not pasted

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. The editor SHALL return the `on*` attributes of the `i`, `div`, `p`,
`li`, `a`, `ol`, `ul` and `span` elements of content that is not pasted.

#### Scenario: Content set in the editor

- **WHEN** the content is set with a `div` that has an `onmouseover` attribute and an `a` that has an
  `onclick` attribute
- **THEN** the editor returns both attributes as written

### Requirement: A text editor keeps the first of two attributes with one name in pasted markup

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. When a pasted element has two or more attributes with one name, the
editor SHALL keep the first one and SHALL remove each later one. A browser reads such an element
in the same way.

#### Scenario: A paste of a link with two href attributes

- **WHEN** the author pastes `<a href="/safe" href="/other">link</a>`
- **THEN** the content holds `<a href="/safe">link</a>`

#### Scenario: A paste of a paragraph with two title attributes

- **WHEN** the author pastes `<p title="first" title="second">text</p>`
- **THEN** the content holds `<p title="first">text</p>`

#### Scenario: The first of two href attributes is a script URL

- **WHEN** the author pastes `<a href="javascript:alert(1)" href="/other">link</a>`
- **THEN** the content holds the link with no `href` attribute

#### Scenario: A media placeholder with two copies of an attribute

- **WHEN** the author pastes a placeholder of a `video` element with two `width` attributes and two
  `data-mce-p-src` attributes
- **THEN** the content holds a `video` element with the first `width` and the first `src`

### Requirement: A text editor removes the later attributes before the paste plugin reads a paste

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. The Word filter of the paste plugin keeps the last of two attributes
with one name. So the editor SHALL remove the later attributes in the text of their tags before
the paste plugin reads a paste. It SHALL leave a paste as it was when the parser of TinyMCE reads
the changed paste in another way or raises an error. This rule is a best effort, with known limits.

#### Scenario: A paste that the paste plugin reads as Word content

- **WHEN** the author pastes `<a href="/safe" href="/other" class="MsoNormal">link</a>`
- **THEN** the content holds `<a href="/safe">link</a>`

#### Scenario: A paste with a tag in the text of a style element

- **WHEN** the author pastes `<a href="/safe" href="/other" class="MsoNormal">link</a>` and a
  `style` element with the text `<b x=1 x=2>`
- **THEN** the content holds `<a href="/safe">link</a>`

#### Scenario: A later attribute after a value in quotes with a tag end

- **WHEN** the author pastes `<a class="MsoNormal" href="/a>b" href="/other">link</a>`
- **THEN** the content holds the link with the first `href`

#### Scenario: A later value with no quotes before the solidus of the tag end

- **WHEN** the author pastes `<table class=MsoNormal><tr><td width=1 width=2/>x</tr></table>`
- **THEN** the content holds a `td` element with `width="1"`

#### Scenario: A solidus at the tag end, and the first solidus in a later attribute

- **WHEN** the author pastes
  `<table class=MsoNormal><tr><td width=1 width=9/9 colspan=2/>x</td></tr></table>`
- **THEN** the content holds `<td colspan="2/" width="1">x</td>`

#### Scenario: An equals sign after a later attribute, and an attribute with no value before it

- **WHEN** the author pastes `<a class=MsoNormal href="/safe" name href="/other"="x">link</a>`
- **THEN** the content holds the link with the first `href`

#### Scenario: A tag end in a value in quotes after a later attribute

- **WHEN** the author pastes `<a class=MsoNormal href="/safe" name href="/other"="a>b">link</a>`
- **THEN** the content holds the link with the first `href`

#### Scenario: A quote in a later value with no quotes, before a tag end in a value in quotes

- **WHEN** the author pastes `<a class=MsoNormal href="/safe" href=x'y'z title="a>b">link</a>`
- **THEN** the content holds the link with the first `href`

#### Scenario: A paste that the parser of TinyMCE reads in another way after the change

- **GIVEN** TinyMCE drops the `href` of an element whose attributes hold the text `data-mce-type`
- **WHEN** the author pastes
  `<a href="/safe" title="a" title="data-mce-type" class="MsoNormal">link</a>`
- **THEN** the paste plugin gets the paste as it was, and the content holds no `a` element

#### Scenario: A paste with a tag that raises an error in the parser of TinyMCE

- **WHEN** the author pastes `<p title="1" title="2">pasted</p><constructor>x</constructor>`
- **THEN** the paste plugin gets the paste as it was

#### Scenario: A paste with a tag that the markup leaves open

- **WHEN** the author pastes a `p` element and `<a` with 22 words and no `>` after them
- **THEN** the content holds the `p` element, and the paste takes no noticeable time

#### Scenario: A tag that the paste plugin makes after the editor read the paste (a known limit)

- **GIVEN** the Word filter of the paste plugin removes the text `<img>` from a paste
- **WHEN** the author pastes `<a href="/safe" <img> href="/other" class="MsoNormal">link</a>`
- **THEN** the content holds `<a href="/other">link</a>`

#### Scenario: A later tag after an element with data-mce-bogus all (a known limit)

- **GIVEN** the Word filter does not read the content of an element with `data-mce-bogus="all"`,
  and the editor reads it
- **WHEN** the author pastes a paragraph with the class `MsoNormal`,
  `<div data-mce-bogus="all"><?x ]]></div>`, `<a href="/safe" href="/other">link</a>` and `<br/>`
- **THEN** the content holds `<a href="/other">link</a>`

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
