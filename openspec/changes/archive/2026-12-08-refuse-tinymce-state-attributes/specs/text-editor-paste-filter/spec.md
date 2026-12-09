## ADDED Requirements

### Requirement: A text editor keeps the first of two attributes with one name in pasted markup

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. When a pasted element has two or more attributes with one name, the
editor SHALL keep the first one and SHALL remove each later one. A browser reads such an element
in the same way. The editor SHALL do this before the Word filter of the paste plugin reads the
paste. It SHALL leave a paste as it was when the parser of TinyMCE reads the changed paste in
another way or raises an error.

#### Scenario: A paste of a link with two href attributes

- **WHEN** the author pastes `<a href="/safe" href="/other">link</a>`
- **THEN** the content holds `<a href="/safe">link</a>`

#### Scenario: A paste of a paragraph with two title attributes

- **WHEN** the author pastes `<p title="first" title="second">text</p>`
- **THEN** the content holds `<p title="first">text</p>`

#### Scenario: A paste that the paste plugin reads as Word content

- **WHEN** the author pastes `<a href="/safe" href="/other" class="MsoNormal">link</a>`
- **THEN** the content holds `<a href="/safe">link</a>`

#### Scenario: A paste with a tag in the text of a style element

- **WHEN** the author pastes `<a href="/safe" href="/other" class="MsoNormal">link</a>` and a
  `style` element with the text `<b x=1 x=2>`
- **THEN** the content holds `<a href="/safe">link</a>`

#### Scenario: A paste that the parser of TinyMCE reads in another way after the change

- **GIVEN** TinyMCE drops an element whose attributes hold the text `data-mce-type`
- **WHEN** the author pastes
  `<a href="/safe" title="a" title="data-mce-type" class="MsoNormal">link</a>`
- **THEN** the paste plugin gets the paste as it was, and the content holds no `a` element

#### Scenario: A paste with a tag that the markup leaves open

- **WHEN** the author pastes a `p` element and `<a` with 22 words and no `>` after them
- **THEN** the content holds the `p` element, and the paste takes no noticeable time

#### Scenario: The first of two href attributes is a script URL

- **WHEN** the author pastes `<a href="javascript:alert(1)" href="/other">link</a>`
- **THEN** the content holds the link with no `href` attribute

#### Scenario: A media placeholder with two copies of an attribute

- **WHEN** the author pastes a placeholder of a `video` element with two `width` attributes and two
  `data-mce-p-src` attributes
- **THEN** the content holds a `video` element with the first `width` and the first `src`
