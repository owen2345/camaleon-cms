# Spec Delta

## ADDED Requirements

### Requirement: The text editor of a trusted role keeps a comment that starts with [CDATA[ hidden

This requirement applies to each TinyMCE text editor with the settings of `cama_get_tinymce_settings`. A
browser reads `<![CDATA[x]]>` as a comment in an element of HTML, and as text in an element of SVG or
MathML. The editor of a trusted role SHALL store a comment that starts with `[CDATA[` as a CDATA section
only in an element of HTML. It SHALL do so only when the text of the comment ends with `]]` and holds no
`>`. In each other case, it SHALL store a comment.

#### Scenario: A section in a formatting element in a foreignObject element

- **WHEN** the editor of an administrator gets
  `<svg><foreignObject><b><![CDATA[x]]></b></foreignObject></svg>`
- **THEN** the editor returns the section in a `strong` element, and a page does not show `x`
- **AND** a second save returns the same markup

#### Scenario: A comment in an svg element, with a ">" or with no "]]" at its end

- **WHEN** the editor of an administrator gets `<svg><text><!--[CDATA[x]]--></text></svg>`
- **OR** it gets `<p><!--[CDATA[a>b]]--></p>`
- **OR** it gets `<p><!--[CDATA[x--></p>`
- **THEN** the editor returns the comment as written

#### Scenario: A section that a browser reads as text

- **WHEN** the editor of an administrator gets `<svg><text><![CDATA[x]]></text></svg>`
- **THEN** the editor returns the section as written, and a page shows `x`
- **AND** the editor of a role that is not trusted keeps the rules of TinyMCE for each such input
