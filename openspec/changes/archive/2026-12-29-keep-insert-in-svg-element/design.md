# Design

## Context

See `proposal.md` for the defects. Three facts of the editor of a trusted role cause them:

- For an insert, the inline elements around the caret keep the child rules of TinyMCE. An element of
  `svg` is an inline element for TinyMCE. With those rules, a `circle` element is no valid child of a `g`
  element, so TinyMCE moves the parts out.
- The step that reads the tags of an insert knows no element around the caret. It reads `<circle/>` as an
  element of HTML, where a `/` ends no element.
- TinyMCE makes each new element as an element of HTML, also in an `svg` element. A page moves such an
  element out of the `svg` element, with all the content after it.

The search for the end of a script (`scriptsOf`) and the `BeforeSetContent` listener already start with
the elements around the caret (`caretContext`). An svg text element is a `text`, `tspan` or `textPath`
element of `svg`. The form of an element of HTML is the markup of `svg` that a page draws in its place.

## Goals / Non-Goals

**Goals:**

- An element of `svg` or MathML that goes in at a caret in an `svg` or `math` element stays there.
- An insert at such a caret never takes content out of the `svg` or `math` element.
- A format, a line break and a paragraph in an svg text element are stored in a form that a page draws.
- The first save stores the same content as the second save.
- A caret in an element of HTML gets no new result.

**Non-Goals:**

- The child rules of TinyMCE outside an insert. The commands keep them, except the format commands (D8).
- A form for an element such as `img`, `sub` or a table. A page draws no such element in svg text.
- Text in a `g` element. A page draws no text there, and the editor does not know its position.
- The rules of the paste filter and of the paste dialog box. Both read a paste with the rules of HTML.
- A content load. It reads the content as a page reads it.
- The editor of a role that is not trusted. TinyMCE removes an `svg` element for that role.
- An Undo that moves a line break out of `svg`, and a paste that nests a second `svg`. Each gets a fix.

## Decisions

### D1: An element of svg or MathML around the caret gets the second set of rules

The editor has a second set of child rules, which permits more than the rules of TinyMCE. The list of the
names that keep the rules of TinyMCE for an insert leaves out each element of `svg` and MathML. So
TinyMCE puts the markup at the caret. The option that lost is a list of the valid children of each
element of `svg`: a custom element in an `svg` element still fails.

### D2: The step that reads the tags starts with the elements around the caret

A `/` at the end of a start tag then ends an element of `svg` or MathML in the insert, as in content.
Each step of a paste before the paste filter reads the paste in the same way. The option that lost is
an end tag after each such element: the step must then know those elements too.

### D3: An element of HTML with no form goes after the outer svg or math element

The insert can hold an element that a page moves out of an `svg` or `math` element, such as `p`. This
decision applies when the caret is in an element that holds no HTML, such as `g`. At a caret in an svg
text element, it applies only to an element with no form (D6, D7, D10). The `BeforeSetContent` listener
moves the caret to the place after the outer `svg` or `math` element, before TinyMCE reads the selection.
The outer element has only elements of `svg` or MathML between it and the caret.

The editor asks a browser which elements go. The inert document reads the markup in a copy of the
elements around the caret. Each element of HTML at the top level of that reading is such an element.

Options that lost:

- **The editor stores what a page reads:** the content after the caret then leaves the `svg` element.
- **The element stays in the svg element:** two saves then store two results.
- **A `foreignObject` element around the element:** that element needs a size, and it draws a box.

### D4: Markup with both kinds of element goes in two parts

An element of `svg` or MathML of the markup stays at the caret, also after an element of HTML. In a place
after the `svg` element, it is an element of HTML for a page. From the first element that goes by D3 on,
each element of HTML, each text and each comment go too. From a later element whose text HTML reads in
another way, such as `script`, all the markup goes. The part that stays goes in first, as its own insert.

### D5: Markup that a script sets at the selection gets the same result

TinyMCE reads the range of `selection.setContent` before it fires the `BeforeSetContent` event. So for
that call, the listener stops the default action and sets the two parts itself. TinyMCE also calls
`selection.setContent` itself during an insert. That call carries the marker of TinyMCE, and it stays as
it is. The option that lost leaves such markup as it is: a script then still breaks the `svg` element.

### D6: A format in an svg text element is a tspan element

A `tspan` element with an attribute such as `font-weight` draws the format of an element of HTML. So in
an svg text element, the editor stores:

- `b` and `strong` as `<tspan font-weight="bold">`
- `i` and `em` as `<tspan font-style="italic">`
- `u` as `<tspan text-decoration="underline">`, and `s` and `strike` with `line-through`
- `span` as `<tspan>`

The `tspan` element keeps each attribute of the element, such as `class` and `style`. When the element
already has the attribute of its format, that value stays. On a selection, the Text color button writes
`fill` in place of `color`, because svg draws the fill. A background colour has no form. An `a` element of
HTML becomes an `a` element of svg. The option that lost adds elements such as `sub`: each needs a decision.

### D7: A line break in an svg text element is a tspan element with x and dy attributes

A `br` element starts a new line. The content after it goes into a `tspan` element, up to the next `br`
element or the end of its parent. That `tspan` element has `dy="1.2em"`, and the `x` value of the nearest
svg text element with an `x` attribute, else `0`. A `br` element with no content after it is removed: an
empty `tspan` element moves no text. The option that lost puts a character of no width into that
element: the content then holds a hidden character.

The content after the last `br` element of an insert can be after the caret, in the document. So that
element stays a `br` element until the `SetContent` event after the insert, where the editor makes the line.

### D8: A format command puts the tspan element into the document of the editor

After the `apply`, `toggle` and `remove` functions of the formatter, the editor reads each svg text element.
It puts a `tspan` element in the place of each formatting element of HTML there. In each other element of
`svg` or MathML that holds no HTML, it removes the formatting element, because a page ends the `svg` element
there. The bold, italic, underline and strikethrough formats get a `tspan` form in the format list, so a
button shows and removes them. The schema gets a child rule for a `tspan` element, which a second format in
it needs. The option that lost changes the element only at a save: the editor then shows no format.

### D9: A save gives the same forms, for each path

A script, a plugin or a key can put an element of HTML into an svg text element with no insert and no
format command. An example is the line break of the Shift and Enter keys. So a serializer filter gives
each such element the form of D6, D7 and D10. An element with no form goes after the outer `svg` or
`math` element, and the content after it stays. At a save, that content is no part of an insert. The
document of the editor keeps the element of HTML until the next content load.

### D10: A p or div element in an svg text element is a line

The content of a `p` or `div` element starts on a new line, and so does the content after that element.
The editor puts a `br` element in the place of each of its two tags, and D7 makes the lines. The start
tag gets no `br` element when no text is before it in the outer `text` element. The first line then
stays at the position of that `text` element. The option that lost is D3 for such an element: a paste of
two paragraphs then leaves the `svg` element.

### D11: An element with no form and no text goes without the content around it

An `img` element has no form and no text. From an svg text element, such an element goes after the outer
`svg` or `math` element, and nothing goes with it. The content around it stays, also a formatting element
that held it. So `<b>x<img></b>` gives a bold `tspan` element with `x`. An element with no form that holds
text, such as `sub`, goes by D3 and D4, with the formatting element that holds it. The option that lost
gives each element with no form the rule of an `img` element: `H<sub>2</sub>O` then leaves `HO` in the
`text` element.

## Risks / Trade-offs

- [The editor changes markup of the author in svg text] → no page keeps it, and the guide lists the forms.
- [The line height and the `x` value of a line are a convention] → the author can change both attributes.
- [Markup with both kinds of element goes in as two inserts] → the first one makes no undo level.
- [An insert at such a caret gets another result than before] → the upgrade guide names the change.
