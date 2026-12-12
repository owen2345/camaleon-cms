# text-editor-pre-text-paste Specification

## Purpose

The paste plugin of TinyMCE writes a paste of plain text as markup, with a `br` element for each
line feed. The parser of TinyMCE then removes the indent of each line. In a `pre` element, each
line feed and each indent is content. So the TinyMCE text editors of Camaleon paste plain text
into a `pre` element as text.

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

#### Scenario: A role with no permission for markup that can run

- **GIVEN** a user whose role does not have `post_content_unfiltered_html` for the post type
- **WHEN** that user pastes plain text with three lines into a `pre` element
- **THEN** the `pre` element holds the text with its line feeds

#### Scenario: Plain text outside a pre element

- **WHEN** the author pastes plain text with three lines into a `p` element
- **THEN** the editor inserts a `br` element for each line feed, as TinyMCE does

#### Scenario: Markup in a pre element

- **WHEN** the author pastes a `span` element with two lines of text into a `pre` element
- **THEN** the editor inserts the `span` element with the rules of TinyMCE, as before
