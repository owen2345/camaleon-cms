# Design

## Context

See `proposal.md` for the defect. The rule for a `script` element is already in the code. An object in
the schema of TinyMCE takes the place of the pattern for `script` (`scriptEndPattern`). The object asks a
search (`scriptsOf`), which reads the markup as a browser reads it and follows the namespace of each open
element. TinyMCE keeps one such pattern for each element with raw text.

## Goals / Non-Goals

**Goals:**

- In an `svg` or `math` element, TinyMCE reads the same end of such an element as a browser.
- Content with no `svg` or `math` element costs no new search.

**Non-Goals:**

- The end of such an element of HTML. TinyMCE ends `<title>` at `</titlex>`, and a browser does not. That
  rule stays.
- A repair of content that an earlier save stored with a comment start and no end.

## Decisions

### D1: The search for scripts also keeps each element of svg or MathML with a raw text name

The search already keeps such an element in its list of open elements. It now records the start of its
content and, when a token ends the element, the place of that token. The end has a length of 0 when the
token is no end tag of the element, as for a script.

Options that lost:

- **A change of the markup before TinyMCE reads it:** each listener of a plugin then gets changed text.
  Each later step of the editor must know the change too.
- **The stated limit:** the page hides content after such an element, and each save adds a paragraph.

### D2: One object for each name asks the search, and keeps the pattern of TinyMCE for HTML

The object has the form of `scriptEndPattern`: a `lastIndex` property and an `exec` method. For an element
that the search recorded, it gives the end that the search found. For each other start tag, it gives the result of
the pattern that it replaces. The search runs only for markup with an `svg` or `math` element, or with a
`template` element and a `col` tag, as before.

Options that lost:

- **One object for all names:** TinyMCE gives the `exec` method only the markup. An element that the
  search did not record needs the pattern of its own name.
- **The end rule of a browser for such an element of HTML too:** that rule changes content outside an
  `svg` element, which is a non-goal.

### D3: The schema gives the object when a caller asks for the patterns

The media plugin of TinyMCE sets a `RegExp` for `iframe`, `video`, `audio` and `object` in its own
`PreInit` listener, after the listener of Camaleon. So `getSpecialElements` of each schema of Camaleon
puts the object in the place of each `RegExp` that it finds, at each call. An object that a plugin sets
stays as it is.

Options that lost:

- **A second listener after the plugins:** the `setup` function cannot add a listener after the listener
  of a plugin.
- **A limit for those four names:** the same defect then stays for them.

### D4: The rule applies to each role

The schema of an editor is the same for each role, as for the `script` rule. For a role that is not
trusted, TinyMCE then removes the content that a browser reads in such an element. `proposal.md` names the
effects.

One case keeps the rule of TinyMCE. For a role that is not trusted, TinyMCE removes the `svg` element. It
keeps some of these elements as elements of HTML, such as `video` and `textarea`. The next load ends such
an element at its first end tag. So the first load ends it there too, and a save is stable.

An insert of that role also loses each element with raw text that TinyMCE removes, such as `title`. It
loses the element up to where a browser ends it.
TinyMCE can parse an insert two times, and its second parse has no `svg` element around that element.

Options that lost:

- **The rule only for a trusted role:** each other role then keeps the text after an end tag in a comment,
  such as `-->`.
- **The rule of a browser also for an element that TinyMCE keeps:** the first save then puts the content
  after the element into it. The second save moves that content out.
- **The editor cuts the content after the first end tag:** content that a page shows is then lost.

### D5: The content of such an element is stored as the editor document writes it

TinyMCE shows the content in a document of its own, the editor document. It keeps the content of such an
element as one text and writes it into that document. A browser reads it there, and the serializer reads
the markup that the browser writes. So `<!y</title>` is stored as `<!--y</title-->`. A
browser reads the same comment from both.

Option that lost:

- **The markup of the author for that content:** the serializer reads only the editor document, which
  does not hold that markup.

### D6: Three cases have a rule of their own

- **A `plaintext` element of HTML in such an element:** no tag ends a `plaintext` element. So the element
  around it has no end for a browser. TinyMCE writes its end tags into the text of the `plaintext`
  element, and that text grew at each save. So an element that is open at a `plaintext` start tag ends at
  the first end tag with its name after that start tag. An end tag before the `plaintext` start tag ends
  no element for a browser: it is in a comment or in a value.
- **A `noscript` element of HTML in such an element:** TinyMCE serializes a copy of its document that runs
  no script. That copy writes the text of a `noscript` element with character references. A serializer
  filter writes them as their characters, as TinyMCE does for a `noscript` element that it parses.
- **An insert with the caret text in such an element:** a tag with no end can follow the element. The
  caret text then stays when no end tag of its own ends the element. Before, the caret text stayed only
  when the raw text went up to the end of the insert.

Option that lost:

- **No rule for these cases:** the text of the `plaintext` element then grows at each save. So does the
  text of the `noscript` element.

### D7: The serializer gets a copy for a noscript element of svg or MathML

At a save, TinyMCE writes each character reference in the text of a `noscript` element as its character.
In an `svg` or `math` element, a browser reads markup there, so that step made a tag of `&lt;img&gt;`. The
serializer now gets a copy of the document. In that copy, each `&` in such a `noscript` element is
written as `&amp;`, so `&lt;` is `&amp;lt;`. The step of TinyMCE then gives the text as written.

Options that lost:

- **The end rule of TinyMCE for such a `noscript` element:** the editor then stores a comment start with
  no end again.
- **No change:** the first save of a trusted role makes markup of hidden text.

## Risks / Trade-offs

- [A plugin expects the rule of its `RegExp` in an `svg` element] → The upgrade guide tells the plugin
  developer to set an object.
- [The search costs time for long markup with an `svg` element] → The search keeps its last result, and
  its limits stay as they are. Content with 4,000 `svg` elements loads in the same time as before.
- [The editor of a role that is not trusted removes content that a page already hid] → `proposal.md` and
  the upgrade guide name that effect.
