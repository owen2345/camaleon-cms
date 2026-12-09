## ADDED Requirements

### Requirement: A text editor keeps the first of two attributes with one name in pasted markup

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. When a pasted element has two or more attributes with one name, the
editor SHALL keep the first one and SHALL remove each later one. A browser reads such an element
in the same way. Without this rule, the paste plugin of TinyMCE keeps the last one. The editor SHALL
do this before the Word filter of the paste plugin reads the paste.

#### Scenario: A paste of a link with two href attributes

- **WHEN** the author pastes `<a href="/safe" href="/other">link</a>`
- **THEN** the content holds `<a href="/safe">link</a>`

#### Scenario: A paste of a paragraph with two title attributes

- **WHEN** the author pastes `<p title="first" title="second">text</p>`
- **THEN** the content holds `<p title="first">text</p>`

#### Scenario: A paste that the paste plugin reads as Word content

- **WHEN** the author pastes `<a href="/safe" href="/other" class="MsoNormal">link</a>`
- **THEN** the content holds `<a href="/safe">link</a>`

#### Scenario: The first of two href attributes is a script URL

- **WHEN** the author pastes `<a href="javascript:alert(1)" href="/other">link</a>`
- **THEN** the content holds the link with no `href` attribute

#### Scenario: A media placeholder with two copies of an attribute

- **WHEN** the author pastes a placeholder of a `video` element with two `width` attributes and two
  `data-mce-p-src` attributes
- **THEN** the content holds a `video` element with the first `width` and the first `src`
