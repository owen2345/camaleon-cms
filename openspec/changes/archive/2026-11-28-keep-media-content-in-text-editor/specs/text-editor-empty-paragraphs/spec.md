## MODIFIED Requirements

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

- **WHEN** the content holds `<![CDATA[<p></p>]]>` or `<noframes><p></p></noframes>`
- **THEN** the editor returns each of them with its text unchanged

#### Scenario: An empty paragraph in the content of a media element

- **WHEN** the content holds `<video controls><p></p><P></P></video>`
- **THEN** the editor returns the `video` element with its content unchanged

#### Scenario: Paragraph markup in an iframe element without the media plugin

- **WHEN** a text editor has no media plugin, and the content holds `<iframe><P></P></iframe>`
- **THEN** the editor returns the `iframe` element with its content unchanged

#### Scenario: A selection that holds a script and an empty paragraph

- **WHEN** a selection holds a script with `<p></p>` in its text, and an empty paragraph
- **THEN** the content of the selection holds the script with its text unchanged, and a `<br />`

## ADDED Requirements

### Requirement: The filter of the media plugin keeps an empty paragraph in media content

With the media plugin and `media_filter_html: true`, an empty paragraph in the content of an
`iframe`, `video`, `audio` or `object` element SHALL stay `<p></p>`. The filter writes this
content again, for example `<P></P>` as `<p></p>`.

#### Scenario: An empty paragraph in the content of a media element with the filter on

- **WHEN** a page gives `media_filter_html: true`, and the content holds
  `<video controls><p></p><P></P></video>`
- **THEN** the editor returns the `video` element with `<p></p><p></p>` in its content
