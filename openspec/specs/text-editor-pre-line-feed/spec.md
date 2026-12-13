# text-editor-pre-line-feed Specification

## Purpose

A browser ignores one line feed directly after the start tag of a `pre`, `textarea` or `listing`
element. TinyMCE writes the text of such an element as its document holds it. So a save in a text
editor removed one line feed from the start of that text. The TinyMCE text editors of Camaleon
keep that line feed.

## Requirements

### Requirement: A text editor keeps a line feed at the start of a pre element

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`, for each role. The text of a `pre`, `textarea` or `listing` element
can start with a line feed. The editor SHALL then write one more line feed at the start of that
element. A paste that the paste plugin reads back from a document of its own SHALL keep that line
feed too.

#### Scenario: An empty first line in a pre element

- **GIVEN** a `pre` element whose markup holds two line feeds directly after its start tag
- **WHEN** a text editor gets that element, and then gets its own result
- **THEN** each time the editor returns the `pre` element with the two line feeds

#### Scenario: One line feed after the start tag, for a role that is not trusted

- **GIVEN** a browser shows a `pre` element with one line feed and `abc` as `abc`
- **WHEN** the editor of a role without `post_content_unfiltered_html` gets that `pre` element
- **THEN** the editor returns the `pre` element with no line feed before `abc`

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
- **WHEN** an administrator pastes a `pre` element whose markup holds one line feed directly
  after its start tag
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
