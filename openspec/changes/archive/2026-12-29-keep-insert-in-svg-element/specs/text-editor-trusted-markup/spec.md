# Spec Delta

## ADDED Requirements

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
- **AND** a paste of that markup gives the same content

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

### Requirement: The text editor of a trusted role stores a text colour in an svg text element as the fill

A page draws the fill of an svg text element, and not its CSS colour. There, the editor of a trusted role
SHALL store the colour of the Text color command in the `fill` property of a `tspan` element. A second use
of the command with that colour SHALL take the colour away.

#### Scenario: The Text color command on a selection in a text element

- **WHEN** an administrator selects `bc` in `<svg><text>abcd</text></svg>` and uses the Text color command
  with `#ff0000`
- **THEN** the `text` element holds `a<tspan style="fill: #ff0000;">bc</tspan>d`
- **AND** a second use of the command with that colour returns `<svg><text>abcd</text></svg>`

### Requirement: The text editor of a trusted role stores a line break in an svg text element as a tspan element

A page draws no `br` element in an svg text element. There, the editor of a trusted role SHALL store the
content after a `br` element in a `tspan` element with `x` and `dy` attributes. That content ends at the
next `br` element or at the end of its parent. A `br` element at the end of a formatting element SHALL
start its line after that element. The editor SHALL remove a `br` element with no content after it. This
SHALL apply to markup that goes in at the caret, and to each save.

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
