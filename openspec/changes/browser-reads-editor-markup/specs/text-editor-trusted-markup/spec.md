## ADDED Requirements

### Requirement: The text editor of a trusted role reads markup as a browser

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. The editor of a trusted role SHALL read markup as the HTML parser of a
browser reads it. This applies to content, to markup that a script inserts and to a paste. When
TinyMCE reads the same elements in the markup, the editor SHALL give TinyMCE the markup as written.
Markup with more than 10,000 elements that no end tag ends SHALL keep the reading of TinyMCE.

#### Scenario: An i element with no end tag

- **WHEN** the editor of an administrator gets `<p>one <i>two</p><p>three</p>`, as content, as an
  insert or as a paste
- **THEN** the editor returns `three` in an `i` element, as a page shows it
- **AND** a second save returns the same markup

#### Scenario: Markup that TinyMCE reads with the same elements

- **WHEN** the editor of an administrator gets a `p` element with a CDATA section
- **OR** the text of a tag with no end at the end of the content
- **THEN** the editor returns the CDATA section as written, and that text as text in a `p` element

#### Scenario: Markup with more than 10,000 elements that no end tag ends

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
