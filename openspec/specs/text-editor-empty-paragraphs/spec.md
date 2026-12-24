# text-editor-empty-paragraphs Specification

## Purpose

The TinyMCE text editors of Camaleon write an empty paragraph as a line break. The rule must change
elements only. The text of a script or a comment holds markup as text, and that text must not change.
An insert can leave an empty paragraph at the end of the content. The editors do not store it, unless
it has an `id` attribute or the insert itself ends with an empty `p` element.

## Requirements

### Requirement: A text editor writes an empty paragraph as a line break

A TinyMCE text editor that takes the settings of `cama_get_tinymce_settings` SHALL write each
paragraph that has no attributes and no content as `<br />`. This also applies to a paragraph that
the editor empties, for example when it removes a last `br`. A paragraph that still has an
attribute or content after the changes of the editor SHALL stay a paragraph.
A paragraph with no content or only one space SHALL give an empty string when it is all the
content of the editor, whatever its attributes.

#### Scenario: An empty paragraph between two paragraphs

- **WHEN** the content is `<p>a</p><p></p><p>b</p>`
- **THEN** the editor returns `<p>a</p>`, `<br />` and `<p>b</p>`, each on its own line

#### Scenario: A paragraph with only a line break, a space or an empty element

- **WHEN** the content holds `<p><br></p>`, `<p> </p>` or `<p><strong></strong></p>`
- **THEN** the editor returns a `<br />` for each of these paragraphs

#### Scenario: A paragraph that the editor empties after it parses the content

- **WHEN** the content holds a paragraph whose only attribute or content is internal to the editor,
  for example `class="mce-item-x"` or a bookmark
- **THEN** the editor returns a `<br />` for that paragraph

#### Scenario: An empty paragraph in a block

- **WHEN** the content is `<div><p></p></div>`
- **THEN** the editor returns the `div` with one `<br />`

#### Scenario: A paragraph with an attribute or content stays

- **WHEN** the content holds `<p class="x"></p>`, `<p>&nbsp;</p>`, `<p><br><br></p>` or
  `<p><span></span></p>`
- **THEN** the editor returns each of these paragraphs as a paragraph

#### Scenario: All the content is one empty paragraph

- **WHEN** the content is only `<p></p>`, `<p class="x"></p>` or `<p>&nbsp;</p>`
- **THEN** the editor returns an empty string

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

### Requirement: The empty paragraph rule keeps markup that the editor keeps as text

The rule for empty paragraphs SHALL change elements only. The text of a script, a comment or a
`noscript` element SHALL come back unchanged, also with `<p></p>` or `<P></P>` in it. With the
media plugin and `media_filter_html: false`, the content of an `iframe`, `video`, `audio` or
`object` element SHALL also come back unchanged. This does not apply after a resize or an edit in
the media dialog, or when an ancestor has a `data-ephox-embed-iri` attribute. This applies also to
a selection.

#### Scenario: Paragraph markup in the text of a script

- **WHEN** a text editor keeps scripts, and the content holds `<script>el.innerHTML = '<p></p>';</script>`
- **THEN** the editor returns the script with its text unchanged

#### Scenario: Paragraph markup in the text of a comment

- **WHEN** the content is `<!--<p></p>-->`
- **THEN** the editor returns the comment with its text unchanged

#### Scenario: Paragraph markup in the content of a noscript element

- **WHEN** the content holds `<noscript><p></p></noscript>`
- **THEN** the editor returns the `noscript` element with its content unchanged

#### Scenario: Paragraph markup in a CDATA section or a noframes element

- **WHEN** the content holds `<noframes><p></p></noframes>`, or `<![CDATA[<p></p>]]>` in the editor
  of a role that is not trusted
- **THEN** the editor returns each of them with its text unchanged
- **AND** the editor of a trusted role ends that CDATA section at its first `>`, as a browser does

#### Scenario: An empty paragraph in the content of a media element

- **WHEN** the content holds `<video controls><p></p><P></P></video>`
- **THEN** the editor returns the `video` element with its content unchanged

#### Scenario: Paragraph markup in an iframe element without the media plugin

- **WHEN** a text editor has no media plugin, and the content holds `<iframe><P></P></iframe>`
- **THEN** the editor returns the `iframe` element with its content unchanged

#### Scenario: A selection that holds a script and an empty paragraph

- **WHEN** a selection holds a script with `<p></p>` in its text, and an empty paragraph
- **THEN** the content of the selection holds the script with its text unchanged, and a `<br />`

### Requirement: The filter of the media plugin keeps an empty paragraph in media content

With the media plugin and `media_filter_html: true`, an empty paragraph in the content of an
`iframe`, `video`, `audio` or `object` element SHALL stay `<p></p>`. The filter writes this
content again, for example `<P></P>` as `<p></p>`.

#### Scenario: An empty paragraph in the content of a media element with the filter on

- **WHEN** a page gives `media_filter_html: true`, and the content holds
  `<video controls><p></p><P></P></video>`
- **THEN** the editor returns the `video` element with `<p></p><p></p>` in its content
