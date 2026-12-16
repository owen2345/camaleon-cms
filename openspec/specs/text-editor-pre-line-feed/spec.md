# text-editor-pre-line-feed Specification

## Purpose

A browser ignores one line feed directly after the start tag of a `pre` or `textarea` element.
TinyMCE writes the text of such an element as its document holds it. So a save in a text
editor removed one line feed from the start of that text. The TinyMCE text editors of Camaleon
keep that line feed.

## Requirements

### Requirement: A text editor keeps a line feed at the start of a pre element

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`, for each role. The text of a `pre` or `textarea` element
can start with a line feed. The editor SHALL then write one more line feed at the start of that
element. The editor SHALL also keep one line feed directly after the start tag of such an
element. A paste through a document of the paste plugin SHALL keep those line feeds too.

#### Scenario: An empty first line in a pre element

- **GIVEN** a `pre` element whose markup holds two line feeds directly after its start tag
- **WHEN** a text editor gets that element, and then gets its own result
- **THEN** each time the editor returns the `pre` element with the two line feeds

#### Scenario: One line feed after the start tag

- **GIVEN** a browser ignores one line feed directly after the start tag of a `pre` element
- **WHEN** a text editor gets a `pre` element with one line feed directly after its start tag
- **THEN** the editor returns the `pre` element with that line feed, also after a second save
- **AND** the editor of a role without `post_content_unfiltered_html` does the same
- **AND** a line feed that the markup writes as a carriage return and a line feed stays, also
  before a `code` element

#### Scenario: A line feed before an element

- **WHEN** a text editor gets a `pre` element with a line feed and then a `strong` element
- **THEN** the editor returns the line feed before the `strong` element

#### Scenario: A line feed after an element with no content at the start of a pre element

- **GIVEN** TinyMCE removes a `b` element with no content
- **WHEN** a text editor gets `<pre><b></b>`, two line feeds and a text
- **THEN** a page shows the stored `pre` element with two line feeds before that text
- **AND** a second save stores the same markup, for each role
- **AND** a paste of that markup keeps the two line feeds too
- **AND** a paste with a comment in the place of the `b` element keeps them too, after the choice to
  paste without the items

#### Scenario: A pasted pre element that writes its line feeds as character references

- **WHEN** an author pastes `<pre>&#10;&#10;abc</pre>`
- **THEN** a page shows the stored `pre` element with one line feed before that text
- **AND** the same applies on a page with a `PastePostProcess` listener, and to a `textarea` element

#### Scenario: A pre element with no line feed after its start tag

- **WHEN** a text editor gets a `pre` element whose text starts directly after its start tag
- **THEN** the editor adds no line feed

#### Scenario: A textarea element

- **WHEN** a text editor gets a `textarea` element whose markup holds two line feeds directly
  after its start tag
- **THEN** the editor returns the `textarea` element with the two line feeds

#### Scenario: A paste with a PastePostProcess listener of a page

- **GIVEN** a page that has a `PastePostProcess` listener
- **WHEN** the author pastes a `pre` element whose markup holds two line feeds directly after
  its start tag
- **THEN** the content holds the `pre` element with the two line feeds

#### Scenario: One line feed in a paste with a PastePostProcess listener

- **GIVEN** a page that has a `PastePostProcess` listener
- **WHEN** the author pastes a `pre` element whose markup holds one line feed directly after
  its start tag
- **THEN** the content holds the `pre` element with that line feed

#### Scenario: A role with no permission for markup that can run

- **GIVEN** a user whose role does not have `post_content_unfiltered_html` for the post type
- **WHEN** the content editor of a post gets a `pre` element whose markup holds two line feeds
  directly after its start tag
- **THEN** the editor returns the `pre` element with the two line feeds

#### Scenario: A line feed that is not at the start of the pre element

- **GIVEN** a `pre` element that starts with a `b` element
- **AND** the text of that `b` element starts with a line feed
- **WHEN** a text editor gets the `pre` element
- **THEN** the editor adds no line feed

#### Scenario: A marked pre element that a command changes to a paragraph

- **GIVEN** a `pre` element whose markup has one line feed directly after its start tag
- **WHEN** the author changes that element to a paragraph with a format command
- **THEN** the editor returns a `p` element with no attribute of the editor

#### Scenario: A textarea element in an svg element

- **GIVEN** a browser keeps a line feed directly after the start tag of an SVG element
- **AND** an `svg` element that holds a `textarea` element with one line feed after its start tag
- **WHEN** the editor of an administrator gets that element, and then gets its own result
- **THEN** each time the editor returns the `textarea` element with that one line feed
- **AND** a `textarea` element in an `mi` element of a `math` element in that `svg` element keeps
  its line feed too

#### Scenario: A pasted textarea element in an svg element for another role

- **GIVEN** a page with a `PastePostProcess` listener, and an editor that removes an `svg` element
- **WHEN** a user whose role is not trusted pastes an `svg` element that holds a `textarea` element
  with two line feeds after its start tag
- **THEN** the editor returns the `textarea` element with its two line feeds

#### Scenario: An undo of another change

- **GIVEN** TinyMCE keeps each undo level as the markup of its document
- **WHEN** the author changes a paragraph beside a `pre` element with an empty first line, and
  then uses the undo command and the redo command
- **THEN** each time the editor returns the `pre` element with its empty first line

#### Scenario: A reset of the form

- **GIVEN** a page that gives a text editor a `pre` element with an empty first line
- **WHEN** the author changes the content, and the form of the editor gets a reset
- **THEN** the editor returns the `pre` element with its empty first line

#### Scenario: A key that changes nothing

- **GIVEN** content with a `pre` element that has an empty first line, and with no `iframe`
  element
- **WHEN** the author presses a key that changes nothing, such as the Escape key
- **THEN** the editor fires no `change` event
- **AND** its dirty flag and its Undo button stay off
