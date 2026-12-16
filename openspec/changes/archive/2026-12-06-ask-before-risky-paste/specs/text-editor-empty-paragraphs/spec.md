## ADDED Requirements

### Requirement: A text editor stores no empty paragraph that an insert leaves at the end

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`, for each role. TinyMCE keeps an empty paragraph after an inserted block
that has no place for the caret, such as an `hr` element. The editor SHALL keep that paragraph in
its document, so that the author can type there. The editor SHALL NOT return it while it has no
content and no `id` attribute. An insert that ends with an empty `p` element is an exception.

#### Scenario: A list whose items have no text

- **WHEN** a script inserts a `ul` element whose `li` element has only an `x-text` attribute, at the
  end of the content
- **THEN** the editor returns the `ul` element with no `<br />` after it

#### Scenario: A horizontal line at the end of the content

- **WHEN** the author inserts a horizontal line at the end of a paragraph with a `class` attribute
- **THEN** the editor returns the paragraph and the `hr` element, with no empty paragraph after it
- **AND** text that the author then types after the line is in a paragraph of its own

#### Scenario: The Enter key in the empty paragraph after a horizontal line

- **GIVEN** the empty paragraph after an inserted `hr` element
- **WHEN** the author presses the Enter key in it
- **THEN** the editor returns the empty lines of the author

#### Scenario: The Enter key in another paragraph after a horizontal line

- **GIVEN** the empty paragraph after an inserted `hr` element
- **WHEN** the author presses the Enter key in a paragraph before the `hr` element
- **THEN** the editor returns no empty paragraph after the `hr` element

#### Scenario: An empty paragraph that a script inserts

- **WHEN** a script inserts an `hr` element and an empty `p` element
- **THEN** the editor returns a `<br />` after the `hr` element, as before

#### Scenario: A non-breaking space after an inserted block

- **WHEN** a script inserts a `div` element and then `&nbsp;` at the end of the content
- **THEN** the editor returns a paragraph with the non-breaking space after the `div` element

#### Scenario: A space after an inserted block

- **WHEN** a script inserts a `div` element and then one space at the end of the content
- **THEN** the editor returns the `div` element with no paragraph after it
- **AND** the same applies at the end of a paragraph that another paragraph follows

#### Scenario: A comment after the place of the insert

- **GIVEN** a paragraph with text, and a comment after it
- **WHEN** the author inserts a horizontal line at the end of that paragraph
- **THEN** the editor returns the `hr` element and the comment, with no empty paragraph between them

#### Scenario: An insert that replaces all text of a container

- **GIVEN** the content is one `div` element with no attribute, and that element holds one paragraph
- **WHEN** the author selects all content and inserts a horizontal line
- **THEN** the editor returns only the `hr` element

#### Scenario: An empty paragraph of the author after the place of the insert

- **GIVEN** a paragraph with text, and after it an empty paragraph with an `id` attribute
- **WHEN** the author inserts a horizontal line at the end of the first paragraph
- **THEN** the editor returns the empty paragraph with its `id` attribute after the `hr` element
- **AND** the same applies to two such paragraphs in a `div`, `blockquote`, `td` or `li` element
- **AND** the same applies with the caret between the two paragraphs

#### Scenario: A paragraph with an id attribute (an exception)

- **GIVEN** a paragraph with text and an `id` attribute at the end of the content
- **WHEN** the author inserts a horizontal line at the end of that paragraph
- **THEN** the editor returns the paragraph with its `id` attribute, and then the `hr` element
- **AND** the same insert at the end of a heading with an `id` attribute leaves it on that heading
- **AND** a paragraph after the heading does not change that
- **AND** an empty paragraph with an `id` attribute, at the place of the same insert, stays after the
  `hr` element
- **AND** with text after the caret, only the part with that text has the `id` attribute

#### Scenario: The Bold command in the empty paragraph after a horizontal line

- **GIVEN** the empty paragraph after an inserted `hr` element
- **WHEN** the author runs the Bold command in it and types nothing
- **THEN** the editor returns no empty paragraph after the `hr` element
- **AND** a text that the author types after the command stays
