# Design

## Context

See `proposal.md` for the three cases. They have one cause. TinyMCE shows the content in a document of its own, the
editor document. The parser of TinyMCE changes each CDATA section into a comment that starts with
`[CDATA[`. The serializer changes each such comment into a section. So the editor document does not tell a
section from a comment.

The parser of TinyMCE also removes a formatting element that holds only a section, during its parse. It
keeps such an element when it holds a comment.

## Goals / Non-Goals

**Goals:**

- After a save of a trusted role, a page shows no text that the content hid.
- A section that a page shows stays a section, as the author wrote it.

**Non-Goals:**

- The editor of a role that is not trusted. It keeps the rules of TinyMCE.
- A repair of content that an editor stored before this change.

## Decisions

### D1: The place decides the stored form

A comment that starts with `[CDATA[` is stored as a CDATA section only when two conditions are true. The
parent of the comment is an element of HTML, and the text of the comment holds no `>`. A browser then reads
the section as a comment. A text with no `]]` at its end gets it in that section, as TinyMCE wrote it
before. In each other place, the editor stores `<!--[CDATA[x]]-->`.

So `<p><![CDATA[x]]></p>` stays as written, which a scenario of `text-editor-trusted-markup` already
states. The stored content of most sites does not change.

Options that lost:

- **A comment in each place:** a section of HTML then changes to `<!--[CDATA[x]]-->` at the next save of
  each post. The page shows the same, so that change gives the author nothing.
- **Only keep the formatting element:** a comment in an `svg` element then still becomes a section, and so
  does a comment with a `>`.

### D2: Two marks in the editor document tell a comment from a section

The function `carryNames` prepares markup for the parser of TinyMCE. It gives a mark to each comment that
a browser reads as a comment:

- A comment that starts with `[CDATA[` gets the mark at the start of its text.
- A CDATA section in an element of HTML, with no `>` in its text, becomes a comment with the mark.

The serializer removes the mark and chooses the form (D1).

TinyMCE parses the markup of an insert two times. The first parse changes a section into a comment that
starts with `[CDATA[`, and the second parse reads only that comment. So a section that the parser of the
editor reads gets a second mark, in a node filter of that parser. The serializer always writes a section
for the second mark.

Each mark holds a random text that the page makes when it loads, as the other marks of the editor do. No
stored content holds a mark.

Options that lost:

- **A node filter after the parse:** TinyMCE removes the formatting element during the parse. After the
  parse, the tree of TinyMCE does not tell where the section was.
- **A change of the empty-element test of TinyMCE:** each editor of the page shares that test, also the
  editor of another role.

### D3: The mark of a comment applies where the other marks of the editor apply

`carryNames` already adds the other marks of the editor for content, for an insert and for a paste. The
mark of this change uses the same condition. A second run finds the mark and adds no second one.

The markup of an insert or a paste goes into the element at the caret. So `carryNames` reads a section of
such markup in the elements of SVG or MathML around the caret. A browser reads a section as text there.

Option that lost:

- **The mark only for content that a page loads:** TinyMCE then writes such a comment of an insert or a
  paste as a section again.

### D4: The paste dialog box lists such a comment in its stored form

The paste filter lists each comment and each section that it removes. It lists a comment with the mark in
the form that a save gives it (D1), without the mark. The author then sees in the list what a save stores.

Option that lost:

- **The comment with its mark:** the list then shows a text of the editor that no content holds.

## Risks / Trade-offs

- [A script reads the editor document with the `raw` format, and gets a mark] → The other marks of the
  editor have the same limit. The upgrade guide names it.
- [An author moves such a comment into an `svg` element in the editor] → The serializer reads the parent
  at each save. So the editor stores a comment there.
- [A formatting element with only such a comment now stays] → TinyMCE already keeps such an element for
  each other comment. The upgrade guide names the change.
