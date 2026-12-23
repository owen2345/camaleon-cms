# Design

## Context

TinyMCE 4.9.11 reads markup with missing or wrong end tags in another way than a browser. An
example is `<p>one <i>two</p><p>three</p>`. A page shows "three" in italics, because a browser opens
the `i` element again in each later paragraph. TinyMCE ends the `i` element with its paragraph. So
the editor showed and stored other content than the page showed.

Terms:

- **Browser reading**: the markup that an inert HTML document writes after it reads the markup. An
  inert document has no window. It runs no script and loads no file.
- **Trusted role**: a role whose markup the save scan does not refuse in the field of the editor
  (`text-editor-trusted-markup`).
- **Open elements**: the elements that a start tag opened, and no end tag ended yet.

## Decisions

### D1: TinyMCE gets the browser reading only when the two readings differ

The editor compares the tags of the elements that TinyMCE reads in the markup and in the browser
reading, and the places between the tags that hold text. When they are the same, TinyMCE gets the
markup as written. Else it gets the browser reading for the whole markup. The maintainer decided this
on 2026-12-14, and added the text places on 2026-12-23.

A browser can move text and keep the tags in their sequence. An example is
`<b>s<table><tbody><tr><td>x</td></tr></tbody></b>tail`. The table has no end tag, so a page shows
`tail` in bold before the table. The comparison has two rules:

- A browser drops a tag with no end at the end of the markup. That difference alone does not count.
- A browser reads a CDATA section as text only in an `svg` or `math` element, so it counts as text there.

The comparison does not see a part of a text that moves between two places that both hold text.

Alternative: a comparison of the text itself. It also sees that case. But TinyMCE and a browser can write
the same text with other character references or white space, and correct markup then differs.

Alternative: the browser reading at each parse. 21 spec examples failed with it, against 12 for
this decision (probe, 2026-12-14). A paste that was correct got other quotes, and a DOCTYPE and
the text of an unfinished tag at the end went.

### D2: Only the editor of a trusted role reads markup as a browser

The editor of another role keeps the rules of TinyMCE. The maintainer decided this on 2026-12-14.

### D3: The editor stores the empty paragraph that a browser makes

A browser ends a `p` element before a block, such as a `div` element. The `</p>` that is left
then makes an empty `p` element. A page shows no line for it, and Camaleon stores an empty
paragraph as `<br />`, which a page shows as an empty line. So `<p>a<div>b</div></p>` gets an empty
line after a save. The maintainer decided on 2026-12-17 that the editor stores what the browser
makes.

Alternatives:

- Drop only an empty `p` element that comes from a left-over `</p>`. This needs a mark on each `p`
  start tag of the source, to tell it from an empty paragraph of the author.
- Skip the browser reading for markup with a block in a `p` element. The wrong end tags of such
  markup then stay as TinyMCE reads them.

### D4: The browser reading wins over the repair for a block in a paragraph

The design of `ask-before-risky-paste` (D10) repairs a `p` element that holds a block in an inline
element. It makes a `div` element of the `p` element, and keeps the inline element whole. An example is
`<p class="lead"><a href="/x"><div>Card</div></a></p>`. A browser splits the `a` element in two.
The maintainer decided on 2026-12-17 that the browser reading wins there. The page shows the split
too, so the editor now shows what the page shows.

That repair stays where the two readings are the same. An example is an `a` element around a `div`
element at the top level. Another example is an insert of such an element into a paragraph.

Alternative: keep the repair before the browser reading, so that the link stays whole. The editor
then shows other content than the page.

### D5: The browser reading also applies to markup that a browser drops or changes

A browser makes a comment of a CDATA section, and ends a processing instruction at its first `>`.
It also drops the text of a tag that has no end at the end of the markup. TinyMCE keeps all three. When the
editor uses the browser reading (D1), those parts change in the whole markup. The maintainer
decided on 2026-12-17 that they follow the browser. TinyMCE already drops a DOCTYPE.

A page with scripts reads the content of a `noscript` element as text, and an inert document reads
it as markup. So the editor reads that content as a page does: it keeps it as written. Else an open
`b` element in it made each later text bold, which the page does not show.

A page reads the content of a `video` or `audio` element as markup, and ends a `p` element before
a block in it. TinyMCE reads that content as text. So for the editor of a trusted role, such an
element with a block in its content holds a block. Else a second save stored other markup.

Alternative: keep these parts as written. The browser then reads a placeholder in the place of each
part, and the part comes back after the read. The editor then shows other content than the page.

### D6: The browser reads content, inserts and pastes

The browser reading applies to content that the editor opens, to markup that a script inserts at
the caret, and to a paste. A paste with the keep choice gets it too. The maintainer decided this
on 2026-12-17.

So the dialog box lists the elements that a browser makes. For `<!---><div onmouseover="b()">`, it
lists the `div` element, where it listed a comment before. A probe pasted 150 random documents with
553 handlers and scripts. Each kept paste held each of them, and the list showed each of them.

Alternatives:

- No browser reading for a kept paste. Such a paste then changes at the next open.
- A browser reading for content only. A paste can then differ from its page.

### D7: No browser reading above 10,000 open elements or a work budget

In a document with no window, the parser of Chrome 159 searches its open elements at each token. A
probe measured 0.5 seconds for 10,000 nested elements, and 7 seconds for 50,000 `p` elements after
9,000 open ones. A document in a frame does not have this cost, but it can run scripts and load files.
So TinyMCE reads the markup alone above 10,000 open elements, or above 100,000,000 for the sum of the
open elements at each tag. The maintainer decided the limit on 2026-12-17, and the budget on 2026-12-21.

The editor counts the open elements with a model of the HTML parser of Chrome (`opensTooMany`). The
model holds the open elements, the formatting elements that a browser opens again, and the elements
that a start tag ends. The maintainer chose a count on 2026-12-18, and this model on 2026-12-22. A
test with random markup against Chrome showed that the first count was too low for some markup. One
alternative counts each start tag as an open element after the first wrong end tag. Others are a
limit on the number of start tags, a lower limit of open elements, or no limit.

A `template` element can start with a table part, and the model does not follow the rules of a table that a
browser then uses. To the end tag of that element, the count takes each start tag as an open element. With
a cell open at an end tag of a `template` element, or a tag of the `unsureInTemplate` pattern, the rule does
not end there. The model then cannot know the elements that a browser opens again. An insert or a paste that
starts with a table part gets the rule to the end of its markup (D8). The maintainer decided the rule on
2026-12-22 and its end on 2026-12-23, instead of no end, a model of the table rules, or no rule.

### D8: The editor reads only the first parse of the markup

TinyMCE parses an insert two times when the caret element cannot hold it. The second parse reads
the top block of the caret with the markup in it. A browser reading of that parse changed the
content around the caret. 52 spec examples failed, against 12 without that read (probe, 2026-12-14).
So the browser reads content, and the first parse of an insert.

The browser reads an insert and a paste in a `template` element, and content in the body. A script
can insert table cells into a table, for example over two selected cells. A browser drops a `td` tag
in a body, and also in a `td` element. So in those two elements, the text of two inserted cells went
into one cell (probe). A `template` element keeps the cells, and TinyMCE puts them into the table, as
before this change.

### D9: A modified requirement keeps its scenarios

This change modifies seven requirements of three specs, with up to 45 scenarios. `docs/ai/workflows.md`
Phase 2E asks for one to three scenarios for each changed requirement. It permits more when each
scenario states a different part of the security policy. These requirements state the content that
a role can store and the paste dialog box, so that exception applies. The maintainer decided
this on 2026-12-17.

Alternative: one to three scenarios for each modified requirement, and RSpec examples for the rest.

## Risks / Trade-offs

- The probes ran in Chrome 158 and 159. Another browser reads the markup with its own parser. The
  editor then shows what that browser shows.
- The browser reading replaces the whole markup when one tag differs. A document with one wrong end
  tag thus also loses a CDATA section or the text of an unfinished tag elsewhere (D5).
- TinyMCE writes an empty paragraph after text in a block as a `br` element, and the next save can
  change that markup again. Examples are `<blockquote>one<p></p>` and a last empty paragraph in a
  `div` element. Valid markup does the same today, for each role. The browser reading makes more
  such paragraphs (D3).
