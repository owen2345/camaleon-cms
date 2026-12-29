# text-editor-trusted-markup Specification

## Purpose

The save scan lets some roles store markup that can run. The TinyMCE text editor of such a role
keeps that markup: each element, each attribute and each script URL. The editor of another role
keeps the rules of TinyMCE, except where a requirement gives another rule.

## Requirements

### Requirement: The text editor of a trusted role keeps each element, attribute and script URL

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. A trusted role is a role that the save scan lets store unfiltered
markup in the field of the editor. The editor of such a role SHALL return each element, each
attribute and each script URL of its content. This SHALL apply to content that a page loads, an
author writes or a script inserts. The exceptions are an element with no content and no attribute,
and a `plaintext` element of HTML.

#### Scenario: Markup that TinyMCE removes by default

- **GIVEN** content with an `img` element that has an `onerror` attribute, and a `script` element
- **AND** an `a` element with a `javascript:` URL, and a `td` element with an `onclick` attribute
- **WHEN** the editor of an administrator gets that content
- **THEN** the editor returns each of them

#### Scenario: Elements that the editor of another role removes

- **GIVEN** content with a `style` element, and an `svg` element with a `use` element
- **AND** a custom element, and an `iframe` element with a `srcdoc` attribute
- **WHEN** the editor of an administrator gets that content
- **THEN** the editor returns each of them

#### Scenario: A font element in an svg element

- **GIVEN** TinyMCE writes a `font` element as a `span` element, and a browser moves a `span`
  element out of an `svg` element
- **AND** an `svg` element with a `font` element that has no `color`, `face` or `size` attribute, and
  then a `g` element
- **WHEN** the editor of an administrator gets that `svg` element
- **THEN** the editor returns the `font` element and the `g` element in the `svg` element
- **AND** a `font` element outside an `svg` or `math` element still becomes a `span` element
- **AND** a `font` element with two `style` attributes in an `svg` element keeps the first one

#### Scenario: The text data-mce-type in a start tag

- **GIVEN** TinyMCE removes the URL attributes and the `on*` attributes of an element whose
  start tag holds the text `data-mce-type`
- **WHEN** the editor of an administrator gets an `a` element with an `href` attribute, an
  `onclick` attribute and `title="the data-mce-type attribute"`
- **THEN** the editor returns each attribute, also after a second save
- **AND** a paste of that element shows the `onclick` attribute in the dialog box

#### Scenario: An element with a data-mce-type attribute

- **GIVEN** TinyMCE gives its own elements a `data-mce-type` attribute with the value `bookmark`
  or `format-caret`
- **WHEN** the editor of an administrator gets an `a` element with an `href` attribute, an
  `onclick` attribute and `data-mce-type="foo"`
- **THEN** the editor returns the element with its `href` and `onclick` attributes, and without
  the `data-mce-type` attribute
- **AND** an element with `data-mce-type="bookmark"` is an element of TinyMCE, as before

#### Scenario: An href or src attribute with an empty value

- **GIVEN** TinyMCE removes an `href` or `src` attribute with an empty value at each save
- **WHEN** the editor of an administrator gets an `a` element with `href=""` and an `onclick`
  attribute, and an `img` element with `src=""`
- **THEN** the editor returns each element with its empty attribute, also after a second save

#### Scenario: An empty named anchor with an empty href attribute

- **GIVEN** the anchor plugin of TinyMCE gives an empty named anchor a `contenteditable` attribute
  in the document of the editor
- **WHEN** the editor of an administrator gets an `a` element with an `id` attribute, `href=""`
  and no content
- **THEN** the editor returns that element as written, with no `contenteditable` attribute

#### Scenario: An attribute of the author with the name of an editor mark

- **GIVEN** the editor gives some elements of its document a `data-cama-block`, `data-cama-root`,
  `data-cama-rest`, `data-cama-class`, `data-cama-lf` or `data-mce-bookmark` attribute
- **AND** the value of such an attribute starts with `cama-mark-` and lower-case letters and digits
- **WHEN** the editor of an administrator gets an element with one of those attributes and the value
  `hero`
- **THEN** the editor returns the element with that attribute and that value, for each of the names
- **AND** the editor returns the value `hero` also after it put its own mark on that element

#### Scenario: A style attribute that holds no declaration (an exception)

- **GIVEN** TinyMCE writes each `style` attribute again, from the declarations that it reads
- **WHEN** the editor of an administrator gets a `p` element with `style=""`, and one with a
  `style` value that holds no declaration
- **THEN** the editor returns each `p` element with no `style` attribute

#### Scenario: An empty class attribute of a table or of an a element with no href

- **GIVEN** TinyMCE keeps a class of its own on a `table` element, and on an `a` element with no
  `href` value, in its document
- **AND** TinyMCE removes an empty `class` attribute from a `table` element, and from an `a`
  element with no `href` value
- **WHEN** the editor of an administrator gets a `table` element with `class=""`, and an `a`
  element with `class=""` and no `href` attribute
- **THEN** the editor returns each of the two elements with `class=""`, in the same place
- **AND** the editor returns a `p` element with `class=""` as written
- **AND** the editor of another role returns the `table` element with `class=""` too

#### Scenario: A custom element that a plugin adds to the schema

- **GIVEN** a plugin that adds a custom element to the schema of the editor after the setup of
  Camaleon
- **WHEN** the editor of an administrator gets that custom element with a `class` attribute
- **THEN** the editor returns the element with its attribute

#### Scenario: A child rule that a plugin adds in a listener

- **GIVEN** a plugin that calls `schema.addValidChildren` in a node filter of `editor.parser`
- **WHEN** the editor of an administrator reads content that runs that filter
- **THEN** the schema keeps that child rule after the read
- **AND** a call of `schema.addCustomElements` in a `PreProcess` listener keeps its rules too

#### Scenario: A plugin that replaces all the rules of the schema

- **GIVEN** a plugin that calls `schema.setValidElements` with a short list of elements after the
  setup of Camaleon
- **WHEN** the editor of an administrator gets a custom element that is not in that list, and an
  `img` element with an `onerror` attribute
- **THEN** the editor returns each of them, with its attributes

#### Scenario: An element that a plugin adds with a list of attributes

- **GIVEN** a plugin calls `schema.addValidElements` with a list of attributes for an element,
  after the setup of the editor
- **WHEN** the editor of an administrator gets that element with an attribute outside the list
- **THEN** the editor returns the element with each attribute
- **AND** an element of a rule with a wildcard in its name, such as `x-*[foo]`, keeps each
  attribute too

#### Scenario: A role with the post content permission

- **GIVEN** a user whose role has `post_content_unfiltered_html` for the post type
- **WHEN** the content editor of a post of that post type gets an `img` element with an `onerror`
  attribute
- **THEN** the editor returns the attribute

#### Scenario: Markup that a script inserts at the caret

- **WHEN** a script inserts a `script` element and an `img` element with an `onerror` attribute
  into the editor of an administrator
- **THEN** the editor returns both

#### Scenario: The last block of the markup that a script inserts

- **GIVEN** markup with two `p` elements, where the last one holds only an `i` element with a
  `class` attribute and no content
- **WHEN** a script inserts that markup into the editor of an administrator
- **THEN** the editor returns both `p` elements, and the last one holds the `i` element

#### Scenario: An insert into a form with a control that has the name of a method

- **GIVEN** a `form` element that holds text and a control with the name `getElementsByTagName`
- **WHEN** a script inserts markup into that text, in the editor of an administrator
- **THEN** the editor returns the `form` element with the markup in its text

#### Scenario: A page that turns the filter of the media plugin on

- **GIVEN** a page that gives `media_filter_html: true` to `cama_get_tinymce_settings`
- **WHEN** the editor of an administrator gets a `video` element whose content holds a `script`
  element and an `onerror` attribute
- **THEN** the editor removes the `script` tags and the `onerror` attribute, as the
  `text-editor-media-content` spec says

#### Scenario: A page that turns the URL filter of TinyMCE on

- **GIVEN** a page that gives `allow_script_urls: false` to `cama_get_tinymce_settings`
- **WHEN** the editor of an administrator gets an `a` element with a `javascript:` URL
- **THEN** the editor removes that URL, as the `text-editor-repeated-attributes` spec says

#### Scenario: A page that gives element settings of TinyMCE

- **GIVEN** a page that gives `invalid_elements: 'em'`, `valid_elements: 'p,strong'` and
  `valid_children: '-p[strong]'` to `cama_get_tinymce_settings`
- **WHEN** the editor of an administrator gets `<p>a <em>b</em> <strong>c</strong></p>`
- **THEN** the editor returns that markup as written
- **AND** the editor of another role removes the `em` element, as before

#### Scenario: A rule of a page that TinyMCE still applies (an exception)

- **GIVEN** a page whose `valid_elements` setting holds `img[!src|alt]` and `strong![class]`
- **WHEN** the editor of an administrator gets an `img` element with no `src` attribute, and a
  `strong` element with no attribute
- **THEN** the editor returns no `img` element, and the text of the `strong` element alone

#### Scenario: A span element with no rule of the page (an exception)

- **GIVEN** TinyMCE gives the `span` element a rule that needs a `data-mce-type` attribute
- **AND** it does so when the settings of a page have no rule for `span`, or put it in
  `invalid_elements`
- **WHEN** the editor of an administrator gets a `span` element with a `class` attribute
- **THEN** the editor returns the text of the `span` element, and no `span` element

#### Scenario: A start tag with a ">" in a quoted value

- **GIVEN** a start tag whose last quoted value holds a `>`, with one white-space character before
  its end
- **WHEN** the editor of an administrator gets an element with that start tag and an `@click`
  attribute
- **THEN** the editor returns each attribute with its name and its whole value
- **AND** the editor returns each attribute whole also when another character directly follows a
  quoted value that holds a `>`

#### Scenario: A start tag with a ">" in a quoted value and a quote outside a quoted value

- **GIVEN** the start tag `<div a"b title="x>y" >`, in which the name `a"b` holds a quote
- **WHEN** the editor of an administrator gets an element with that start tag
- **THEN** the editor returns the attribute `a"b`, and the `title` attribute with its whole value
- **AND** the editor also returns each attribute whole for a tag with a quote in a value with no
  quotes, such as `x=a"b`

#### Scenario: A start tag with a quote in a name and no ">" in a value

- **WHEN** the editor of an administrator gets `<i "q" @b>x</i>`, which TinyMCE read as text
- **THEN** the editor returns an `i` element with the attributes `"q"` and `@b`, as a browser
  reads it
- **AND** the editor returns 5,000 such elements in a few seconds

#### Scenario: A start tag with a quote in a value with no quotes

- **GIVEN** the content `<div x=a"b>t</div><p>u "v" w</p>`, in which TinyMCE reads a quoted value
  from the first quote to the second
- **WHEN** the editor of an administrator gets that content
- **THEN** the editor returns the `div` element with the attribute `x="a&quot;b"`, and the `p`
  element after it

#### Scenario: A start tag with a quote in a name and a quote in a value with no quotes

- **GIVEN** the content `<div a'b n=x"y>z" w>text</div>`, in which TinyMCE read the two quotes as
  one quoted value after the name got its new name
- **WHEN** the editor of an administrator gets that content
- **THEN** the editor returns the `div` element with the attributes `a'b` and `n="x&quot;y"`
- **AND** the text `z" w>text` stays the text of that element

#### Scenario: A start tag with a "/" directly after the name of its element

- **GIVEN** a browser reads a `/` directly after the name of the element as white space, unless
  the tag ends there
- **WHEN** the editor of an administrator gets `<div/class="k">t</div>`, which TinyMCE read as
  text
- **THEN** the editor returns a `div` element with the `class` attribute and the text `t`
- **AND** the editor of a role with no keep button returns the same markup

#### Scenario: A start tag with a "/" directly before its end

- **GIVEN** a browser ignores a `/` before the end of the start tag of an element that is not
  void, and keeps the element open
- **WHEN** the editor of an administrator gets `<p><i class="fa fa-check" /> Done</p>`
- **THEN** the editor returns `<p><i class="fa fa-check"> Done</i></p>`, as a browser reads it
- **AND** a `br` element, and a `path` element in an `svg` element, end at that `/` as before
- **AND** the editor of a role with no keep button returns the same markup

#### Scenario: Thousands of start tags with that "/"

- **GIVEN** Chrome keeps 512 open elements at most
- **WHEN** the editor of an administrator gets a paragraph with 6,000 `i` start tags with that
  `/`, each with a text after it
- **THEN** the editor returns the content with no error
- **AND** past 512 open elements, the editor returns the elements that a browser makes, which
  puts each later element into the element at that limit
- **AND** the editor of a role with no keep button returns the content with no error too
- **AND** in that editor, past 512 open elements, such a tag keeps the rule of TinyMCE
- **AND** there, an element that the next start tag ends, such as a `p` element with no end tag,
  does not count for that number

#### Scenario: A "/" in an HTML element that is in an svg or math element

- **GIVEN** a part of an `svg` or `math` element can hold HTML, such as a `foreignObject` or an
  `mtext` element
- **WHEN** the editor of an administrator gets a `foreignObject` element with
  `<div class="a" />`, a text and `</div>`
- **THEN** the editor returns the `div` element with that text in it, as a browser reads it
- **AND** a `path` element after the `foreignObject` element ends at the `/` of its start tag
- **AND** text in the value of another attribute gives an `annotation-xml` element no `encoding`
  attribute

#### Scenario: An SVG element with a "/" in a value

- **GIVEN** TinyMCE ends an element at the first `/` in the attributes of its start tag, and
  only when that `/` is their last character
- **WHEN** the editor of an administrator gets an `svg` element with
  `<use xlink:href="/s.svg#a"/>` and then `<use xlink:href="/s.svg#b"/>`
- **THEN** the editor returns the two `use` elements one after the other, as a browser reads
  them
- **AND** an SVG element stays open when its last value has no quotes and ends with a `/`, as
  for a browser

#### Scenario: An SVG element with a raw text name that ends at a "/"

- **GIVEN** TinyMCE reads the content of a `title` element as raw text
- **WHEN** the editor of an administrator gets an `svg` element with `<title/>` and a `path`
  element, and then a paragraph
- **THEN** the editor returns an empty `title` element, the `path` element and the paragraph, as
  a browser reads them

#### Scenario: A character after the value that is white space only for TinyMCE

- **GIVEN** a start tag in which U+00A0 follows a quoted value that holds a `>`
- **AND** an attribute after that character
- **WHEN** the editor of an administrator gets an element with that start tag
- **THEN** the editor returns each attribute with its whole value
- **AND** the name of the second attribute starts with U+00A0, as a browser reads it

#### Scenario: A value with no quotes that holds such a character

- **GIVEN** a browser ends a value with no quotes only at a white-space character of HTML
- **WHEN** the editor of an administrator gets an `a` element whose `href` value has no quotes
  and holds U+00A0
- **THEN** the editor returns the `href` attribute with the whole value

#### Scenario: An element name that holds a character such as U+00A0

- **GIVEN** a browser ends the name of an element only at a white-space character of HTML
- **AND** TinyMCE also ended it at a character such as U+00A0, and read the rest as attributes
- **WHEN** the editor of an administrator gets a start tag whose name holds U+00A0 and then the
  text `onerror=x(1)`
- **THEN** the editor returns one element with that whole name, and with no `onerror` attribute
- **AND** the document of the editor holds no element with a handler

#### Scenario: A paste of an element whose name also holds the text data-mce-type

- **GIVEN** a start tag whose name holds U+00A0, the text `data-mce-type` and then the text
  `onmouseover=x`
- **WHEN** an administrator pastes an element with that start tag and takes the default choice
- **THEN** the content holds one element with that whole name, and no `onmouseover` attribute

#### Scenario: A start tag with a ">" in a quoted value and a data-mce-type attribute

- **GIVEN** the editor removes a `data-mce-type` attribute of the content
- **WHEN** the editor of an administrator gets `<span title="a>b" data-mce-type="c">`
- **THEN** the editor returns the `span` element with the whole `title` value
- **AND** a `>` or a quote in the value of the `data-mce-type` attribute makes no attribute
- **AND** a character such as U+00A0 in a value of that attribute with no quotes makes no
  attribute
- **AND** a `/` before that attribute at the end of the tag does not end the element

#### Scenario: A start tag with a ">" in a quoted value in the text of a token

- **GIVEN** a comment, a CDATA section, a doctype or a processing instruction whose text holds a
  start tag with a `>` in a quoted value
- **WHEN** the editor of an administrator gets that token
- **THEN** the editor returns the text of a comment as the editor of another role returns it
- **AND** a browser ends a CDATA section, a doctype and a processing instruction at their first `>`
- **AND** the editor returns the elements that the browser makes after that `>`
- **AND** the text of a comment that lacks only its last `>` stays as written
- **AND** the text of a CDATA section that lacks only its last `>` stays as written when it holds no `>`

#### Scenario: A start tag with a ">" in a quoted value for another role

- **WHEN** the editor of a role with no keep button gets an `a` element with the start tag
  `<a href="/x" title="a > b" >`
- **THEN** the editor cuts the value at the `>`, as before

#### Scenario: An insert that ends with a noscript element

- **GIVEN** TinyMCE puts a marker after an insert, and can move that marker into a last block
- **WHEN** a script inserts a `p` element and then a `noscript` element at the caret
- **THEN** the editor returns the `noscript` element with its text, and no marker of TinyMCE
- **AND** the editor of a role without `post_content_unfiltered_html` does the same

#### Scenario: An insert that ends with a script element when a plugin makes it a block

- **GIVEN** a plugin that adds `script` to the block elements of the schema
- **WHEN** a command inserts a `p` element and then a `script` element at the caret, in the editor of
  an administrator
- **THEN** the editor returns the `script` element with its own text, and no marker of TinyMCE in it

#### Scenario: A script element when a plugin gives its own object for the end of the text

- **GIVEN** a plugin that gives `schema.getSpecialElements().script` an object with an `exec` method,
  which is no `RegExp`
- **WHEN** the editor of an administrator gets a `script` element whose text holds
  `"<pre><code>x</code></pre>"`
- **THEN** the editor returns the text of the script as written

#### Scenario: A script element at the top level

- **GIVEN** TinyMCE puts a `p` element around a top-level element that is no block for it
- **WHEN** the editor of an administrator gets two `script` elements and then a `p` element,
  and the author selects all
- **THEN** the editor returns the content as written, with no `p` element around the `script`
  elements
- **AND** a `p` element of the author that holds only a `script` element stays

### Requirement: The text editor of a trusted role keeps each attribute name

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. The parser of TinyMCE reads only letters, digits, `_`, `:` and `-` in
an attribute name. The editor of a trusted role SHALL return each attribute under the name that a
browser reads, such as `@click`. This SHALL apply to content, to an insert and to a paste.

#### Scenario: Attribute names of a script library

- **WHEN** the editor of an administrator gets a `div` element with the attributes `@click`,
  `x-on:click.prevent`, `:class`, `[hidden]` and `#ref`
- **THEN** the editor returns each attribute with its name and its value
- **AND** a second save returns the same markup

#### Scenario: A name with capital letters

- **WHEN** the editor of an administrator gets a `div` element with an `@Click` attribute
- **THEN** the editor returns the attribute as `@click`, as a browser reads it

#### Scenario: A start tag in the text of a script element

- **WHEN** the editor of an administrator gets a `script` element whose text holds
  `<div @click="a">`
- **THEN** the editor returns that text as written

#### Scenario: Markup that a script inserts at the caret

- **WHEN** a script inserts a `span` element with an `@click` attribute into the editor of an
  administrator
- **THEN** the editor returns the `span` element with that attribute

#### Scenario: A media element

- **WHEN** the editor of an administrator gets a `video` element with an `@play` attribute
- **THEN** the editor returns the `video` element with that attribute, also after a second save

#### Scenario: A paste with such a name and an item

- **WHEN** an administrator pastes a `div` element with an `@click` attribute and an `onclick`
  attribute, and takes the default choice
- **THEN** the content holds the `div` element with the `@click` attribute and no `onclick`
  attribute

#### Scenario: A kept paste with such a name

- **WHEN** an administrator pastes the same `div` element, and takes the keep choice
- **THEN** the content holds the `div` element with the two attributes

#### Scenario: A paste with two names that share a part

- **WHEN** an administrator pastes a `div` element with an `@click.outside` attribute and an
  `@click` attribute
- **THEN** the content holds the `div` element with the two attributes
- **AND** a paste with two `@click` attributes keeps only the first one

#### Scenario: The same markup for another role

- **WHEN** the editor of a role with no keep button gets a `div` element with an `@click`
  attribute
- **THEN** the editor returns the attribute as `click`, as before

#### Scenario: An attribute filter of a plugin for such a name

- **GIVEN** an attribute filter of the parser or of the serializer that a plugin adds for the name
  `@click`
- **WHEN** the editor of an administrator gets a `div` element with an `@click` attribute
- **THEN** the filter runs for that element, with the `data-cama-name-` name as its name argument

#### Scenario: An attribute in a template element

- **WHEN** the editor of an administrator gets a `template` element that holds a `p` element
  with an `@click.away` attribute
- **THEN** the editor returns that attribute with its name, also after a second save

#### Scenario: A name after a comment that ends with --!>

- **WHEN** the editor of an administrator gets a comment that ends with `--!>`, and then a `div`
  element with an `@x` attribute
- **THEN** the editor returns the `div` element with that attribute

#### Scenario: Markup that ends with a start tag with no end

- **WHEN** the editor of an administrator gets markup that ends with a start tag with no `>`,
  an `@a` attribute and many words
- **THEN** the editor returns that start tag as text, in less than a second

#### Scenario: Markup with many start tags that TinyMCE reads as text

- **WHEN** the editor of an administrator gets markup with 40,000 start tags of the form
  `<a"q" @b>`
- **THEN** the editor returns each of them as text, in a few seconds

### Requirement: The text editor of a trusted role makes an attribute name only of its own codes

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. The editor of a trusted role gives the parser of TinyMCE names that
start with `data-cama-name-`. Markup can hold such a name with the codes of any text. The editor
SHALL make an attribute name of the codes only when they give one attribute name that the parser
of TinyMCE cannot read. It SHALL do this only for a name with its own mark, or for a name of a
media placeholder.

#### Scenario: The codes of an event handler in content

- **WHEN** the editor of an administrator gets an `img` element with an attribute whose name is
  `data-cama-name-`, a mark and the codes of `onerror`
- **THEN** the document of the editor holds no `onerror` attribute
- **AND** the editor returns the attribute under the same name

#### Scenario: Codes with a character that ends a start tag

- **WHEN** the name of the attribute holds the codes of `x><script>`
- **THEN** the editor of an administrator returns the attribute under the same name, and no
  `script` element

#### Scenario: Such a name in a paste

- **WHEN** an administrator pastes a `div` element with an attribute whose name holds the codes
  of `onclick`
- **THEN** no dialog box opens
- **AND** the content holds the attribute under the same name, and no `onclick` attribute

#### Scenario: The codes of a plain name in a media placeholder

- **WHEN** the content holds a media placeholder with a `data-mce-p-` attribute whose name holds
  such a name with the codes of `onclick`
- **THEN** the editor of an administrator returns the media element with the attribute under its
  `data-cama-name-` name

#### Scenario: The mark of the editor and the codes of a plain name

- **WHEN** the name of the attribute holds the mark of the editor and the codes of `onclick`
- **THEN** the editor of an administrator returns the attribute under the same name

#### Scenario: A media placeholder from another editor

- **GIVEN** a media placeholder from another editor, with a `data-mce-p-` attribute whose name
  holds the mark of that editor and the codes of `@play`
- **WHEN** an administrator pastes that placeholder
- **THEN** the content holds the media element with the `@play` attribute, also after the keep
  choice

#### Scenario: A pasted element name that holds a "<"

- **GIVEN** a start tag whose name holds U+00A0 and then a `<`, with a `/` directly after the name
- **AND** an `img` element after it, with an attribute whose name is `onerror` and U+00A0
- **WHEN** an administrator pastes that markup
- **THEN** the content holds no `onerror` attribute, as a browser reads no handler there

### Requirement: The text editor of a trusted role keeps an element that holds a block

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. TinyMCE removes an element that holds a block where its rules permit
none, such as an `a` element around a `div` element. The editor of a trusted role SHALL return
such an element with its block. A `p` element and the parts of a table SHALL keep the rules of
TinyMCE, because a browser moves a block out of them. A heading in a heading SHALL keep those
rules too.

#### Scenario: An inline element at the top level that holds a block

- **GIVEN** an `a` element with `href`, `class` and `onclick` attributes that holds a `div`
  element
- **WHEN** the editor of an administrator gets it, with no element around it
- **THEN** the editor returns the same markup, with no element around the `a` element

#### Scenario: An inline element with text around a block

- **WHEN** the editor of an administrator gets an `em` element with an `onclick` attribute that
  holds text, an `h3` element and text
- **THEN** the editor returns one `em` element, which holds the text and the `h3` element

#### Scenario: A list, a heading and a format element that hold a block

- **GIVEN** a `ul` element with a `class` attribute that holds a `p` element
- **AND** an `h2` element that holds a `div` element
- **AND** a `strong` element with a `class` attribute that holds a `p` element
- **WHEN** the editor of an administrator gets them
- **THEN** the editor returns the same markup

#### Scenario: A heading with an end tag of another level

- **GIVEN** a browser ends an open heading at a heading end tag of each level
- **WHEN** the editor of an administrator gets `<h3>Title</h4>`, and then two `p` elements
- **THEN** the editor returns the `h3` element with its text, and then the two `p` elements
- **AND** such an end tag in a table cell ends no heading around the table, as for a browser
- **AND** a text directly after such an end tag goes into a `p` element after the heading

#### Scenario: A select element that holds a block

- **WHEN** the editor of an administrator gets a `select` element with a `class` attribute whose
  `option` element holds a `div` element
- **THEN** the editor returns the same markup

#### Scenario: A p element that holds a block in an inline element

- **GIVEN** a `p` element with a `class` attribute that holds an `a` element, and that `a`
  element holds a `div` element
- **WHEN** the editor of an administrator gets it
- **THEN** the editor returns the `p` element with an empty `a` element, as a browser splits them
- **AND** then a `div` element with an `a` element around its text
- **AND** a `br` element for the empty paragraph that the end tag of the `p` element makes

#### Scenario: An empty paragraph before an inline element that holds a block

- **GIVEN** an empty paragraph, and after it a top-level `a` element that holds a `div` element
- **WHEN** the editor of an administrator returns that content, and then gets it again
- **THEN** each save stores a `br` element and the `a` element, with no `div` element around them

#### Scenario: Empty lines after an inline element that holds a block

- **GIVEN** a top-level `a` element that holds a `div` element, and two `br` elements after it
- **WHEN** the editor of an administrator returns that content, and then gets it again
- **THEN** each save stores the `a` element and the two `br` elements, in one `div` element
- **AND** an empty paragraph after such an `a` element stays as one `br` element at each save

#### Scenario: A p element that holds a block in an svg element

- **GIVEN** a `p` element that holds text and an `svg` element, and that `svg` element holds a
  `div` element
- **WHEN** the editor of an administrator gets it
- **THEN** the editor returns the `p` element with the text and the `svg` element, and then the
  inner `div` element, as a browser shows them
- **AND** a second save returns the same markup

#### Scenario: A search element at the top level

- **WHEN** the editor of an administrator gets a `search` element that holds text, with no
  element around it
- **THEN** the editor returns the same markup, with no element around the `search` element
- **AND** a second save returns the same markup

#### Scenario: A p element that holds a search element

- **WHEN** the editor of an administrator gets a `p` element that holds text, a `search`
  element and more text
- **THEN** the editor returns the `p` element with the first text, as a browser ends it before
  the `search` element
- **AND** then a `div` element with the `search` element and the text after it

#### Scenario: A block that a p element or a table element holds

- **GIVEN** a `p` element that holds text and then a `div` element
- **AND** a `table` element with a `class` attribute that holds only a `p` element
- **WHEN** the editor of an administrator gets them
- **THEN** the editor returns the `div` element after the `p` element, as a browser does
- **AND** a `br` element for the empty paragraph that the end tag of the `p` element makes
- **AND** the editor returns the inner `p` element before the `table` element, which keeps its
  attribute

#### Scenario: Such an element that a script inserts at the caret

- **WHEN** a script inserts an `a` element that holds a `div` element into a paragraph with no
  content, in the editor of an administrator
- **THEN** the editor returns the `a` element with its `div` element, and no paragraph around it

#### Scenario: Such an element that a script inserts into the text of a paragraph

- **WHEN** a script inserts an `a` element that holds a `div` element into the text of a
  paragraph, in the editor of an administrator
- **THEN** the editor returns a `div` element in the place of the paragraph, with the text and
  the `a` element in it

#### Scenario: Such an element in a paste

- **WHEN** an administrator pastes an `a` element that holds a `div` element into a paragraph
  with no content
- **THEN** the editor returns the `a` element with its `div` element

#### Scenario: Such an element with an item, after the default choice of the paste dialog box

- **WHEN** an administrator pastes an `a` element with an `onclick` attribute that holds a `div`
  element, and chooses the default button of the dialog box
- **THEN** the editor returns the `a` element with its `div` element, without the `onclick`
  attribute

#### Scenario: A paste when a later paste listener runs a command

- **GIVEN** a paste listener of a plugin that runs after the listener of Camaleon, and that runs
  a command of the editor
- **WHEN** an administrator pastes an `a` element that holds a `div` element
- **THEN** the editor returns the `a` element with its `div` element

#### Scenario: A paste when a later paste listener inserts content

- **GIVEN** a paste listener of a plugin that runs after the listener of Camaleon, and that
  inserts content with `insertContent`
- **WHEN** an administrator pastes an `a` element that holds a `div` element
- **THEN** the editor returns the `a` element with its `div` element

#### Scenario: Such an element in a paste when a page has a PastePostProcess listener

- **GIVEN** the paste plugin puts a paste into a document of its own for a `PastePostProcess`
  listener
- **AND** a browser moves a block out of a `p` element in that document
- **WHEN** an administrator pastes an `a` element that holds a `div` element
- **THEN** the editor returns the `a` element with its `div` element, as with no such listener

#### Scenario: A later paste listener that saves, and an insert of a paste during that save

- **GIVEN** a paste listener of a plugin that runs after the listener of Camaleon, and that
  calls `getContent`
- **AND** a `PreProcess` listener that inserts a paste in that call
- **WHEN** an administrator pastes a paragraph
- **THEN** the rules of TinyMCE apply again after the paste, for example for the commands of the
  editor

#### Scenario: Two inserts that stop with an error in one task

- **GIVEN** a listener of the `SetContent` event that stops each insert with an error
- **WHEN** a script inserts content two times in one task, and a timer of 20 ms ends
- **THEN** the editor answers `dom.isEmpty` as TinyMCE answers it, and not as in an insert

#### Scenario: An insert when a listener of that insert inserts or parses markup

- **GIVEN** a listener of the `BeforeSetContent` event that inserts markup at the caret, or that
  calls the parser of the editor
- **WHEN** a script inserts an `a` element that holds a `div` element
- **THEN** the editor returns the `a` element with its `div` element
- **AND** an insert of a block over a selection still splits the inline elements around it

#### Scenario: A listener of an insert that parses other markup

- **GIVEN** a listener of the `SetContent` event that parses a `strong` element with a `div`
  element in it
- **WHEN** a script inserts an `em` element at a caret in bold text
- **THEN** the listener gets the tree that the parser returns for that markup outside an insert

#### Scenario: A value that is no String

- **WHEN** a script gives `undefined` to the parser of the editor of an administrator
- **THEN** the parser stops with an error, as the parser of the editor of another role does

#### Scenario: A block that a script inserts into bold text beside such an element

- **GIVEN** a `div` element that holds an `a` element around a `div` element, and a paragraph
  with bold text
- **WHEN** a script inserts a `p` element into the bold text, in the editor of an administrator
- **THEN** the editor splits the paragraph and its `strong` element around the new `p` element
- **AND** the editor returns the `a` element with its `div` element

#### Scenario: A block that a script inserts or an administrator pastes into the text of a heading

- **GIVEN** an `h2` element that holds only text
- **WHEN** a script inserts a `p` element into that text, or an administrator pastes it there
- **THEN** the editor splits the `h2` element around the new `p` element, as TinyMCE does

#### Scenario: A block that a script inserts into a heading that holds a block

- **GIVEN** an `h2` element that holds text and an `a` element around a `div` element
- **WHEN** a script inserts a `p` element into that text, in the editor of an administrator
- **THEN** the editor returns the `h2` element with the `a` element and the new `p` element

#### Scenario: The Enter key in the block of such an element

- **GIVEN** an `a` element with an `onclick` attribute that holds a `div` element with text
- **WHEN** an administrator presses the Enter key in that text and types a letter
- **THEN** the editor returns the `a` element with that attribute, and it holds two `div` elements
- **AND** an undo of both changes gives the markup as it was

#### Scenario: Many element names that the schema does not know

- **WHEN** the editor of an administrator gets a `div` element that holds 300 custom elements,
  each with a name of its own
- **THEN** the editor returns each element with its content and its attribute

### Requirement: The text editor of a trusted role adds no line feed in a pre or code element

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. The serializer of TinyMCE writes a line feed before and after a
block. It reads each line feed in a `pre` or `code` element as content. The editor of a trusted
role SHALL add no line feed in a `pre` or `code` element. That editor SHALL keep the white space
directly before a block in a `pre` or `code` element.

#### Scenario: A pre or code element that holds a block

- **GIVEN** a `pre` element that holds two `div` elements, with no line feed between them
- **WHEN** the editor of an administrator gets it, and then gets its own result two times
- **THEN** each time the editor returns the same markup, with no line feed in the `pre` element
- **AND** a `code` element that holds two `div` elements gives the same result
- **AND** a line feed that the author wrote after a `div` element in the `pre` element stays

#### Scenario: A title element in an svg element

- **GIVEN** the serializer of TinyMCE also writes a line feed before and after a `title` element
- **WHEN** the editor of an administrator gets an `svg` element with a `title` and a `path`
  element
- **AND** the editor then gets its own result two times
- **THEN** each time the editor returns the same markup, with no white space in the `svg` element

#### Scenario: White space before a block in a pre element

- **GIVEN** the parser of TinyMCE removes the white space directly before a block
- **WHEN** the editor of an administrator gets a `pre` element that holds a text, an empty line
  and then a `div` element
- **THEN** the editor returns the same markup, also after a second save
- **AND** a line feed between two `div` elements in a `pre` element stays
- **AND** white space before an end tag with no open element, and then a block, stays
- **AND** a paste of such a `pre` element keeps that white space too
- **AND** such a paste with an item keeps it too, after the choice to paste without the items

#### Scenario: An empty text node before a block in a pre element

- **GIVEN** the document of the editor holds a `pre` element with a text that ends with a space
- **AND** an empty text node and then a `div` element follow that text
- **WHEN** a save reads the content of the editor of an administrator
- **THEN** the content holds the space before the `div` element

#### Scenario: Blocks in a template element in a pre element

- **WHEN** the editor of an administrator gets a `pre` element that holds a `template` element
  with two `div` elements and a line feed between them
- **THEN** the editor returns the same markup, with that line feed

#### Scenario: A pre element with no end tag

- **WHEN** the editor of an administrator gets a `pre` element that has no end tag, and that
  holds a line feed before a `div` element
- **THEN** the editor returns the `pre` element with that line feed and with an end tag
- **AND** the result holds no comment of the editor

#### Scenario: An end tag with no open element in a pre element

- **WHEN** the editor of an administrator gets `<pre><code>a</code></code>`, two lines with an
  indent and `</pre>`
- **THEN** the editor returns the two lines with their indents
- **AND** a `pre` element after a `pre` element whose `code` element has no end tag keeps its
  lines

#### Scenario: A pre start tag that ends with a slash

- **GIVEN** a browser ignores a `/` before the end of the start tag of a `pre` element
- **WHEN** the editor of an administrator gets `<pre/>`, a text, a line feed and a `div` element
- **THEN** the editor returns a `pre` element that holds the text, the line feed and the `div`
  element
- **AND** the result holds no comment of the editor

#### Scenario: A block outside a pre or code element

- **WHEN** the editor of an administrator gets a `div` element that holds a `div` element
- **THEN** the editor returns it with a line feed before and after the inner element, as before

### Requirement: The text editor of a trusted role keeps the white space beside an element that shows nothing

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. TinyMCE reads a `script`, `style`, `title`, `meta`, `param` or
`noscript` element as a block. The editor of a trusted role SHALL keep the white space between
such an element and a text or an inline element, as one space. It SHALL add no line feed there.
Between such an element and a block, the line feed of TinyMCE SHALL stay.

#### Scenario: No white space between two words

- **WHEN** the editor of an administrator gets `<p>a<script>x()</script>b</p>`
- **THEN** the editor returns that markup, with no line feed before or after the `script` element
- **AND** a second save returns the same markup

#### Scenario: White space at each side

- **WHEN** the editor of an administrator gets `<p>a <script>x()</script> b</p>`
- **THEN** the editor returns that markup with its two spaces
- **AND** a `style` element between two inline elements keeps the space at each side
- **AND** a `meta` element between two words keeps the space at each side
- **AND** a `param` element and a `noscript` element between two words keep it too
- **AND** a paste of such a `p` element with an `onclick` attribute keeps the two spaces,
  after the choice to paste without the items

#### Scenario: Two such elements side by side

- **WHEN** the editor of an administrator gets `<p>a<script>x()</script><script>y()</script>b</p>`
- **THEN** the editor returns that markup, with no line feed
- **AND** two `meta` elements between two words keep a space that stands between them

#### Scenario: A comment or a custom element at the other side of the white space

- **WHEN** the editor of an administrator gets `<p>a<!-- c --> <script>x()</script>b</p>`
- **THEN** the editor returns that markup with its space
- **AND** a space between a `script` element and an element such as `my-tag` stays
- **AND** that space stays when an element that TinyMCE removes, such as `<b></b>`, stands beside it

#### Scenario: A character reference of white space beside the element

- **WHEN** the editor of an administrator gets `<p>a&#32;<script>x()</script>b</p>`
- **THEN** the editor returns `<p>a <script>x()</script>b</p>`

#### Scenario: An insert that starts with white space and such an element

- **GIVEN** the editor of an administrator with the caret between the two letters of `<p>xy</p>`
- **WHEN** a script inserts a space, a `style` element and `b`
- **THEN** the content holds the space between `x` and the `style` element
- **AND** a paste of that markup keeps the space too

#### Scenario: A paste that ends with white space at each side of such an element

- **GIVEN** the editor of an administrator with the caret at the end of the `strong` element in
  `<p><strong>a</strong>b</p>`
- **WHEN** the administrator pastes `c`, a space, a `style` element and a space
- **THEN** the content holds one space before the `style` element, and none after it
- **AND** a paste of a `meta` element with a space at each side, at the start of `<p>a</p>`, changes
  nothing in the content
- **AND** a paste of a `style` element and a space, after the space in `<p>a <b>y</b></p>`, adds no second
  space
- **AND** the same paste in a `code` element keeps each space

#### Scenario: A line feed of an earlier save

- **GIVEN** an earlier save wrote a line feed before and after a `script` element between two words
- **WHEN** the editor of an administrator gets that content
- **THEN** the editor returns a space in the place of each line feed, as a page shows it

#### Scenario: A block beside the element

- **WHEN** the editor of an administrator gets a `p` element, a `script` element and a `p` element
- **THEN** the editor returns a line feed before and after the `script` element, as before
- **AND** white space between the `script` element and a block goes, as before
- **AND** a second save returns the same markup, also when a last `br` element followed the `script`
  element

### Requirement: The text editor of a trusted role keeps the white space of a pre element that holds a code element

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. The parser of TinyMCE keeps the white space of some elements, such as
`pre`, `code` and `script`. In a `pre` element, it stops at the end tag of such an inner element. The
editor of a trusted role SHALL keep each white-space character of a `pre` or `code` element that
holds such an element.

#### Scenario: A code element in a pre element

- **GIVEN** a `pre` element with an indent at its start, a `code` element and then two lines
- **WHEN** the editor of an administrator gets it, and then gets its own result
- **THEN** each time the editor returns the same markup

#### Scenario: Two code elements in a pre element

- **WHEN** the editor of an administrator gets a `pre` element that holds two `code` elements
  with a line feed between them
- **THEN** the editor returns the line feed between the two `code` elements

#### Scenario: An inner pre element or a script element

- **WHEN** the editor of an administrator gets a `pre` element that holds a `pre` element or a
  `script` element, and then text with line feeds
- **THEN** the editor returns the same markup

#### Scenario: White space that a character reference gives

- **WHEN** the editor of an administrator gets `<pre><code>x</code>&#10;  y</pre>`
- **THEN** the editor returns a line feed and the two spaces after the `code` element
- **AND** a reference with no `;` before such white space leaves no part of a mark of the editor
  in the content
- **AND** the editor of a role without `post_content_unfiltered_html` does the same

#### Scenario: The events of the serializer

- **GIVEN** a plugin with a `PreProcess` listener and a `PostProcess` listener
- **WHEN** the editor of an administrator writes a `pre` element that holds a `code` element
- **THEN** each listener reads a text that starts with `_cama-ws-` in the place of each group of
  white space
- **AND** the result of `getContent` holds no such text

#### Scenario: An insert and a paste of such a pre element

- **WHEN** an administrator inserts or pastes a `pre` element that holds a `code` element and
  then text with white space
- **THEN** the content holds that white space as the author wrote it
- **AND** a paste of a table with such a `pre` element into a table cell leaves no text that
  starts with `cama-` in the document

#### Scenario: A paste of such a pre element without its items

- **GIVEN** a `pre` element with an `onclick` attribute, a `code` element and then two lines
- **WHEN** an administrator pastes it, and chooses the paste without the items
- **THEN** the content holds the `pre` element with the two lines
- **AND** the `pre` element has no `onclick` attribute

#### Scenario: A pre start tag that ends with a slash, before a code element

- **GIVEN** a browser ignores a `/` before the end of the start tag of a `pre` element
- **WHEN** the editor of an administrator gets `<pre/>`, and then text with a `code` element
  and a line feed
- **THEN** the editor returns a `pre` element that holds the text with that line feed
- **AND** the result holds no text of the editor in the place of white space

#### Scenario: Such a pre element in a template element

- **GIVEN** the content holds no `pre` or `code` element outside a `template` element
- **AND** a `template` element holds a `pre` element with a `code` element and two lines after it
- **WHEN** the editor of an administrator gets that content
- **THEN** the editor returns the `pre` element with each line feed and each indent, also after
  a second save

#### Scenario: A code element in a pre element for another role

- **WHEN** the editor of a role without `post_content_unfiltered_html` gets a `pre` element that
  holds a `code` element and then two lines
- **THEN** the editor returns the two lines as written, by the last requirement of this spec

### Requirement: A format command that stops with an error changes no content

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. TinyMCE cannot take a format off a format element that holds a block,
when the selection ends at the end of that block. In the editor of a trusted role, such a command
SHALL change no content and SHALL keep the selection. The editor SHALL show the author a message.
Each other format command SHALL work as before.

#### Scenario: The Bold command at the end of a block in a strong element

- **GIVEN** a `strong` element with a `class` attribute that holds a `p` element with text
- **WHEN** an administrator selects the end of that text and runs the Bold command
- **THEN** the editor returns the markup as it was, and the selection is the same
- **AND** the editor shows one message that says that the content did not change

#### Scenario: The Clear formatting command and the code format

- **WHEN** the selection ends at the end of the first block of such a `strong` or `code` element
- **AND** the administrator runs the Clear formatting command, or takes the code format off
- **THEN** the editor returns the markup as it was

#### Scenario: The message in a language with an apostrophe

- **GIVEN** the admin language is Italian, and the message of that language holds an apostrophe
- **WHEN** a format command stops with an error in the editor of an administrator
- **THEN** a screen reader gets the message with that apostrophe, and not with a character
  reference

#### Scenario: A format command that TinyMCE can do

- **GIVEN** the `strong` element of the first scenario, with the same selection
- **WHEN** the administrator runs the Italic command
- **THEN** the selected text is in an `em` element

#### Scenario: An error of a listener after the format

- **GIVEN** a listener of the `NodeChange` event that stops with an error in a `strong` element
- **WHEN** the administrator runs the Bold command on a word
- **THEN** the word is in a `strong` element, and the error goes to the caller, as for another
  role

#### Scenario: A selection that starts outside the body

- **WHEN** the selection holds the `html` element, and the administrator runs the Bold command
- **THEN** the text of each paragraph is in a `strong` element, as for another role

#### Scenario: A format command with an element that has the name of a property

- **GIVEN** content with a paragraph and an `img` element with the name `implementation`
- **WHEN** the administrator selects the text of the paragraph and runs the Bold command
- **THEN** the selected text is in a `strong` element

#### Scenario: A format name that the editor does not know

- **WHEN** a script calls the `toggle` method of the formatter with a name that is no format
- **THEN** the content does not change, and the error goes to the caller, as for another role

#### Scenario: The blocks that the command did not change

- **GIVEN** the `strong` element of the first scenario between two paragraphs
- **WHEN** an administrator selects the end of the text in the `strong` element and runs the Bold
  command
- **THEN** the editor returns the markup as it was
- **AND** the two paragraphs are the same nodes of the document as before the command

#### Scenario: A form control with the name childNodes

- **GIVEN** a `strong` element that holds a `form` element with text and a control with the
  name `childNodes`
- **WHEN** an administrator selects that text and runs the Bold command
- **THEN** the content does not change, and the selection is the same

### Requirement: The text editor of a trusted role keeps an element where a browser keeps it

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. TinyMCE removes or moves an element that its rules do not permit in
its parent, such as a `dt` element in a `div` element. The editor of a trusted role SHALL return
such an element in its place. A pair of names that the HTML parser of a browser can move or
ignore SHALL keep the rules of TinyMCE. An example is an `li` element in an `li` element.

#### Scenario: An inline element directly in a list or in an option element

- **GIVEN** a `ul` element that holds a `span` element with a `class` attribute before its `li`
  element
- **AND** a `select` element whose `option` element holds a `span` element with a `class`
  attribute
- **WHEN** the editor of an administrator gets them
- **THEN** the editor returns the same markup

#### Scenario: An element outside its usual parent

- **GIVEN** an `li` element with a `class` attribute and no list around it
- **AND** a `figcaption` element in a `div` element, and an `option` element in a `p` element
- **WHEN** the editor of an administrator gets them
- **THEN** the editor returns the same markup, and puts no `ul` element around the `li` element

#### Scenario: An element that a browser moves

- **GIVEN** an `a` element that holds text and then an `a` element
- **AND** an `li` element that holds text and then an `li` element
- **WHEN** the editor of an administrator gets them
- **THEN** the editor returns the two `a` elements one after the other, as TinyMCE does
- **AND** the editor returns the two `li` elements one after the other, as TinyMCE does

#### Scenario: A p element with no end tag in a custom element

- **GIVEN** the schema of TinyMCE has no child rule for an element that it does not know
- **WHEN** the editor of an administrator gets a custom element that holds two `p` elements, and
  the first one has no end tag
- **THEN** the editor returns the custom element with the two `p` elements in it
- **AND** a `foreignObject` element in an `svg` element keeps two such `p` elements too

### Requirement: The text editor of a trusted role keeps the content of an a element with no href value

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. TinyMCE moves the content out of an `a` element that has an `id` or
a `name` attribute and no `href` value. The editor of a trusted role SHALL return such an element
with its content, from content, from an insert and from a paste. A page that gives
`allow_html_in_named_anchor: false` SHALL get the rule of TinyMCE.

#### Scenario: An a element with an id attribute and text

- **WHEN** the editor of an administrator gets `<a id="open" class="btn" onclick="go()">Open</a>`
- **THEN** the editor returns the same markup
- **AND** the element has no `mce-item-anchor` class in the document of the editor

#### Scenario: An a element with an id attribute around a block

- **WHEN** the editor of an administrator gets an `a` element with an `id` attribute around an
  `h2` element
- **THEN** the editor returns the `a` element with the `h2` element in it

#### Scenario: An a element with an id attribute and no content

- **WHEN** the editor of an administrator gets an `a` element with an `id` attribute and no
  content
- **THEN** the editor returns that element
- **AND** the element has the `mce-item-anchor` class in the document of the editor

#### Scenario: A paste of an a element with an id attribute, a name attribute and text

- **WHEN** an administrator pastes an `a` element with an `id` attribute, a `name` attribute
  and text
- **THEN** the content holds the element with its two attributes and its text
- **AND** a later paste listener reads a `data-cama-name-` name in the place of each of the two
  names

#### Scenario: A page that gives the setting of TinyMCE

- **GIVEN** an editor with `allow_html_in_named_anchor: false`
- **WHEN** that editor of an administrator gets an `a` element with an `id` attribute and text
- **THEN** the editor moves the text out of the element, as TinyMCE does

#### Scenario: Another role

- **WHEN** the editor of a role with no keep button gets an `a` element with an `id` attribute
  and text
- **THEN** the editor moves the text out of the element, as before

### Requirement: The text editor of a trusted role keeps a media element in an svg or math element

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. The media plugin shows a `video`, `audio`, `iframe` or `object`
element as a placeholder. A browser moves that placeholder out of an `svg` or `math` element.
The editor of a trusted role SHALL return such a media element in its place. A media element
in a part that holds HTML, such as `foreignObject`, SHALL keep its placeholder.

#### Scenario: A video element in an svg element

- **WHEN** the editor of an administrator gets an `svg` element that holds a `video` element
- **THEN** the editor returns the `video` element in the `svg` element, with no new attribute
- **AND** the document of the editor holds no placeholder for it

#### Scenario: An iframe element in a math element

- **WHEN** the editor of an administrator gets a `math` element whose `mrow` element holds an
  `iframe` element
- **THEN** the editor returns the `iframe` element in the `mrow` element

#### Scenario: A video element in a foreignObject element

- **WHEN** the editor of an administrator gets a `video` element in a `foreignObject` element of
  an `svg` element
- **THEN** the document of the editor shows a placeholder in that `foreignObject` element
- **AND** the editor returns the `video` element in its place

#### Scenario: A video element in a title element of an svg element (an exception)

- **GIVEN** TinyMCE reads the content of a `title` element as raw text
- **WHEN** the editor of an administrator gets a `video` element in a `title` element of an `svg`
  element
- **THEN** the document of the editor shows no placeholder for it
- **AND** the editor returns the `title` element with the same text

### Requirement: The text editor of a trusted role keeps a list that is directly in a list

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. The settings of Camaleon give `fix_list_elements`. TinyMCE then
moves a list, a `ul` or an `ol` element, that is directly in a list into the `li` element
before it. The editor of a trusted role SHALL return such a list in its place. When TinyMCE joins a
pasted list with the list of the caret, the paste SHALL still get that repair. A page that gives
`fix_list_elements` SHALL keep its value.

#### Scenario: A list directly in a list

- **WHEN** the editor of an administrator gets a `ul` element that holds an `li` element and
  then a `ul` element
- **THEN** the editor returns the inner `ul` element in its place, after the `li` element

#### Scenario: A paste of a list that directly holds a list into a list item

- **GIVEN** TinyMCE joins a pasted list with the list of the caret, and reads only the `li`
  elements of the pasted list
- **WHEN** an administrator pastes a `ul` element that directly holds a `ul` element into a list
  item
- **THEN** the content holds the inner list in the `li` element before it, as in each other
  editor
- **AND** a paste of the same `ul` element into a paragraph keeps the inner list in its place

#### Scenario: A page that gives fix_list_elements

- **GIVEN** an editor with `fix_list_elements: true`
- **WHEN** that editor of an administrator gets a `ul` element that directly holds a `ul`
  element
- **THEN** the editor moves the inner list into the `li` element before it, as TinyMCE does

#### Scenario: Another role

- **WHEN** the editor of a role with no keep button gets a `ul` element that directly holds a
  `ul` element
- **THEN** the editor moves the inner list into the `li` element before it, as before

### Requirement: A change of a list keeps a child of the list that is no list item

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. A loose child of a list is no `li`, `ul` or `ol` element. Before a list
command or a key that changes a list, the editor SHALL put each loose child into an `li` element.
This applies to each outermost list that the selection touches. A block SHALL get its own `li`
element. A `template` element SHALL stay in its list at the Enter, Delete and Backspace keys, except
Backspace at its start.

#### Scenario: A link directly in a list and a list command

- **GIVEN** the editor of an administrator with
  `<ul class="nav"><a href="/x">one</a><a href="/y">two</a></ul>`
- **WHEN** the administrator runs the Indent command with the caret in the first link
- **THEN** one `li` element holds the two `a` elements with their `href` attributes
- **AND** no `li` element has an `href` attribute

#### Scenario: A block directly in a list

- **GIVEN** the editor of an administrator with a `ul` element that directly holds two `div`
  elements
- **WHEN** the administrator runs the command for a numbered list
- **THEN** each `div` element is in an `li` element of its own

#### Scenario: The Tab key and the Enter key

- **GIVEN** the editor of an administrator with `<ul><li>first</li><a href="/x">one</a></ul>`
- **AND** the caret in the link
- **WHEN** the administrator presses the Tab key
- **THEN** the link is in an `li` element of a new list in the first `li` element
- **AND** two undo steps return the list as written
- **AND** the Enter key in a `b` element that is directly in a list makes two `li` elements in
  one list
- **AND** the Backspace key and the Delete key in such a link put the link into an `li` element
- **AND** a letter key changes no element of the list

#### Scenario: A text or a comment directly in a list for another role

- **GIVEN** TinyMCE stopped a list command with an error for a list that directly holds a text
- **WHEN** a user with a role that is not trusted runs the Indent command on such a list
- **THEN** the command runs, and the text is in an `li` element
- **AND** a comment directly in a list goes into the `li` element beside it

#### Scenario: A child that shows nothing with no li element beside it

- **GIVEN** a list whose last children are an inner list and then a comment
- **WHEN** an administrator runs the Outdent command with the caret in the inner list
- **THEN** the command runs, and the comment is in the nearest `li` element of the outer list
- **AND** a list that holds only a `script` element keeps that element in an `li` element

#### Scenario: A list in a form with a control that has the name parentNode

- **GIVEN** a `form` element gives a control with the name `parentNode` as its `parentNode`
  property
- **WHEN** an author presses the Enter key in a paragraph before such a form that holds a list
- **THEN** the editor adds the new paragraph, and does not stop

#### Scenario: A template element between two list items

- **GIVEN** a list with a `template` element between two `li` elements, as an Alpine `x-for`
  list has
- **WHEN** an author presses the Enter, Backspace or Delete key in a list item
- **THEN** the `template` element stays between the list items
- **AND** the Tab key and a list command move it into the `li` element before it, with its
  content

#### Scenario: A template element at the Backspace key at the start of a list

- **GIVEN** the editor of an administrator with a list that holds a `template` element
- **WHEN** the administrator presses the Backspace key at the start of the first item
- **THEN** a paragraph holds the text of that item
- **AND** the content holds the `template` element with its content
- **AND** the same applies to a list that starts with a text or a block that is in no `li` element
- **AND** a horizontal line that the administrator then inserts stands between that `template` element and the
  text

#### Scenario: A template element between the last list item and a paragraph

- **GIVEN** the editor of an administrator with a list that ends with a `template` element, and a paragraph
  after that list
- **WHEN** the administrator presses the Backspace key at the start of the paragraph
- **THEN** the last `li` element also holds the text of the paragraph
- **AND** the `template` element still ends the list
- **AND** the Delete key at the end of the last `li` element does the same
- **AND** the `template` element goes only when the key removes the whole list

#### Scenario: A template element in a list that loses its last item

- **GIVEN** an inner list with one item and a `template` element
- **WHEN** an administrator presses the Backspace key at the start of that item
- **THEN** the text of the item goes into the item around the inner list
- **AND** the inner list stays with the `template` element
- **AND** the Delete key at the end of the text before the inner list does the same

#### Scenario: A data-mce-bookmark attribute of the author

- **GIVEN** a `p` element of the author with the attribute `data-mce-bookmark="x"`, and a list with a
  `template` element
- **WHEN** the editor of an administrator gets that content
- **THEN** the editor returns the `p` element with that attribute, and the `template` element with no
  `data-mce-bookmark` attribute

#### Scenario: A list that the selection does not touch

- **GIVEN** content with two lists that each hold a child that is no `li` element
- **WHEN** an administrator runs a list command with the caret in the second list
- **THEN** the first list stays as written

### Requirement: A paste of a list into a list item keeps the content of the paste

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. At a paste of one list into a list item, TinyMCE puts the `li`
elements of the pasted list beside that item. The editor SHALL let it do so only when no content
follows the list. Then the editor SHALL keep a text directly in the list. The editor of a trusted
role SHALL also put each other child into an `li` element. Else the pasted list SHALL go into the
item, with the content after it.

#### Scenario: A child that is no list item

- **WHEN** an administrator pastes a `ul` element that holds an `a` element and then an `li` element
  into a list item
- **THEN** the `a` element is in an `li` element of its own, before the pasted `li` element

#### Scenario: A style element in the pasted list

- **WHEN** an administrator pastes a `ul` element that holds an `li` element and then a `style`
  element into a list item
- **THEN** the pasted `li` element holds the `style` element

#### Scenario: A text after the list

- **WHEN** a user pastes a `ul` element and then a text into a list item
- **THEN** the list item holds the pasted list and the text

### Requirement: The text editor of a trusted role keeps an element with no content that has an attribute

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. TinyMCE removes an element of some kinds when it has no content, for
example a `strong`, `sub`, `blockquote` or `table` element. The editor of a trusted role SHALL
return such an element when it has an attribute. It SHALL still remove such an element when it
has no attribute. A block that TinyMCE fills, such as `td`, SHALL keep an element with an attribute.

#### Scenario: Elements with no content that have an attribute

- **GIVEN** a `strong` element with an `onclick` attribute and a `table` element with a `class`
  attribute, both with no content
- **WHEN** the editor of an administrator gets them
- **THEN** the editor returns both elements

#### Scenario: An element with no content and no attribute

- **WHEN** the editor of an administrator gets a `strong` element with no content and no attribute
- **THEN** the editor returns no `strong` element

#### Scenario: An element with no content that has only an attribute of TinyMCE

- **GIVEN** an `em` element with no content, whose only attribute is a mark of TinyMCE or of a
  plugin
- **AND** the name of that attribute starts with `data-mce-`, and is not `data-mce-tabindex`
- **WHEN** the editor of an administrator gets that element
- **THEN** the editor returns no `em` element

#### Scenario: An element with an attribute and no content after a block in a p element

- **GIVEN** TinyMCE splits a `p` element at a block that it holds, and removes a part that has
  no content
- **WHEN** the editor of an administrator gets a `p` element that holds text, a `div` element
  and then `<div class="clearfix"></div>`
- **THEN** the editor returns the `div` element with the `class` attribute after the other `div`
  element

#### Scenario: An element with an attribute and no content as the last block of an insert

- **WHEN** a script inserts `<p>x</p><div class="clearfix"></div>` at the end of a paragraph, in
  the editor of an administrator
- **THEN** the editor returns the `div` element with the `class` attribute after the new
  paragraph

#### Scenario: A br element with an attribute after a block in a p element

- **GIVEN** TinyMCE splits a `p` element at a block that it holds, and removes a part that holds
  only a `br` element
- **WHEN** the editor of an administrator gets a `p` element that holds text, a `div` element
  and then a `br` element with a `class` attribute
- **THEN** the editor returns that `br` element in a `p` element after the `div` element
- **AND** a paste of that `p` element keeps the `br` element too
- **AND** a `br` element with no attribute in that place goes at an insert, as before
- **AND** in content, that `br` element stays, because a browser ends the `p` element at the
  `div` element first

#### Scenario: An element with no content that has only an attribute that a save does not write

- **GIVEN** a `table` element with no attribute that holds only a `p` element
- **AND** TinyMCE gives a table a `class` attribute of its own in its document
- **WHEN** the editor of an administrator gets that `table` element
- **THEN** the editor returns the `p` element and no `table` element

#### Scenario: An element with no content that has only a tabindex attribute

- **WHEN** the editor of an administrator gets a `strong` element with no content and a
  `tabindex` attribute
- **THEN** the editor returns the `strong` element with that attribute

#### Scenario: An element with an attribute in a block that TinyMCE fills

- **GIVEN** a `td` element that holds only a `strong` element with a `class` attribute
- **AND** an `h2` element that holds only an `em` element with an `id` attribute
- **WHEN** the editor of an administrator gets them
- **THEN** the editor returns both blocks with their elements, and puts no space into them

#### Scenario: The Enter key after bold text

- **WHEN** an administrator presses the Enter key at the end of bold text
- **THEN** the content holds no `strong` element with no content

#### Scenario: The Enter key after a format element with an attribute

- **GIVEN** after the Enter key, TinyMCE copies each format element of the caret into the new
  paragraph, with its attributes
- **AND** that copy holds only a `br` element of TinyMCE
- **WHEN** an administrator presses the Enter key at the end of a `strong` element with a
  `class` attribute, and types nothing
- **THEN** the editor returns no `strong` element for the new paragraph
- **AND** text that the administrator then types is in a `strong` element with that attribute

#### Scenario: A blockquote that holds only a paragraph with no content

- **WHEN** the editor of an administrator gets a paragraph with text, and then a `blockquote`
  element that holds only a `p` element with no content
- **THEN** the editor returns no `blockquote` element

#### Scenario: A blockquote that holds only a br element

- **WHEN** the document of the editor of an administrator holds a `blockquote` element that holds
  only a `br` element
- **THEN** the editor returns no `blockquote` element

#### Scenario: A blockquote that holds a paragraph with only a br element

- **GIVEN** content with a paragraph that holds text and a `br` element
- **AND** then a `blockquote` element that holds only a `p` element with a `br` element
- **WHEN** the editor of an administrator gets that content
- **THEN** the editor returns the `blockquote` element, as the editor of another role does

#### Scenario: An element that holds only a selection mark of TinyMCE

- **WHEN** the document of the editor of an administrator holds a `strong` element that holds
  only a selection mark of TinyMCE
- **THEN** the editor returns no `strong` element

#### Scenario: A page that keeps the last br element of a block

- **GIVEN** an editor whose page sets `remove_trailing_brs` to `false`
- **WHEN** the document of that editor holds a `blockquote` element that holds only a `br` element
- **THEN** the editor of an administrator returns the `blockquote` element with the `br` element

#### Scenario: A font element with no content and no attribute

- **WHEN** the editor of an administrator gets a `font` element with no content and no attribute
- **THEN** the editor returns no `font` element and no `span` element

#### Scenario: Markup that a script inserts at the caret

- **WHEN** a script inserts an `em` element with no content and no attribute into the editor of
  an administrator
- **THEN** the editor returns no `em` element

#### Scenario: An insert of an element that holds only a template element

- **WHEN** a script inserts a `div` element that holds only a `template` element with content
- **THEN** the editor returns the `div` element with the `template` element and its content
- **AND** no element in the `template` element has a `data-mce-fragment` attribute

### Requirement: The text editor of a trusted role keeps a last br element that has an attribute

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. TinyMCE removes the last `br` element of a block at each save, also
when it has an attribute. It keeps that element when a `br` element is directly before it. The
editor of a trusted role SHALL return a last `br` element when it has an attribute that the editor
writes at a save. Each other `br` element SHALL get the rule of TinyMCE.

#### Scenario: A br element that clears a float

- **WHEN** the editor of an administrator gets a `div` element with text and a last `br` element
  with a `style` attribute
- **THEN** the editor returns the `br` element with that attribute, also after a second save

#### Scenario: A br element that is the only content of a block

- **WHEN** the editor of an administrator gets a `p` element that holds only a `br` element with
  a `class` attribute
- **THEN** the editor returns the `p` element with that `br` element

#### Scenario: A last br element with no attribute

- **WHEN** the editor of an administrator gets a `div` element with text and a last `br` element
  with no attribute
- **THEN** the editor returns the `div` element without the `br` element, as before

#### Scenario: Two br elements at the end of a block

- **GIVEN** a `div` element that ends with a `br` element with a `class` attribute and a `br`
  element with no attribute
- **WHEN** the editor of an administrator gets that `div` element
- **THEN** the editor returns the two `br` elements, as the editor of another role does

#### Scenario: A br element of TinyMCE

- **WHEN** the last `br` element of a block has only a `data-mce-bogus` attribute
- **THEN** the editor of an administrator does not return that `br` element

#### Scenario: The same markup for another role

- **WHEN** the editor of a role with no keep button gets a `div` element with text and a last
  `br` element with a `style` attribute
- **THEN** the editor returns the `div` element with that `br` element too

#### Scenario: A br element after a comment start with no end

- **GIVEN** a paragraph, then a comment start with no end, and then a `br` element with a `class`
  attribute
- **WHEN** a text editor gets that content
- **THEN** the editor of a role that is not trusted returns the comment start as text, and the
  `br` element with its attribute
- **AND** the editor of an administrator returns a comment from that start to the end of the
  content, as a browser reads it
- **AND** the content holds no comment of the editor, for each role

#### Scenario: A br element in a template element

- **GIVEN** a `template` element that holds a `div` element with text and a last `br` element
  with a `style` attribute
- **WHEN** the editor of an administrator gets that `template` element
- **THEN** the editor returns the `br` element with that attribute

#### Scenario: A selection mark of TinyMCE between two br elements

- **WHEN** a block ends with a `br` element with a `class` attribute, a selection mark of TinyMCE
  and a `br` element with no attribute
- **THEN** the editor of an administrator returns the two `br` elements, as the editor of another
  role does

#### Scenario: A save with an element that has the name of a property

- **GIVEN** content with a last `br` element with a `class` attribute and an `img` element with
  the name `implementation`
- **WHEN** the editor of an administrator gets that content
- **THEN** the editor returns the content as it was written
- **AND** the editor does the same with a form control with the name `attributes`

#### Scenario: A document fragment that a script gives the serializer

- **GIVEN** a `DocumentFragment` with a `p` element that has a last `br` element with a `class`
  attribute
- **WHEN** a script gives that fragment to `editor.serializer.serialize`, in the editor of an
  administrator
- **THEN** the result holds the `br` element with its attribute
- **AND** the fragment of the script does not change

### Requirement: The text editor of a trusted role keeps each URL of a style attribute

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. TinyMCE removes a script URL and an SVG `data:` URL from a `style`
attribute, and it cuts a URL with no quotes at `;`. The editor of a trusted role SHALL return each
such URL, in quotes. This SHALL also apply to a `font` or `strike` element, which the editor
returns as a `span` element. A URL with no quotes and an unescaped bracket is not valid CSS, and
this requirement does not apply to it.

#### Scenario: An SVG data: URL and a script URL

- **GIVEN** a `div` element whose `style` attribute holds `url('data:image/svg+xml,a')`
- **AND** a `div` element whose `style` attribute holds `url('javascript:c()')`
- **WHEN** the editor of an administrator gets both elements
- **THEN** the editor returns both URLs

#### Scenario: A URL with no quotes

- **WHEN** the editor of an administrator gets a `style` attribute with
  `url(data:image/png;base64,AAAA)`
- **THEN** the editor returns `url('data:image/png;base64,AAAA')`

#### Scenario: A CSS string that holds the text of a URL

- **WHEN** the editor of an administrator gets a `style` attribute whose `font-family` value is a
  string that holds an escaped quote and the text `url(y)`
- **THEN** the editor returns that string as written

#### Scenario: An apostrophe after a backslash in a URL with no quotes

- **WHEN** the editor of an administrator gets a `style` attribute with `url(O\'Brien.png)`
- **THEN** the editor returns `url('O\'Brien.png')`

#### Scenario: A comment that holds the text of a URL

- **WHEN** the editor of an administrator gets a `style` attribute with the comment
  `/* url(a;b) */` between two declarations
- **THEN** the editor returns the comment and the two declarations

#### Scenario: A font element

- **WHEN** the editor of an administrator gets a `font` element whose `style` attribute holds an
  SVG `data:` URL
- **THEN** the editor returns a `span` element with that URL

#### Scenario: The sequence of the declarations of a font or strike element

- **GIVEN** a `font` or `strike` element whose `style` attribute holds a `background` declaration
  with a script URL before a `background-color` declaration
- **WHEN** the editor of an administrator gets that element
- **THEN** the editor returns a `span` element with both declarations in that sequence

#### Scenario: A declaration of a font element with the name constructor

- **WHEN** the editor of an administrator gets a `font` element whose `style` attribute holds
  `constructor: expression(1)` and a `background` declaration with a script URL
- **THEN** the editor returns a `span` element with both declarations as written

#### Scenario: A style that the author changes

- **GIVEN** a `p` element whose `style` attribute holds an SVG `data:` URL
- **WHEN** an administrator centres the text of that element
- **THEN** the editor returns the URL and the alignment

#### Scenario: A URL with no quotes that holds a bracket after a backslash

- **WHEN** the editor of an administrator gets a `div` element with the `style` value
  `background: url(img\(1\).png) no-repeat; color: red`
- **THEN** the editor returns that URL in quotes, with both brackets, and the `color` declaration

#### Scenario: A URL with no quotes that ends with a space after a backslash

- **WHEN** the editor of an administrator gets a `div` element with the `style` value
  `background:url(a\ ); color: red`
- **THEN** the editor returns the URL in quotes with the backslash and the space, and the
  `color` declaration

### Requirement: The text editor of a trusted role keeps the other rules of TinyMCE

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. The editor of a trusted role SHALL still apply the rules of TinyMCE
that remove no element, no attribute and no script URL.

#### Scenario: A b element

- **WHEN** the editor of an administrator gets a `b` element
- **THEN** the editor returns a `strong` element, as before

#### Scenario: The Enter key before an svg element

- **WHEN** an administrator presses the Enter key before an `svg` element in a paragraph
- **THEN** the caret is before the `svg` element in the new paragraph, as before an `img` element

### Requirement: The text editor of a trusted role keeps a base element and a meta refresh

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. The editor of a trusted role SHALL return each `base` element of its
content, and each `meta` element with a refresh. The two elements act in the document of the
editor. After a refresh loads another page into its frame, the editor SHALL still return the
content.

#### Scenario: A meta refresh

- **WHEN** the editor of an administrator gets a `meta` element with a refresh of one second
- **THEN** the editor returns that `meta` element
- **AND** after that time, the frame of the editor shows the other page
- **AND** the editor still returns the content with that `meta` element

#### Scenario: A base element

- **WHEN** the editor of an administrator gets a `base` element with a `target` attribute
- **THEN** the editor returns the `base` element with its attributes
- **AND** the document of the editor has the base URL of that element

### Requirement: The text editor of another role keeps the rules of TinyMCE

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. For a role that is not trusted, the editor SHALL apply the rules of
TinyMCE as before. The same SHALL apply when the page does not tell the editor that the role is
trusted. Each later requirement of this spec for "the text editor of another role" is an exception. So
are the rule for a change of a list, and the rules that other specs give each editor.

#### Scenario: A role without the post content permission

- **GIVEN** a user whose role does not have `post_content_unfiltered_html` for the post type
- **AND** content with an `img` element that has an `onerror` attribute, a `script` element and
  an `a` element with a `javascript:` URL
- **WHEN** the content editor of a post gets that content
- **THEN** the editor returns the `img` element without the `onerror` attribute, and no `script`
  element
- **AND** the editor returns the `a` element with its URL, as each text editor does
  (`text-editor-repeated-attributes`)

#### Scenario: A mark of another editor in the content of that role

- **GIVEN** the editor of a trusted role marks some elements of its document with a `data-cama-block`
  or a `data-cama-root` attribute
- **AND** a copy can bring that attribute to another editor
- **WHEN** the editor of a role that is not trusted gets a `div` element with such an attribute
- **THEN** the editor returns the `div` element without that attribute
- **AND** a `data-cama-block` attribute with another value stays

#### Scenario: A base element and a meta refresh for that role

- **GIVEN** a user whose role does not have `post_content_unfiltered_html` for the post type
- **WHEN** the content editor of a post gets a `base` element and a `meta` element with a refresh
- **THEN** the editor returns neither of them

#### Scenario: A URL of a style attribute for that role

- **GIVEN** a user whose role does not have `post_content_unfiltered_html` for the post type
- **WHEN** the content editor of a post gets a `div` element whose `style` attribute holds an SVG
  `data:` URL
- **THEN** the editor returns the `div` element without that URL

#### Scenario: A child rule of a plugin for a block in a p element, for that role (an exception)

- **GIVEN** a plugin that calls `schema.addValidChildren('+p[article]')`
- **WHEN** the editor of a role that is not trusted gets a `p` element that holds only an `article`
  element
- **THEN** the editor returns the `article` element with no empty line before or after it
- **AND** a `p` element that also holds text becomes a `div` element with the text and the `article`
  element

#### Scenario: A field that the page does not mark

- **GIVEN** a user who is not an administrator, on a page with no `data-cama-paste-keep` attribute
  around a field
- **WHEN** the editor of that field gets a `script` element
- **THEN** the editor returns no `script` element

### Requirement: The text editor of another role has three rules of the editor of a trusted role

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`, for a role that is not trusted. The editor SHALL read a `/` directly
after the name of an element as a browser reads it. The same SHALL apply to a `/` directly before
the end of a start tag. The editor SHALL keep an empty `class` attribute of a `table` or `a`
element. The editor SHALL keep one line feed directly after the start tag of a `pre` element.

#### Scenario: A "/" before the end of a start tag for that role

- **GIVEN** a user whose role does not have `post_content_unfiltered_html` for the post type
- **WHEN** the content editor of a post gets `<p><i class="fa fa-check" /> Done</p>`
- **THEN** the editor returns `<p><i class="fa fa-check"> Done</i></p>`, as a browser reads it
- **AND** a `br` element and an `img` element end at that `/` as before

#### Scenario: A "/" directly after the name of an element for that role

- **GIVEN** a user whose role does not have `post_content_unfiltered_html` for the post type
- **WHEN** the content editor of a post gets `<div/class="k">t</div>`
- **THEN** the editor returns a `div` element with the `class` attribute and the text `t`
- **AND** the text `<i/c` with no `>` after it stays text
- **AND** such a tag with a quote in it and with no `>` after it stays text too

#### Scenario: An SVG element with a raw text name for that role

- **GIVEN** a user whose role does not have `post_content_unfiltered_html` for the post type
- **WHEN** the content editor of a post gets a paragraph with an `svg` element that holds
  `<title/>`, and then a second paragraph
- **THEN** the editor returns the two paragraphs with their text, and no `svg` element

#### Scenario: An svg element that another tag ends, before a start tag with that "/"

- **GIVEN** a browser ends an `svg` element at an end tag of `p` or `br`
- **AND** a browser ends an `svg` element at a `/` after a quoted value that holds `=`
- **WHEN** the content editor of a post gets a `section` start tag with a `/` before its end,
  after such an `svg` element
- **THEN** the editor returns the `section` element with the text after that tag in it

#### Scenario: A pasted start tag with that "/"

- **GIVEN** a user whose role does not have `post_content_unfiltered_html` for the post type
- **WHEN** that user pastes `<div class="a" />`, a text and `</div>`
- **THEN** the content holds the `div` element with that text in it

#### Scenario: An empty class attribute for that role

- **GIVEN** a user whose role does not have `post_content_unfiltered_html` for the post type
- **WHEN** the content editor of a post gets a `table` element with `class=""`
- **THEN** the editor returns the `table` element with `class=""`, also after a second save

#### Scenario: One line feed after the start tag of a pre element for that role

- **GIVEN** a user whose role does not have `post_content_unfiltered_html` for the post type
- **WHEN** the content editor of a post gets a `pre` element with one line feed directly after
  its start tag
- **THEN** the editor returns the `pre` element with that line feed, also after a second save

### Requirement: The text editor of another role keeps a last br element that has an attribute

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`, for a role that is not trusted. The editor SHALL return the last `br`
element of a block when that element has an attribute that the editor writes at a save. A last
`br` element with no such attribute SHALL get the rule of TinyMCE.

#### Scenario: A br element that clears a float for that role

- **GIVEN** a user whose role does not have `post_content_unfiltered_html` for the post type
- **WHEN** the content editor of a post gets a `div` element with text and a last `br` element
  with a `style` attribute
- **THEN** the editor returns the `div` element with that `br` element, also after a second save

#### Scenario: A last br element with no attribute for that role

- **GIVEN** a user whose role does not have `post_content_unfiltered_html` for the post type
- **WHEN** the content editor of a post gets a `div` element with text and a last `br` element
  with no attribute
- **THEN** the editor returns the `div` element without the `br` element, as before

#### Scenario: A br element with an attribute that the editor of that role removes

- **GIVEN** a user whose role does not have `post_content_unfiltered_html` for the post type
- **WHEN** the content editor of a post gets a `p` element with text and a last `br` element
  with only an `onclick` attribute
- **THEN** the editor returns the `p` element with no `br` element

#### Scenario: A br element with a tabindex attribute or a class of TinyMCE for that role

- **GIVEN** a user whose role does not have `post_content_unfiltered_html` for the post type
- **WHEN** the content editor of a post gets a `div` element with text and a last `br` element
  with only a `tabindex` attribute
- **THEN** the editor returns the `div` element with that `br` element
- **AND** a last `br` element whose only attribute is a `class` with only `mce-item-` names goes

#### Scenario: A document fragment that a script gives the serializer, for that role

- **GIVEN** a `DocumentFragment` with a `p` element that has a last `br` element with a `class`
  attribute
- **WHEN** a script gives that fragment to `editor.serializer.serialize`, for a role that is not
  trusted
- **THEN** the result holds the `br` element with its attribute

### Requirement: The text editor of another role keeps the white space of a pre element that holds a code element

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`, for a role that is not trusted. In a `pre` element, the parser of
TinyMCE keeps the white space only to the end tag of an inner white-space element, such as `code`.
The editor SHALL keep each line feed and each indent of a `pre` element that holds such an element.
This SHALL apply at each read, at each save and at each paste.

#### Scenario: Lines after a code element for that role

- **GIVEN** a user whose role does not have `post_content_unfiltered_html` for the post type
- **WHEN** the content editor of a post gets a `pre` element with a `code` element and two lines
  with an indent after it
- **THEN** the editor returns the two lines with their indents, also after a second save

#### Scenario: A line feed at the start of such a pre element for that role

- **GIVEN** a user whose role does not have `post_content_unfiltered_html` for the post type
- **WHEN** the content editor of a post gets a `pre` element with two line feeds and then a
  `code` element
- **THEN** the editor returns the two line feeds, also after a second save

#### Scenario: Markup that TinyMCE reads in another way

- **GIVEN** a `pre` element whose `code` element has no end tag, and a `p` element after it
- **WHEN** the content editor of a post gets that markup, for a role that is not trusted
- **THEN** the editor returns the white space of the `p` element as one space, as before

#### Scenario: An end tag with no open element for that role

- **GIVEN** a user whose role does not have `post_content_unfiltered_html` for the post type
- **WHEN** the content editor of a post gets `<pre><code>a</code></code>`, two lines with an
  indent and `</pre>`
- **THEN** the editor returns the two lines with their indents
- **AND** a `pre` element after a `pre` element whose `code` element has no end tag keeps its
  lines

#### Scenario: A paste of such a pre element for that role

- **GIVEN** a user whose role does not have `post_content_unfiltered_html` for the post type
- **WHEN** that user pastes a `pre` element with a `code` element and then a line with an indent
- **THEN** the content holds that line with its indent
- **AND** the same paste with a comment holds it too, after the default choice of the dialog box

#### Scenario: A filter of the parser for that role

- **GIVEN** a plugin with a node filter of `editor.parser` for the `pre` element
- **WHEN** the editor of a role that is not trusted reads a `pre` element that holds a `code`
  element
- **THEN** the filter reads a text that starts with `_cama-in-` in the place of each group of
  white space
- **AND** the content of the editor does not hold that text
- **AND** a `PreProcess` listener and a `PostProcess` listener read those texts too

### Requirement: The text editor of another role keeps the white space beside an element that shows nothing

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`, for a role that is not trusted. The editor of such a role removes an
element that shows nothing, such as a `script` or a `style` element. White space beside that element
between two words SHALL stay as one space, and as written in a `pre` or `code` element. This SHALL
apply to content, to an insert and to a paste, and also beside a `noscript` element.

#### Scenario: A script element and a space between two words for that role

- **GIVEN** a user whose role does not have `post_content_unfiltered_html` for the post type
- **WHEN** that user pastes `<p>a<script>x()</script> b</p>`
- **THEN** the content holds `<p>a b</p>`, and no dialog box opens, because the editor removes the
  `script` element itself

#### Scenario: White space at each side of a style element for that role

- **GIVEN** a user whose role does not have `post_content_unfiltered_html` for the post type
- **WHEN** the content editor of a post gets `<p>a <style>x</style> b</p>`
- **THEN** the editor returns `<p>a b</p>`

#### Scenario: No white space between two words for that role

- **GIVEN** a user whose role does not have `post_content_unfiltered_html` for the post type
- **WHEN** the content editor of a post gets `<p>a<style>x</style>b</p>`
- **THEN** the editor returns `<p>ab</p>`

#### Scenario: White space between an inline element and a noscript element for that role

- **GIVEN** a user whose role does not have `post_content_unfiltered_html` for the post type
- **WHEN** the content editor of a post gets
  `<p><span>a</span> <noscript>x</noscript> <span>b</span></p>`
- **THEN** the editor returns that content, also after a second save

#### Scenario: An insert or a paste that starts with white space and such an element for that role

- **GIVEN** a user whose role does not have `post_content_unfiltered_html` for the post type
- **AND** the caret is between the two letters of `<p>xy</p>`
- **WHEN** that user pastes a space, a `style` element and `b`
- **THEN** the content holds `<p>x by</p>`
- **AND** an insert of that markup by a script gives the same

#### Scenario: White space in nested elements between two words for that role

- **GIVEN** a user whose role does not have `post_content_unfiltered_html` for the post type
- **WHEN** the content editor of a post gets `<p>a<em> <script>x()</script> </em> b</p>`
- **THEN** the editor returns `<p>a b</p>`, also after a second save

#### Scenario: An svg element with a title element between two words for that role

- **GIVEN** a user whose role does not have `post_content_unfiltered_html` for the post type
- **WHEN** the content editor of a post gets `<p>a <svg><title>t</title></svg> b</p>`
- **THEN** the editor returns `<p>a b</p>`, because it removes the two elements

#### Scenario: A character reference before such white space for that role

- **GIVEN** a user whose role does not have `post_content_unfiltered_html` for the post type
- **WHEN** the content editor of a post gets `<p>&#65 <style>x</style>b</p>`, with no `;` after the
  number
- **THEN** the editor returns `<p>A b</p>`

#### Scenario: A text that is nearly the start of a comment before such white space for that role

- **GIVEN** a user whose role does not have `post_content_unfiltered_html` for the post type
- **WHEN** the content editor of a post gets `<p>a <!- <style>x</style> b</p>` and then
  `<p>c --></p>`
- **THEN** the editor returns the two paragraphs, with `<!-` and `-->` as text

### Requirement: The text editor of a trusted role reads markup as a browser

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. The editor of a trusted role SHALL read content, an insert and a paste as
the HTML parser of a browser reads them. When TinyMCE reads the same elements, with text in the same
places, the editor SHALL give TinyMCE the markup as written. Markup that the browser reads too slowly,
such as markup above 10,000 open elements, SHALL keep the reading of TinyMCE.

#### Scenario: An i element with no end tag

- **WHEN** the editor of an administrator gets `<p>one <i>two</p><p>three</p>`, as content, as an
  insert or as a paste
- **THEN** the editor returns `three` in an `i` element, as a page shows it
- **AND** a second save returns the same markup

#### Scenario: Text that a browser moves out of a table

- **WHEN** the editor of an administrator gets
  `<b>s<table><tbody><tr><td>x</td></tr></tbody></b>tail`
- **THEN** the editor returns `tail` in the `strong` element, before the table, as a page shows it

#### Scenario: Markup that TinyMCE reads with the same elements

- **WHEN** the editor of an administrator gets a `p` element with a CDATA section
- **OR** the text of a tag with no end at the end of the content, outside an `svg` or `math` element
- **THEN** the editor returns the CDATA section as written, and that text as text in a `p` element

#### Scenario: Markup with more than 10,000 open elements

- **WHEN** the editor of an administrator gets `<p>one <i>two</p><p>three</p>`, and then 10,000
  start tags with no end tag
- **THEN** the editor returns `three` with no `i` element, as TinyMCE reads it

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

### Requirement: The text editor of a trusted role keeps an element that goes in at a caret in an svg or math element

This requirement applies to an insert, a paste and a set at the selection, at a caret in an element of
`svg` or MathML. The editor of a trusted role SHALL put an element of `svg` or MathML at the caret. A
page moves some elements of HTML out of an `svg` or `math` element, such as `p` and `b`. Where the caret
is in an element that holds no HTML, such an element SHALL go after the outer `svg` or `math` element.
That outer element SHALL keep its content. The requirements below give the exceptions.

#### Scenario: An element of svg at a caret in a g element

- **WHEN** a script inserts `<circle r="1"/><rect width="1"/>` at a caret in the `g` element of
  `<svg><g>ab</g></svg>`
- **THEN** the `svg` element of the content is
  `<svg><g>a<circle r="1"></circle><rect width="1"></rect>b</g></svg>`

#### Scenario: An element that a page moves out of an svg element

- **WHEN** a script inserts `<circle r="2"/><b>bold</b>` at a caret in the `g` element of
  `<svg><g>ab<circle r="1"/></g></svg>`
- **THEN** the `g` element holds the text `a`, the new `circle` element and the text `b`
- **AND** the `circle` element with `r="1"` is still in the `g` element
- **AND** the `strong` element stands after the `svg` element, with the caret after it
- **AND** a second save returns the same markup

#### Scenario: A caret in an element that holds HTML

- **WHEN** a script inserts `<b>bold</b>` at a caret in a `foreignObject` element of an `svg` element
- **THEN** the editor returns the `strong` element in the `foreignObject` element, at the place of the
  caret

### Requirement: The text editor of a trusted role stores a format in an svg text element as a tspan element

An svg text element is a `text`, `tspan` or `textPath` element of `svg`. A page draws no element of HTML
in it. There, the editor of a trusted role SHALL store a formatting element of HTML as a `tspan` element
with the attribute of its format. The formatting elements are `b`, `strong`, `i`, `em`, `u`, `s`, `strike`
and `span`. This SHALL apply to markup that goes in at the caret, to the Bold, Italic, Underline and
Strikethrough commands, and to each save.

#### Scenario: A bold element that goes in at a caret in a text element

- **WHEN** a script inserts `<b>x</b>` at a caret in the `text` element of `<svg><text>ab</text></svg>`
- **THEN** the `text` element holds `a<tspan font-weight="bold">x</tspan>b`
- **AND** a second save returns the same markup

#### Scenario: The Bold command on a selection in a text element

- **WHEN** an administrator selects `bc` in `<svg><text>abcd</text></svg>` and uses the Bold command
- **THEN** the `text` element holds `a<tspan font-weight="bold">bc</tspan>d`
- **AND** a second use of the command returns `<svg><text>abcd</text></svg>`

#### Scenario: A formatting element that holds text with no form in the text of svg

- **WHEN** a script inserts `<b>H<sub>2</sub>O</b>` at a caret in that `text` element
- **THEN** the `strong` element stands after the `svg` element, with the `sub` element in it

### Requirement: The text editor of a trusted role stores a line break in an svg text element as a tspan element

A page draws no `br` element in an svg text element. There, the editor of a trusted role SHALL store the
content after a `br` element in a `tspan` element with `x` and `dy` attributes. That content ends at the
next `br` element or at the end of its parent. The editor SHALL remove a `br` element with no content
after it. This SHALL apply to markup that goes in at the caret, and to each save.

#### Scenario: A br element in markup that goes in at a caret in a text element

- **WHEN** a script inserts `k<br>m` at a caret in the `text` element of
  `<svg><text x="5" y="15">ab</text></svg>`
- **THEN** the `text` element holds `ak<tspan x="5" dy="1.2em">m</tspan>b`
- **AND** a second save returns the same markup

#### Scenario: The line break of the Shift and Enter keys

- **WHEN** an administrator puts a line break between `ab` and `cd` in the `text` element of
  `<svg><text x="5" y="15">abcd</text></svg>`
- **THEN** a save returns `ab<tspan x="5" dy="1.2em">cd</tspan>` in the `text` element

#### Scenario: A br element at the end of markup that goes in before text

- **WHEN** a script inserts `k<br>` at a caret between `a` and `b` in the `text` element of
  `<svg><text x="5" y="15">ab</text></svg>`
- **THEN** the `text` element holds `ak<tspan x="5" dy="1.2em">b</tspan>`

### Requirement: The text editor of a trusted role stores a p or div element in an svg text element as a line

In an svg text element, the editor of a trusted role SHALL store a `p` or `div` element as a line. Its
content SHALL start on a new line, in the form that the requirement above gives a line break. The content
after that element SHALL start on a new line too. The content of the element SHALL get no new line when
no text is before it in the `text` element. This SHALL apply to markup that goes in at the caret, and to
each save.

#### Scenario: A p element that goes in between text

- **WHEN** a script inserts `<p>k</p>` at a caret between `a` and `b` in the `text` element of
  `<svg><text x="5" y="15">ab</text></svg>`
- **THEN** the `text` element holds `a<tspan x="5" dy="1.2em">k</tspan><tspan x="5" dy="1.2em">b</tspan>`
- **AND** a second save returns the same markup

#### Scenario: A p element that goes in before all the text

- **WHEN** a script inserts `<p>k</p>` at a caret before `ab` in that `text` element
- **THEN** the `text` element holds `k<tspan x="5" dy="1.2em">ab</tspan>`

### Requirement: An element with no form and no text goes after the svg element without the content around it

The requirements above give some elements of HTML a form in an svg text element. Others have none, such
as `img` and `sub`. The editor of a trusted role SHALL put an element with no form and no text after the
outer `svg` element. The content around that element SHALL stay, also a formatting element that held it.
An element with no form that holds text SHALL go after the `svg` element with the formatting element that
holds it.

#### Scenario: An img element in a bold element that goes in at a caret in a text element

- **WHEN** a script inserts `<b>x<img src="i.png"></b>` at a caret between `a` and `b` in the `text`
  element of `<svg><text>ab</text></svg>`
- **THEN** the `text` element holds `a<tspan font-weight="bold">x</tspan>b`
- **AND** the `img` element stands after the `svg` element

#### Scenario: An img element that a script puts into a text element

- **WHEN** a script appends an `img` element to the `text` element in the document of the editor
- **THEN** a save returns the `img` element after the `svg` element
