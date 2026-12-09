## ADDED Requirements

### Requirement: A text editor keeps the first of two attributes with one name in pasted markup

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. When a pasted element has two or more attributes with one name, the
editor SHALL keep the first one and SHALL remove each later one. A browser reads such an element
in the same way. Without this rule, the paste plugin of TinyMCE keeps the last one.

#### Scenario: A paste of a link with two href attributes

- **WHEN** the author pastes `<a href="/safe" href="/other">link</a>`
- **THEN** the content holds `<a href="/safe">link</a>`

#### Scenario: A paste of a paragraph with two title attributes

- **WHEN** the author pastes `<p title="first" title="second">text</p>`
- **THEN** the content holds `<p title="first">text</p>`
