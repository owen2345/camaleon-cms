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

#### Scenario: An element with no such attributes

- **WHEN** the content is `<p style="color: red;" title="a"><a href="/safe" title="b">l</a></p>`
- **THEN** the editor returns that content as written
