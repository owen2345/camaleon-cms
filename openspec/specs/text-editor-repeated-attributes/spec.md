# text-editor-repeated-attributes Specification

## Purpose

The HTML parser keeps the first of two attributes with one name on an element. So a page shows the
first one, and the save scan reads only the first one. The TinyMCE text editors of Camaleon keep the
first one too. So a save in a text editor stores no value that the scan did not read.

## Requirements

### Requirement: A text editor keeps the first of two attributes with one name

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. It does not apply to an editor of a page that gives its own `setup` to
`cama_get_tinymce_settings`. When an element has two or more attributes with one name, the editor
SHALL keep the first one and SHALL remove each later one. This applies to each attribute name, and
thus to `style`, `href` and `src`.
It also applies to markup that `insertContent` puts at the caret.

#### Scenario: Two style attributes

- **WHEN** the content is `<p style="color: red;" style="position: fixed; top: 0; left: 0;">t</p>`
- **THEN** the editor returns `<p style="color: red;">t</p>`

#### Scenario: A second style attribute in capital letters

- **WHEN** the content is `<p style="color: red;" STYLE="position: absolute;">t</p>`
- **THEN** the editor returns `<p style="color: red;">t</p>`

#### Scenario: Two href attributes and two src attributes

- **WHEN** the content is `<p><a href="/safe" href="/other">l</a></p>`
- **THEN** the editor returns `<p><a href="/safe">l</a></p>`
- **AND WHEN** the content is `<p><img src="/x.png" src="/y.png" alt="a" /></p>`
- **THEN** the editor returns `<p><img src="/x.png" alt="a" /></p>`

#### Scenario: A paragraph that `insertContent` puts at a caret in a paragraph

- **GIVEN** the content is `<p>abc</p>`, and the caret is after the `a`
- **WHEN** `insertContent` puts `<p style="color: red;" style="position: fixed; top: 0;">t</p>` there
- **THEN** the editor returns the paragraphs `<p>a</p>`, `<p style="color: red;">t</p>` and `<p>bc</p>`

#### Scenario: An element that the schema admits by a pattern

- **GIVEN** the settings of the editor hold `valid_elements: '*[*]'`, so the schema does not hold
  the name `h2`
- **WHEN** the content is `<h2 style="color: red;" style="position: fixed; top: 0;">t</h2>`
- **THEN** the editor returns `<h2 style="color: red;">t</h2>`

#### Scenario: A video element that the schema admits by a pattern

- **GIVEN** the same settings, and the media plugin, which reads the `style` of a `video` element
  in a node filter of its own
- **WHEN** the content is a `video` element with the `style` attributes `width: 10px;` and
  `width: 99px;`
- **THEN** the editor returns the `video` element with the style `width: 10px;`

#### Scenario: A strike element with two style attributes

- **GIVEN** TinyMCE makes a `span` from a `strike` element in a node filter of its own, and writes
  the style of that `span`
- **WHEN** the content is `<p><strike style="color: red;" style="color: blue;">t</strike></p>`
- **THEN** the editor returns
  `<p><span style="color: red; text-decoration: line-through;">t</span></p>`

#### Scenario: An element that a rule of the schema gives another name

- **GIVEN** code adds the schema rule `y-el/x-el[*]` to the editor, which gives an `x-el` element
  the name `y-el`
- **WHEN** the content is `<p><x-el style="color: red;" style="position: fixed;">t</x-el></p>`
- **THEN** the editor returns `<p><y-el style="color: red;">t</y-el></p>`

#### Scenario: A content with many tag names

- **GIVEN** the content holds a DOCTYPE in capitals with the text of 50 tag names that the editor
  did not read before
- **WHEN** the editor reads the content
- **THEN** the editor reads the lists of its node filters one time, and not one time for each name

#### Scenario: A TinyMCE that cannot give the lists of its node filters

- **GIVEN** the parser of TinyMCE has no `getNodeFilters` function, as in TinyMCE 4.7.4
- **WHEN** the content is `<p style="color: red;" style="position: fixed;">t</p>`
- **THEN** the editor starts, and returns `<p style="color: red;">t</p>`

#### Scenario: An element with no such attributes

- **WHEN** the content is `<p style="color: red;" title="a"><a href="/safe" title="b">l</a></p>`
- **THEN** the editor returns that content as written

### Requirement: A text editor keeps each URL value as written

This requirement applies to each TinyMCE text editor with the `setup` of
`cama_get_tinymce_settings`. By default, TinyMCE removes a URL value with the text of a script
scheme, such as `javascript:`, and a `data:` URL that is no image. A later attribute of that name
then takes its place. The `setup` SHALL set `allow_script_urls` to true, unless the settings of the
page hold that name. The editor SHALL then remove no URL value.

#### Scenario: A first href with the text of a script scheme

- **GIVEN** TinyMCE finds the text `javascript:` at any place of a URL value, also after a percent
  decode
- **WHEN** the content is `<p><a href="/safe?u=javascript%3Avoid(0)" href="/other">l</a></p>`
- **THEN** the editor returns `<p><a href="/safe?u=javascript%3Avoid(0)">l</a></p>`

#### Scenario: A first data: URL that is no image

- **WHEN** the content is `<p><a href="data:text/plain,hi" href="/other">l</a></p>`
- **THEN** the editor returns `<p><a href="data:text/plain,hi">l</a></p>`

#### Scenario: Such a link that `insertContent` puts at a caret in a paragraph

- **GIVEN** the content is `<p>abc</p>`, and the caret is after the `a`
- **WHEN** `insertContent` puts `<p><a href="/safe?u=javascript%3Avoid(0)" href="/other">l</a></p>`
  there
- **THEN** the editor returns the link with the first `href`

#### Scenario: A link with a script URL

- **GIVEN** the save scan refuses a script URL of a role that it does not trust
- **WHEN** the content is `<p><a href="javascript:void(0)">l</a></p>`
- **THEN** the editor returns that content as written

#### Scenario: A numeric character reference that TinyMCE reads in another way (a known limit)

- **GIVEN** TinyMCE reads `&#106q;` as `j`, and the save scan refuses such a reference in an
  attribute value
- **WHEN** the content is `<p><a href="&#106q;avascript:void(0)">l</a></p>`
- **THEN** the editor returns `<p><a href="javascript:void(0)">l</a></p>`

#### Scenario: U+FEFF in a URL value (a known limit)

- **GIVEN** TinyMCE removes each U+FEFF from the markup at a save, and the save scan refuses U+FEFF
  in an attribute value
- **WHEN** the content is `<p><a href="java&#65279;script:void(0)">l</a></p>`
- **THEN** the editor returns `<p><a href="javascript:void(0)">l</a></p>`

#### Scenario: A page that gives `allow_script_urls: false` (a known limit)

- **GIVEN** the settings of the page hold `allow_script_urls: false`
- **WHEN** the content is `<p><a href="/safe?u=javascript%3Avoid(0)" href="/other">l</a></p>`
- **THEN** TinyMCE removes the first `href`, and the editor returns `<p><a href="/other">l</a></p>`

#### Scenario: An editor of a page that gives its own `setup`

- **GIVEN** the page gives its own `setup` to `cama_get_tinymce_settings`, so the editor has no
  first-attribute filter and keeps the URL filter of TinyMCE
- **WHEN** the content is `<p><a href="/safe" href="javascript:void(0)">l</a></p>`
- **THEN** the editor returns `<p><a href="/safe">l</a></p>`

#### Scenario: A paste of a link with a data: URL that is no image

- **GIVEN** the paste plugin parses a paste with a parser of its own, which has the URL filter of
  TinyMCE
- **WHEN** the author pastes `<p><a href="data:text/html,x">link</a></p>`
- **THEN** the content holds the link with no `href`
