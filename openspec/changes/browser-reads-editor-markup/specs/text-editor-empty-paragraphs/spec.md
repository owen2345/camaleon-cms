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
