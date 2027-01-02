# Design

## Context

See `proposal.md` for the defect. Four steps read markup that goes in at the caret. The first three read
it as content of HTML:

- The `BeforeSetContent` listener, which ends an open comment, section, tag and raw text element.
- The browser reading of a trusted role, which reads an insert in a `template` element.
- The parse of TinyMCE, whose patterns for a `script` element and for an element with raw text ask the
  search for the end (`scriptsOf`).
- The browser itself, which reads the result with the element at the caret.

The search already follows the namespace of each open element of a source. One step of the trusted role
already gets the start tags of the elements around the caret (`sidesOfCaret`, `context`).

## Goals / Non-Goals

**Goals:**

- At a caret in an element of `svg` or MathML, the four steps read the same markup in the same way.
- An insert that ends in an open comment, section or tag at such a caret ends with no error. It stores
  no marker of TinyMCE.
- A caret in an element of HTML costs no new work and gets no new result.

**Non-Goals:**

- The place that TinyMCE gives a block at such a caret. TinyMCE moves a `p` element out of a `g` element,
  and the `svg` element can lose its tags. That result is older and stays.
- A marker of TinyMCE in an open `template` element of an insert. That result is older too.
- The paste filter and the paste dialog box. They read a paste before the insert, with no caret.
- The editor of a role that is not trusted. TinyMCE removes an `svg` element for that role.

## Decisions

### D1: The search starts with the elements around the caret

The search opens the start tags of those elements in its list of namespaces before it reads the source.
The places in its result stay those of the source. The listener and the parse set those start tags for
the time of their work. Each other caller gets a search with no such element.

Options that lost:

- **The start tags as a prefix of the markup:** each place of the result then needs a correction. The
  listener must also remove the prefix from its result.
- **A second search for an insert:** two searches must then keep the same rules.

### D2: No tag of the markup ends an element around the caret

A browser reads an insert as a part of a document, with rules of its own (the fragment rules). There, an
end tag such as `</svg>` ends no element around the caret. A start tag such as `<p>` ends only the
elements of the insert, and the text after the `p` element is content of `svg` again. So the list of
namespaces keeps a floor: the elements below it stay open.

Option that lost:

- **The rules of a page for those elements:** after `</svg>`, the search then reads a `style` element as
  HTML. A browser reads a comment there, and the insert stops with the same error.

### D3: The browser reading uses the element at the caret

The browser reading of a trusted role parses an insert in a `template` element. At such a caret, it
parses the insert in a copy of the elements around the caret. The inert document then reads the markup
as the document of the editor reads it.

Option that lost:

- **No browser reading at such a caret:** TinyMCE then reads a tag in the text of a comment.

### D4: Only a trusted role, and only for markup at the caret

The elements around the caret come from the selection. The editor reads them for a `BeforeSetContent`
event at the selection, and for a parse of an insert. Content, a save and each other parse keep a search
with no such element.

## Risks / Trade-offs

- [The list of namespaces has the rules of a page] → D2 covers the rules that end an element around the
  caret. A fuzz of inserts compares the result with what a browser reads with the fragment rules.
- [A step keeps the elements of an earlier insert] → each step sets them in a `try` block and puts the
  earlier value back.
- [An insert at such a caret gets another result than before] → only where a browser reads the markup in
  another way than HTML. The upgrade guide names the change.
