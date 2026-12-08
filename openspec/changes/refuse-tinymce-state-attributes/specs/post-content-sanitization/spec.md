## MODIFIED Requirements

### Requirement: The post allowlist is the sanitizer default plus structural markup

The post allowlist SHALL be the sanitizer default widened with this structural, non-executable markup
that long-form content legitimately uses:

- table elements: `table`, `thead`, `tbody`, `tfoot`, `tr`, `td`, `th`, `caption`, `col`, `colgroup`
- `figure`, `figcaption`, `u`, `s` and `hr`
- the attributes `id`, `style` (css-scrubbed), `target`, `rel`, `colspan` and `rowspan`
- `data-*` and `aria-*` attributes, admitted by shape, except a name that starts with `data-mce-`

#### Scenario: Contributor's table markup is preserved

- **WHEN** a contributor saves post content containing
  `<table><thead><tr><th>H</th></tr></thead><tbody><tr><td colspan="2">cell</td></tr></tbody></table>`
- **THEN** the save SHALL succeed and the persisted content SHALL equal the authored content exactly

#### Scenario: Contributor's layout attributes survive but script vectors do not

- **WHEN** a contributor saves `<p id="lead" style="color:red">t</p><a href="/x" target="_blank" rel="noopener">l</a>`
- **THEN** the save SHALL succeed and the persisted content SHALL equal the authored content
  exactly, css whitespace included
- **AND WHEN** the same content additionally carries an `onclick` attribute
- **THEN** the save SHALL fail with a validation error — no stripped variant SHALL be stored

## ADDED Requirements

### Requirement: A TinyMCE state attribute is refused

The gate SHALL refuse each attribute whose name starts with `data-mce-`, in any case. A save in a
TinyMCE text editor writes some of these attributes back as an element, an attribute or content.

#### Scenario: A media placeholder with an event handler is refused

- **WHEN** a contributor saves
  `<img data-mce-object="video" data-mce-p-onclick="x()" data-mce-p-src="a.mp4" src="/x.png">`
- **THEN** the save SHALL fail with a validation error on `content`

#### Scenario: An internal address is refused

- **WHEN** a contributor saves `<a href="/safe" data-mce-href="javascript:alert(1)">link</a>`
- **THEN** the save SHALL fail with a validation error on `content`

#### Scenario: Other data attributes still save

- **WHEN** a contributor saves `<p data-toggle="tooltip" data-mce="x">text</p>`
- **THEN** the save SHALL succeed and the persisted content SHALL equal the authored content

#### Scenario: A trusted role is not scanned

- **WHEN** an administrator saves content with a `data-mce-` attribute
- **THEN** the save SHALL succeed and the persisted content SHALL equal the authored content
