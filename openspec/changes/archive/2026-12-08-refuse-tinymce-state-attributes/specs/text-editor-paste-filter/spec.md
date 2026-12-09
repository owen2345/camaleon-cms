## ADDED Requirements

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
