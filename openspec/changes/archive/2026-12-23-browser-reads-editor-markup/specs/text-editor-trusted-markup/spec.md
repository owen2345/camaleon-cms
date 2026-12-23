## ADDED Requirements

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
- **OR** the text of a tag with no end at the end of the content
- **THEN** the editor returns the CDATA section as written, and that text as text in a `p` element

#### Scenario: Markup with more than 10,000 open elements

- **WHEN** the editor of an administrator gets `<p>one <i>two</p><p>three</p>`, and then 10,000
  start tags with no end tag
- **THEN** the editor returns `three` with no `i` element, as TinyMCE reads it

## MODIFIED Requirements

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

### Requirement: The text editor of a trusted role keeps each element, attribute and script URL

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. A trusted role is a role that the save scan lets store unfiltered
markup in the field of the editor. The editor of such a role SHALL return each element, each
attribute and each script URL of its content. This SHALL apply to content that the page loads,
that the author writes, and that a script inserts. An element with no content and no attribute is
an exception.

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

- **GIVEN** TinyMCE reads the content of a `title` element as raw text, to its end tag or to
  the end of the markup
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
