## MODIFIED Requirements

### Requirement: The content gate refuses these kinds of markup

The content gate SHALL refuse each of these kinds of markup from an untrusted user:

- script elements
- `<iframe>`
- event-handler attributes
- script-capable URI schemes
- css the scrubber would refuse
- tags the parser drops or leaves open
- translation markers inside tags
- non-marker comments
- values beyond the parse bound

#### Scenario: Contributor saves post with SVG-based XSS

- **WHEN** a contributor saves a post with content containing
  `<svg xmlns="http://www.w3.org/2000/svg"><animate onbegin="alert(document.domain)"/></svg>`
- **THEN** the save SHALL fail with a validation error on `content`

#### Scenario: Contributor saves post with javascript URL in link

- **WHEN** a contributor saves a post with content containing `<a href="javascript:alert(1)">click</a>`
- **THEN** the save SHALL fail with a validation error on `content`

#### Scenario: Contributor saves post with event handlers on allowed tags

- **WHEN** a contributor saves post content with `<img src="x" onerror="alert(1)">`
- **THEN** the save SHALL fail with a validation error on `content` — the payload SHALL NOT be
  stripped and stored

#### Scenario: A tag that the content ends inside of, after an end tag of its name

- **WHEN** a contributor saves `</p><p title=' onclick="x()">text</p>`
- **THEN** the save SHALL fail with a validation error on `content`

#### Scenario: Such a tag with a line separator after its name

- **WHEN** a contributor saves a `p` start tag with a line separator (U+2028) after its name,
  whose quoted `title` value does not end
- **THEN** the save SHALL fail with a validation error on `content`

#### Scenario: A stray HTML comment is refused

- **WHEN** a contributor saves content containing `<!-- hidden -->` (not a translation marker)
- **THEN** the save SHALL fail with a validation error on `content`

### Requirement: The post allowlist is the sanitizer default plus structural markup

The post allowlist SHALL be the sanitizer default widened with this structural, non-executable markup
that long-form content legitimately uses:

- table elements: `table`, `thead`, `tbody`, `tfoot`, `tr`, `td`, `th`, `caption`, `col`, `colgroup`
- `figure`, `figcaption`, `u`, `s` and `hr`
- the attributes `id`, `style` (css-scrubbed), `target`, `rel`, `colspan` and `rowspan`
- `data-*` and `aria-*` attributes, admitted by shape, except a name with a dot or a name that
  starts with `data-mce-`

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
The gate SHALL also refuse a `data-*` or `aria-*` name with a dot. TinyMCE splits such a name at the
dot and reads the part after it as an attribute of its own.

#### Scenario: A media placeholder with an event handler is refused

- **WHEN** a contributor saves
  `<img data-mce-object="video" data-mce-p-onclick="x()" data-mce-p-src="a.mp4" src="/x.png">`
- **THEN** the save SHALL fail with a validation error on `content`

#### Scenario: An internal address is refused

- **WHEN** a contributor saves `<a href="/safe" data-mce-href="javascript:alert(1)">link</a>`
- **THEN** the save SHALL fail with a validation error on `content`

#### Scenario: A name that TinyMCE splits at a dot is refused

- **WHEN** a contributor saves `<p data-a.onmouseover="x()">text</p>`
- **THEN** the save SHALL fail with a validation error on `content`

#### Scenario: Other data attributes still save

- **WHEN** a contributor saves `<p data-toggle="tooltip" data-mce="x">text</p>`
- **THEN** the save SHALL succeed and the persisted content SHALL equal the authored content

#### Scenario: A trusted role is not scanned

- **WHEN** an administrator saves content with a `data-mce-` attribute
- **THEN** the save SHALL succeed and the persisted content SHALL equal the authored content

### Requirement: An attribute value with no quotes that TinyMCE splits is refused

TinyMCE ends an attribute value with no quotes at each white space character of JavaScript. It
also reads a quote in such a value as the start of a quoted value. The HTML parser does neither.
The gate SHALL refuse a start tag with an attribute value with no quotes that holds a quote. It
SHALL also refuse such a value with a white space character of JavaScript that is no HTML white
space. The gate SHALL read the source text for this rule.

#### Scenario: A no-break space in a value with no quotes is refused

- **WHEN** a contributor saves a `p` element whose start tag holds `title=a`, a no-break space
  and `onclick=x()`
- **THEN** the save SHALL fail with a validation error on `content`

#### Scenario: A quote in a value with no quotes is refused

- **WHEN** a contributor saves `<p title=a"b>c" onclick="x()">text</p>`
- **THEN** the save SHALL fail with a validation error on `content`

#### Scenario: Such a value in an attribute that the parser drops is refused

- **WHEN** a contributor saves a `p` element whose start tag holds `title=x`, then `title=a`, a
  no-break space and `onclick=x()`
- **THEN** the save SHALL fail with a validation error on `content`

#### Scenario: Another value with no quotes still saves

- **WHEN** a contributor saves `<a href=/page?id=5>link</a>`
- **THEN** the save SHALL succeed and the persisted content SHALL equal the authored content

#### Scenario: A value in quotes with such a character still saves

- **WHEN** a contributor saves a `p` element whose `title` value in quotes holds a no-break space
- **THEN** the save SHALL succeed and the persisted content SHALL equal the authored content

### Requirement: A tag that TinyMCE reads in another way is refused

TinyMCE can end a start tag at a `>` inside a value in quotes. It reads an end tag with attributes
and a DOCTYPE not in capitals as text. It also reads a start tag with `/` and more text after its
name as text. The gate SHALL refuse a tag that TinyMCE ends at another `>` than the HTML parser or
reads as text. The gate SHALL refuse a DOCTYPE that is not in capitals. The gate SHALL read the
source text for this rule.

The gate SHALL read no tag inside of a DOCTYPE in capitals.

#### Scenario: A value in quotes with no white space after it is refused

- **WHEN** a contributor saves `<p title="x"id=" onclick=x() >">text</p>`
- **THEN** the save SHALL fail with a validation error on `content`

#### Scenario: White space between such a value and the end of the tag is refused

- **WHEN** a contributor saves `<p title=" onclick=x() >" >text</p>`
- **THEN** the save SHALL fail with a validation error on `content`

#### Scenario: An end tag with attributes is refused

- **WHEN** a contributor saves `</p <p onclick=x()>>`
- **THEN** the save SHALL fail with a validation error on `content`

#### Scenario: A start tag with a solidus and more text after its name is refused

- **WHEN** a contributor saves `</p><p/title=x title="<p onclick=x()>">text</p>`
- **THEN** the save SHALL fail with a validation error on `content`

#### Scenario: A DOCTYPE that is not in capitals is refused

- **WHEN** a contributor saves `</p><!doctype <p onclick=x()>text`
- **THEN** the save SHALL fail with a validation error on `content`

#### Scenario: A tag after a DOCTYPE in capitals that holds a quote is refused

- **GIVEN** the HTML parser and TinyMCE read a DOCTYPE in capitals to the next `>`
- **WHEN** a contributor saves `</p><!DOCTYPE <p title='><p title="x"id=" onclick=x() >">text</p>'>`
- **THEN** the save SHALL fail with a validation error on `content`

#### Scenario: A value in quotes that holds a `>` still saves

- **WHEN** a contributor saves `<p title="a > b" id="c">text</p>`
- **THEN** the save SHALL succeed and the persisted content SHALL equal the authored content

#### Scenario: A DOCTYPE in capitals still saves

- **WHEN** a contributor saves `<!DOCTYPE html><p>text</p>`
- **THEN** the save SHALL succeed and the persisted content SHALL equal the authored content

### Requirement: A numeric character reference that TinyMCE reads in another way is refused

TinyMCE reads all ASCII letters and digits after `&#` as one numeric character reference, and
takes the number at their start. So it reads `&#106q;` as `j`, and the HTML parser reads `jq;`.
TinyMCE also reads a number that is no character in another way. The gate SHALL refuse an
attribute value with a reference whose letters and digits are not only a number, or whose number
is no character. The gate SHALL read the source text for this rule.

#### Scenario: A reference that TinyMCE reads as the start of a script URL is refused

- **WHEN** a contributor saves `<a href="&#106q;avascript:alert(1)">link</a>`
- **THEN** the save SHALL fail with a validation error on `content`

#### Scenario: A reference with no number is refused

- **WHEN** a contributor saves `<p title="a&#q;b">text</p>`
- **THEN** the save SHALL fail with a validation error on `content`

#### Scenario: A reference to a number above U+10FFFF is refused

- **GIVEN** TinyMCE reads `&#10659840;` as `j` and a lone surrogate, and the HTML parser reads
  U+FFFD
- **WHEN** a contributor saves `<p title="&lt;&#10659840; onmouseover=alert(1)&gt;">text</p>`
- **THEN** the save SHALL fail with a validation error on `content`

#### Scenario: A reference to the number 0 or to a surrogate is refused

- **WHEN** a contributor saves `<p title="a&#0;b">text</p>` or `<p title="a&#xD800;b">text</p>`
- **THEN** the save SHALL fail with a validation error on `content`

#### Scenario: Such a reference in an attribute that the parser drops is refused

- **WHEN** a contributor saves `<a href="/safe" href="&#106q;avascript:alert(1)">link</a>`
- **THEN** the save SHALL fail with a validation error on `content`

#### Scenario: A reference that is only the number of a character still saves

- **WHEN** a contributor saves `<p title="&#106;&#x6a; a&#106 b">text</p>`
- **THEN** the save SHALL succeed and the persisted content SHALL equal the authored content

#### Scenario: Such a reference in the text of an element still saves

- **WHEN** a contributor saves `<p>it&#8217s</p>`
- **THEN** the save SHALL succeed and the persisted content SHALL equal the authored content

### Requirement: A named character reference that TinyMCE reads in another way is refused

The HTML standard has names that need no `;`, such as `lt`. In an attribute value, the HTML parser
keeps `&ltp;` as written, and TinyMCE reads `<p;`. The gate SHALL refuse an attribute value with
`&`, such a name, more letters or digits, and `;`. The gate SHALL NOT refuse a named reference of
the standard for this reason, such as `&notin;`. The gate SHALL read the source text for this
rule.

#### Scenario: A reference that TinyMCE reads as a tag-open is refused

- **GIVEN** the gate refuses the value `&lt;p; onmouseover=alert(1)&gt;` in a `title` attribute
- **WHEN** a contributor saves `<p title="&ltp; onmouseover=alert(1)&gt;">text</p>`
- **THEN** the save SHALL fail with a validation error on `content`

#### Scenario: A reference that TinyMCE reads as another character is refused

- **WHEN** a contributor saves `<p title="&notit; a">text</p>`
- **THEN** the save SHALL fail with a validation error on `content`

#### Scenario: Such a named reference in an attribute that the parser drops is refused

- **WHEN** a contributor saves `<p title="a" title="&ltp; b">text</p>`
- **THEN** the save SHALL fail with a validation error on `content`

#### Scenario: A longer reference of the standard still saves

- **WHEN** a contributor saves `<p title="&notin; &ltimes;">text</p>`
- **THEN** the save SHALL succeed and the persisted content SHALL equal the authored content

#### Scenario: A name with no `;` after its letters and digits still saves

- **WHEN** a contributor saves `<a href="/p?a=1&copy=2" title="a &lt b">link</a>`
- **THEN** the save SHALL succeed and the persisted content SHALL equal the authored content

#### Scenario: Such a named reference in the text of an element still saves

- **WHEN** a contributor saves `<p>&ltp; text</p>`
- **THEN** the save SHALL succeed and the persisted content SHALL equal the authored content

### Requirement: An attribute value with U+FEFF is refused

TinyMCE removes each U+FEFF character from the markup at a save in a text editor. So the editor
stores another attribute value than the one that the gate read. The gate SHALL refuse an attribute
value that holds U+FEFF, as a character or as a character reference. The gate SHALL read the
parsed value for this rule. The parse holds the first of two attributes with one name. The gate
SHALL NOT refuse U+FEFF in the text of an element for this reason.

#### Scenario: U+FEFF in a script scheme is refused

- **WHEN** a contributor saves `<a href="java&#65279;script:alert(1)">link</a>`
- **THEN** the save SHALL fail with a validation error on `content`

#### Scenario: U+FEFF after a `<` in a value is refused

- **GIVEN** the gate refuses the value `&lt;img src=x onerror=alert(1)&gt;` in a `title` attribute
- **WHEN** a contributor saves `<a title="&lt;&#65279;img src=x onerror=alert(1)&gt;">link</a>`
- **THEN** the save SHALL fail with a validation error on `content`

#### Scenario: U+FEFF in a plain value is refused

- **WHEN** a contributor saves a `p` element whose `title` value holds `a`, U+FEFF and `b`
- **THEN** the save SHALL fail with a validation error on `content`

#### Scenario: U+FEFF in the text of an element still saves

- **GIVEN** TinyMCE writes each `<` of a text as a reference
- **WHEN** a contributor saves a `p` element whose text holds `&lt;`, U+FEFF and `script&gt;`
- **THEN** the save SHALL succeed and the persisted content SHALL equal the authored content

### Requirement: The gate reads a style value as a CSS parser reads it

The gate SHALL read a `style` value as a CSS parser reads it. TinyMCE writes each style value
again at a save in a text editor, and it reads some CSS in another way. An example is a hex escape
such as `\3b`, which TinyMCE decodes after it splits the declarations. The gate SHALL NOT refuse a
value for that reason. So a save by a trusted role in a text editor can store a declaration that
the gate refuses (a known limit).

#### Scenario: A style value with a CSS hex escape still saves

- **GIVEN** Loofah 2.25.3 or later, which keeps a CSS escape as written
- **WHEN** a contributor saves `<p style="font-family: a\3b position\3a fixed">text</p>`
- **THEN** the save SHALL succeed and the persisted content SHALL equal the authored content
