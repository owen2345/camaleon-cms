# text-editor-pre-text-paste Specification

## Purpose

The paste plugin of TinyMCE writes a paste of plain text as markup, with a `br` element for each
line feed. The parser of TinyMCE then removes the indent of each line. In a `pre` element, each
line feed and each indent is content. So the TinyMCE text editors of Camaleon paste plain text
into a `pre` element as text.

TinyMCE also parses markup that goes in at a caret with no element around that markup. So the
text editors of Camaleon keep the white space of markup that goes into a `pre` element. TinyMCE
cannot put a block element into a `pre` element. So the text editors of Camaleon paste markup
with a block element into a `pre` element as lines.

## Requirements

### Requirement: A text editor pastes plain text into a pre element as text

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`, for each role. When the selection is in one `pre` element that the
author can edit, the editor SHALL insert a paste of plain text as text. The text SHALL keep each
line feed, each indent and each empty line. Each character of the text SHALL stay text.

#### Scenario: Lines with indents and an empty line

- **GIVEN** the caret is in a `pre` element
- **WHEN** the author pastes plain text with three lines, an indent and an empty line
- **THEN** the `pre` element holds the text with its line feeds, its indent and its empty line
- **AND** the `pre` element holds no `br` element

#### Scenario: Text with markup characters

- **WHEN** the author pastes the plain text `<b>x</b>` into a `pre` element
- **THEN** the `pre` element holds that text, and no `b` element

#### Scenario: One undo step

- **GIVEN** the author pasted plain text into a `pre` element
- **WHEN** the author uses the undo command one time
- **THEN** the content is the content before the paste

#### Scenario: A paste that is longer than the visible part of the editor

- **WHEN** the author pastes 150 lines of text at a caret in a `pre` element
- **THEN** the editor scrolls to the caret, as after each other paste

#### Scenario: A role with no permission for markup that can run

- **GIVEN** a user whose role does not have `post_content_unfiltered_html` for the post type
- **WHEN** that user pastes plain text with three lines into a `pre` element
- **THEN** the `pre` element holds the text with its line feeds

#### Scenario: Text after a code element, for a role that is not trusted (a known limit)

- **GIVEN** a `pre` element that holds a `code` element, and a caret after that `code` element
- **WHEN** a user whose role is not trusted pastes two lines of plain text there
- **THEN** a save stores the two lines as one line

#### Scenario: Plain text outside a pre element

- **WHEN** the author pastes plain text with three lines into a `p` element
- **THEN** the editor inserts a `br` element for each line feed, as TinyMCE does

### Requirement: A text editor keeps the white space of markup that goes into a pre element

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`, for each role. The selection can be in one `pre` element that the
author can edit. Markup that goes in at the caret SHALL then keep each white-space character of
its text. This SHALL apply to a paste and to an insert by a command, when the markup holds no
block element.

#### Scenario: Pasted lines of code

- **WHEN** the author pastes a `span` element with two lines of text, and then a third line,
  into a `pre` element
- **THEN** the `pre` element holds the `span` element and the three lines, with each line feed
  and each indent

#### Scenario: An insert by a command

- **WHEN** a command inserts text with a line feed and an indent at a caret in a `pre` element
- **THEN** the `pre` element holds that line feed and that indent

#### Scenario: New content for the whole editor

- **GIVEN** the caret is in a `pre` element
- **WHEN** a script gives the editor new content with `setContent`
- **THEN** the editor reads that content with the rules of TinyMCE, as with the caret in another
  element

#### Scenario: A paste without its items

- **GIVEN** a `span` element with an `onclick` attribute and two lines of text
- **WHEN** an administrator pastes it into a `pre` element, and chooses the paste without the
  items
- **THEN** the `pre` element holds the `span` element with the two lines
- **AND** the `span` element has no `onclick` attribute

#### Scenario: A code element in the markup, for a role that is not trusted (a known limit)

- **WHEN** a user whose role is not trusted pastes a `code` element and then two lines of text
  into a `pre` element
- **THEN** a save stores the two lines as one line

#### Scenario: Markup that goes into a p element

- **WHEN** the author pastes a `span` element with two lines of text into a `p` element
- **THEN** the editor inserts the `span` element with one space for the line feed, as before

### Requirement: A text editor pastes markup with a block element into a pre element as lines

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`, for each role. The selection can be in one `pre` element that the
author can edit. A paste with a block element SHALL then go into that `pre` element as lines. The
editor SHALL remove the tags of the blocks, and SHALL keep the indent of each line. The editor
SHALL keep each other element, but for `br` and for `code` in a pasted `pre` element. The cells of a table row SHALL be one line.

#### Scenario: Code that an editor copied

- **GIVEN** code with a `div` element for each line, and `span` elements in each line
- **WHEN** the author pastes that code into a `pre` element
- **THEN** the `pre` element holds one line for each `div` element, with its `span` elements and
  its indent
- **AND** the content holds one `pre` element, and no `div` element

#### Scenario: A meta element before the blocks

- **GIVEN** Chrome puts a `meta` element before the markup of each copied selection
- **WHEN** the author pastes that `meta` element and two `div` elements into a `pre` element
- **THEN** the `pre` element holds one line for each `div` element, and no empty first line

#### Scenario: An empty line

- **WHEN** the author pastes three `div` elements into a `pre` element, and the second one holds
  only a `br` element
- **THEN** the `pre` element holds one empty line between the two other lines

#### Scenario: Paragraphs with white space between their tags

- **GIVEN** a `div` element with two `p` elements, and a line feed and an indent between the tags
- **WHEN** the author pastes it into a `pre` element
- **THEN** the `pre` element holds the two texts with one empty line between them
- **AND** the `pre` element holds no line and no indent for the white space between the tags

#### Scenario: An item of a block tag

- **GIVEN** two `div` elements, and the first one has an `onclick` attribute
- **WHEN** an administrator pastes them into a `pre` element
- **THEN** the dialog box shows that `onclick` attribute as an item
- **AND** the paste without the items puts the two lines into the `pre` element

#### Scenario: A role with no permission for markup that can run

- **GIVEN** a user whose role does not have `post_content_unfiltered_html` for the post type
- **WHEN** that user pastes two `div` elements into a `pre` element
- **THEN** the `pre` element holds the two lines

#### Scenario: A code element in a line, for a role that is not trusted (a known limit)

- **WHEN** a user whose role is not trusted pastes three `div` elements into a `pre` element,
  and the first one holds a `code` element
- **THEN** a save stores the three lines as one line

#### Scenario: A list

- **WHEN** the author pastes a `ul` element with two `li` elements into a `pre` element
- **THEN** the `pre` element holds one line for each `li` element

#### Scenario: A table

- **WHEN** the author pastes a table with two rows of two cells into a `pre` element
- **THEN** the `pre` element holds one line for each row, with a tab character between the two
  cells

#### Scenario: A pre element with a code element

- **GIVEN** a `pre` element that holds a `code` element with two lines and an indent
- **WHEN** the author pastes it into a `pre` element
- **THEN** the `pre` element of the content holds the two lines with the indent
- **AND** the content holds one `pre` element, and no `code` element

#### Scenario: Two pre elements with a code element, for a trusted role

- **WHEN** an administrator pastes two `pre` elements into a `pre` element, and each one holds a
  `code` element whose text ends with a line feed
- **THEN** the `pre` element holds the lines of both, with no empty line between them

#### Scenario: A heading and a paragraph

- **WHEN** the author pastes an `h2` element and a `p` element into a `pre` element
- **THEN** the `pre` element holds the two texts with one empty line between them

#### Scenario: Div elements that a command inserts

- **WHEN** a command inserts two `div` elements at a caret in a `pre` element
- **THEN** the editor inserts them with the rules of TinyMCE, as before
