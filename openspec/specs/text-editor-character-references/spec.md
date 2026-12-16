# text-editor-character-references Specification

## Purpose

TinyMCE reads some character references in another way than a browser, such as a name with no
`;`. So a save in a text editor stored another value than the one that the page showed. The
TinyMCE text editors of Camaleon read each character reference as a browser reads it.

## Requirements

### Requirement: A text editor reads a character reference as a browser reads it

This requirement applies to each TinyMCE text editor with the `setup` of
`cama_get_tinymce_settings`. TinyMCE reads some character references in another way than a
browser. Before TinyMCE reads content, the editor SHALL write each attribute value, and each text
between two tags, that TinyMCE reads in another way. The new form SHALL give TinyMCE the value
that a browser reads. The editor SHALL NOT change other markup. This also applies to an insert at
the caret and to a paste.

#### Scenario: A name with no `;` in an attribute value

- **GIVEN** a browser reads `&amp` before a space as `&`, and TinyMCE reads it as text
- **WHEN** the content is `<p title="Tom &amp Jerry">t</p>`
- **THEN** the editor returns `<p title="Tom &amp; Jerry">t</p>`

#### Scenario: A name with no `;` in the address of a link

- **WHEN** the content is `<p><a href="?a=1&reg#top">l</a></p>`
- **THEN** the editor returns `<p><a href="?a=1&reg;#top">l</a></p>`

#### Scenario: A name before `=` in a query string

- **GIVEN** a browser and TinyMCE read `&copy` before `=` in an attribute value as text
- **WHEN** the content is `<p><a href="/p?a=1&copy=2">l</a></p>`
- **THEN** the editor returns `<p><a href="/p?a=1&amp;copy=2">l</a></p>`

#### Scenario: Names with no `;` in the text of an element

- **WHEN** the content is `<p>a &lt b &copy c &amp d</p>`
- **THEN** the editor returns `<p>a &lt; b &copy; c &amp; d</p>`

#### Scenario: Letters after the number of a numeric reference

- **GIVEN** TinyMCE reads `&#8217s` as the character alone
- **WHEN** the content is `<p title="it&#8217s">it&#8217s</p>`
- **THEN** the editor returns `<p title="it&rsquo;s">it&rsquo;s</p>`

#### Scenario: A numeric reference that TinyMCE reads as the start of a script URL

- **GIVEN** a browser reads `&#106q;` as `jq;`, and TinyMCE reads `j`
- **WHEN** the content is `<p><a href="&#106q;avascript:void(0)">l</a></p>`
- **THEN** the editor returns `<p><a href="jq;avascript:void(0)">l</a></p>`

#### Scenario: A reference to the number 0

- **GIVEN** a browser reads `&#0;` as U+FFFD, and TinyMCE reads U+0000
- **WHEN** the content is `<p title="a&#0;b">a&#0;b</p>`
- **THEN** the editor returns that paragraph with U+FFFD in the place of each reference

#### Scenario: The character U+0000 in a text

- **GIVEN** a text holds `&am`, the character U+0000 and `p; x &amp y`
- **WHEN** the content is a paragraph with that text
- **THEN** the editor returns `<p>&amp;amp; x &amp; y</p>`

#### Scenario: A named reference that TinyMCE reads as a `<`

- **GIVEN** a browser keeps `&ltp;` in an attribute value as written, and TinyMCE reads `<p;`
- **WHEN** the content is `<p title="&ltp; a">t</p>`
- **THEN** the editor returns `<p title="&amp;ltp; a">t</p>`

#### Scenario: A value in single quotes and a value with no quotes

- **WHEN** the content is `<p title='a &amp b' lang=x&amp>t</p>`
- **THEN** the editor returns `<p title="a &amp; b" lang="x&amp;">t</p>`

#### Scenario: Content with references that TinyMCE and a browser read in the same way

- **WHEN** the content is `<p title="caf&eacute; &amp; b">a &amp; b&nbsp;&copy; &rsquo;</p>`
- **THEN** the editor returns that content as written

#### Scenario: A paragraph that `insertContent` puts at a caret in a paragraph

- **GIVEN** the content is `<p>abc</p>`, and the caret is after the `a`
- **WHEN** `insertContent` puts `<p title="Tom &amp Jerry">t</p>` there
- **THEN** the editor returns the paragraph with the `title` value `Tom &amp; Jerry`

#### Scenario: Content that ends inside an end tag

- **GIVEN** the parser of TinyMCE reads `</p` at the end of the content as an end tag
- **WHEN** the content is `<p>x &amp y</p`
- **THEN** the editor returns `<p>x &amp; y</p>`

#### Scenario: The content of a video element

- **GIVEN** the editor reads the content of a `video` element as raw text
- **WHEN** the content is a `video` element with `<source src="/a.mp4?x=1&copy" type="video/mp4" />`
- **THEN** the editor returns that content as written

#### Scenario: An editor of a page that gives its own `setup` (a known limit)

- **GIVEN** the page gives its own `setup` to `cama_get_tinymce_settings`
- **WHEN** the content is `<p title="Tom &amp Jerry">t</p>`
- **THEN** the editor returns `<p title="Tom &amp;amp Jerry">t</p>`

#### Scenario: A paste

- **GIVEN** the paste plugin reads a paste with a parser of its own
- **WHEN** the paste command pastes `<p title="Tom &amp Jerry">t</p>`
- **THEN** the content holds the paragraph with the `title` value `Tom &amp; Jerry`

#### Scenario: A paste event with only markup of p elements

- **GIVEN** the paste plugin reads markup with only `p`, `div`, `span` and `br` tags as plain
  text
- **WHEN** a paste event gives only the markup `<p>x &#8217s y</p>`
- **THEN** the content holds `x &rsquo;s y`, with the letter `s`

#### Scenario: A paste of a video element (a known limit)

- **WHEN** the paste command pastes a `video` element that holds
  `<source src="/a.mp4" title="Tom &amp Jerry">`
- **THEN** the content holds the `source` element with the `title` value `Tom &amp;amp Jerry`

#### Scenario: A reference to a carriage return (a known limit)

- **GIVEN** TinyMCE writes the carriage return of `&#13;` as a character, and the document of the
  editor reads that character as a line feed
- **WHEN** the content is `<p title="a&#13;b">t</p>` and `<pre>c&#13;d</pre>`
- **THEN** the editor returns both elements with a line feed in the place of each reference

### Requirement: A text editor leaves content as written when its change gives TinyMCE other tags

This requirement is an exception to the requirement above, for the same editors. After the change
of a character reference, the parser of TinyMCE can read other tags or attribute names than
before. The editor SHALL then leave the whole content as written.

#### Scenario: A change that gives TinyMCE other attribute names

- **GIVEN** TinyMCE reads `&#45type` as `-`, and removes the `href` of a tag that holds the text
  `data-mce-type`
- **WHEN** the content is `<p title="Tom &amp Jerry"><a href="/x" title="data-mce&#45type">l</a></p>`
- **THEN** the editor returns `<p title="Tom &amp;amp Jerry"><a href="/x" title="data-mce-">l</a></p>`
