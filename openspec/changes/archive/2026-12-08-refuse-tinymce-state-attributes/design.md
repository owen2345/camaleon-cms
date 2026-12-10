# Design

## Context

See `proposal.md`, "Why". The remedy rule of `docs/security/permissions.md` refuses content at save
and never changes it.

## Decisions

### D1: Refuse each `data-mce-` name, not only the names that TinyMCE writes back

The scan refuses each attribute whose name starts with `data-mce-`. A list of the names that TinyMCE
writes back today is not sufficient. A plugin filter, such as the `data-mce-kept-tag` filter of
`camaleon_editor`, can read another name. A later TinyMCE can do that too.

A save in TinyMCE removes only some of these names. The serializer removes only a fixed list of
names, and the media plugin removes the names of a placeholder. So content that an author saves can hold one, such as a name typed in the source view
or `data-mce-fragment` on a pasted media element. The table plugin also writes `data-mce-border`
names when `table_style_by_css` is true. `camaleon_editor` removes its own names at serialize.

### D2: Refuse in the shared detector

The rule is in `UnsafeMarkup`, so each caller gets it: post content, the summary, custom field
values and the contact form plugin. Some of these values open in a text editor, such as post
content and the value of an `editor` custom field. A value that no text editor opens loses nothing,
because such a name has no use there. An example is the summary, which the post form shows in a
plain text area.

### D3: Read the name in any case

The match ignores case, so the rule does not depend on how a parser writes a name. Both parsers of
Loofah write each attribute name in lowercase, so a scan gives the scrubber no capital letters. The
flag keeps the rule for a name that another caller gives the scrubber.

### D4: Refuse a `data-*` or `aria-*` name with a dot

The scan admitted a name such as `data-a.data-mce-href` by its shape. TinyMCE reads an attribute
name as `[\w:-]+`, so it splits that name at the dot and reads `data-mce-href` as an attribute of
its own. The scan now admits no dot in a `data-*` or `aria-*` name, so each name that it admits is
also one name for TinyMCE. This also closes `data-a.onclick`, which became an `onclick` attribute.

### D5: Refuse a value with no quotes that TinyMCE splits

TinyMCE reads an attribute value with no quotes in another way than the HTML parser does. It ends
the value at each white space character of JavaScript, such as a no-break space. It also reads a
quote in the value as the start of a quoted value, which can end after the `>` of the tag. So
TinyMCE read `title=a`, a no-break space and `onclick=x()` as two attributes. The scan saw only a
`title` value.

The scan now refuses a start tag with such a value. It refuses only a quote and the white space
characters of JavaScript that are no HTML white space (the decision of the user). So a value such
as `href=/page?id=5` still saves. The check reads the source text, because the HTML parser drops
an attribute whose name the tag already has. An end tag gets no such check: TinyMCE reads an end
tag with attributes as text (D7).

### D6: Refuse each tag that a value ends inside of

The HTML parser drops a tag that the value ends inside of, such as a tag with a quoted value that
does not end. TinyMCE reads that tag and its attributes. The scan already compared the tag names
in the value with the names in the parse. It missed a dropped tag in two cases. An end tag, such
as `</p>`, makes an empty element with the name of the dropped tag. A white space character of
JavaScript after the name of the dropped tag hides that name from the comparison.

The check of D5 reads each tag to its end. So it also refuses a start tag or an end tag that the
value ends inside of.

### D7: Refuse a tag that TinyMCE ends at another place or reads as text

TinyMCE reads the attributes of a start tag as groups: white space, text with no quote, then a
value in quotes. When it cannot read the next group, it ends the tag at the next `>`. That `>` can
be inside a value in quotes, and TinyMCE then reads the text before it as attributes. So TinyMCE
read `<p title="x"id=" onclick=x() >">` as a tag with an `onclick` attribute. The scan saw only a
`title` value and an `id` value.

TinyMCE also reads some tags as text, and then reads a tag inside of that text:

- An end tag that is not `</name>`, such as `</p <p onclick=x()>>`. The HTML parser drops the
  attributes of an end tag.
- A start tag with `/` and more text after its name. The HTML parser drops an attribute whose name
  the tag already has, with its value.
- A DOCTYPE that is not in capitals, such as `<!doctype <p onclick=x()>`. The HTML parser drops a
  DOCTYPE in any case.

The comparison of the tag names did not see such a tag when another element gave the missing name.
An end tag such as `</p>` makes an element, and the parser copies an element such as `i`.

The check of D5 now also reads the end of each tag as TinyMCE does. It refuses a tag that TinyMCE
ends at another `>` than the HTML parser, or reads as text. It also refuses a DOCTYPE that is not
in capitals. The rule of D5 holds: the scan refuses only what TinyMCE reads in another way. So
`<p title="a > b" id="c">` and `<!DOCTYPE html>` still save.

A tag such as `</p >` no longer saves, because TinyMCE reads it as text. A tag such as
`<p title="a > b" >` no longer saves too, because TinyMCE ends it at the `>` in the value.

The HTML parser and TinyMCE read a DOCTYPE in capitals to the next `>`. So the check reads no tag
inside of such a DOCTYPE. A quote inside of the DOCTYPE starts no value for the two parsers. A
check that reads such a quote as the start of a value does not read the tags after the DOCTYPE.

### D8: The text editors keep the first of two attributes with one name

The HTML parser keeps the first of two attributes with one name and drops the second one. So the
scan reads only the first one. TinyMCE stored the second `style`, `href` or `src` at a save. So a
save by an administrator stored a `style` value that the scan refuses, such as `position: fixed`.
TinyMCE drops a script URL and a script in CSS itself, so it stored no script.

The scan refuses no second attribute (the decision of the user): the parser reads such markup as
the HTML standard says. The text editors of Camaleon now read it as the parser does. A node filter
in the `setup` of `cama_get_tinymce_settings` removes each later attribute with a name that the
element already has.

TinyMCE parses markup that `insertContent` puts at the caret two times when that markup is not
valid there. An example is a paragraph at a caret in a paragraph. The first parse runs no node
filter, and the serializer of TinyMCE then wrote the last attribute of each name. So the node
filters of the second parse got one attribute.

The `setup` thus also wraps the `parse` function of the editor parser (the decision of the user).
The wrap removes the later attributes after such a first parse. Two options lost for this case: a
record of it as a limit, and a `BeforeSetContent` filter, which writes each inserted markup again.

A schema can admit an element by a pattern, such as `valid_elements: '*[*]'`, and then does not
hold the name of that element. The node filter got only the names of the schema, so TinyMCE stored
the last attribute of such an element. The wrap of `parse` thus also gives the filter to each tag
name of the markup before the parse (the decision of the user). One option lost: a record of such
an editor as a limit.

Another node filter can read an attribute of an element by its name, and TinyMCE then gives the
last one. The placeholder filter of the media plugin copied that last value to its placeholder.
The filter of TinyMCE that makes a `span` from a `strike` element wrote a new value to the last
`style` attribute. The first-attribute filter then removed that attribute. So the `setup` puts its
filter first in the list of each name. TinyMCE finds a node filter by the name of the node, so the
output name of a schema rule gets the filter too.

The `setup` reads the lists of the node filters one time for all new tag names of a parse. A read
for each name took a time that grows with the square of the number of names. The save scan admits
a DOCTYPE in capitals with many tag names, and such a content froze the editor.

An old TinyMCE 4, such as 4.7.4, cannot give these lists: its parser has no `getNodeFilters`
function. The gemspec admits such a release. The editor then starts, and the filter keeps the
place that `addNodeFilter` gave it. So the filter runs after each node filter that TinyMCE added
before it, such as the one for a `strike` element.

The paste plugin of TinyMCE parses a paste with a parser of its own, which the node filter and the
wrap do not see. The serializer of the paste plugin wrote the last attribute of each name. So the
paste filter of the `setup` also removes the later attributes of pasted markup (the decision of
the user). The filter removes the later attributes before it removes an unsafe one, so a later
attribute cannot take the place of the first one. A record of the paste as a limit lost.

The paste plugin gives a paste with a mark of Word to its Word filter first. The class `MsoNormal`
is such a mark. That Word filter wrote the last attribute of each name, before the paste filter of
the `setup` got the paste. So the `setup` removes the later attributes before the paste plugin
reads the paste (the decision of the user). A listener of the `paste` event gives the plugin a
clipboard object with the new markup. A wrap covers the `pasteHtml` function of the plugin.

The `setup` changes only the text of a tag that has two attributes with one name. It does not
write the whole paste again. The paste plugin removes some markup of Word with expressions on the
text of the paste. `<![if !supportLists]>` is such markup, and a serializer writes it in another
form. The `setup` keeps its change only when the parser of TinyMCE reads the same markup in it,
without the later attributes. That parser raises an error for some markup, such as a tag with the
name `constructor`, and the paste then stays as it was.

The `setup` reads the markup as the parser of TinyMCE does. It uses the two expressions of that
parser, and adds a `>` after the markup. It reads the content of a raw text element, such as
`style` or `textarea`, as text. Without that `>`, an expression takes exponential time for a tag
that the markup leaves open. Without the rule for raw text, one text that looks like a tag makes
the comparison with the parser fail. Each later attribute of the paste then stays.

This removal before the paste plugin is a best effort, and two limits stay (the decision of the
user). The paste plugin changes the text of a paste with its own expressions after the `setup`
read it. Its Word filter removes some tags, such as `img`, `style` and `meta`, and each comment.
Its trim step cuts the text at a `<body` text. A tag can thus get two attributes with one name
only after that read, and the Word filter then writes the last one.

The `setup` also reads the content of an element with `data-mce-bogus="all"`, which the Word
filter skips. A crafted text there can hide a later tag from the `setup`. One option lost: no
removal before the paste plugin, with each Word paste as a recorded limit.

Three options lost. The scan can refuse each second attribute, or only a second `style`. The scan
can also read the value that the parser drops.

Two kinds of editors get no such filter, and this limit stays. A page that gives its own `setup`
to `cama_get_tinymce_settings` replaces the `setup` of Camaleon. A page can also start TinyMCE
without `cama_get_tinymce_settings`. A plugin that adds to the editor with
`tinymce_global_settings["setups"]` keeps the filter.

### D9: The scan does not refuse a style value that TinyMCE writes in another way

TinyMCE writes each `style` value again at a save in a text editor, and its reader of CSS is no
CSS parser. It splits the declarations at each `;`, and then decodes a hex escape. So it reads
`font-family: a\3b position\3a fixed` as two declarations, and a save stores `position: fixed`,
which the scan refuses. TinyMCE also drops a declaration with `expression(`, `/*` or `*/`, and
keeps the text after the next `;`.

The scan admits `font-family: a\3b position\3a fixed` only with Loofah 2.25.3 or later, which keeps
a CSS escape as written. An earlier Loofah decodes the escape, and the scan then refuses that
value.

This limit stays (the decision of the user). A role that the scan does not trust cannot put such a
declaration on a page alone. An administrator must first save the content in a text editor. The
save stores CSS only, and no script.

Two options lost. The scan can refuse a backslash with a hex digit, `expression(`, `/*` and `*/`
in a style value. That rule is one more refusal for a rare value, and it closes only the
differences that are known today. A filter of the text editors can keep the style text as the
author wrote it. That filter is partial: the cell properties dialog of the table plugin still
stores the decoded CSS.

The user plans a warning at a save by a trusted role as a change of its own. The warning tells the
author when the stored content passed the scan and the new content does not.

### D10: The text editors remove no URL value

By default, TinyMCE removes an `href` or `src` value that it reads as a script URL. Such a value
holds the text `javascript:`, `vbscript:` or `mhtml:` at any place, also after a percent decode.
TinyMCE also removes a `data:` URL that is no image. Its parser removes the value before the
first-attribute filter of D8 gets the attributes. So a later attribute of that name took the place
of the first one.

The scan admits such a first value when the text is not the scheme, as in
`/page?next=javascript%3Avoid(0)`. So a save by an administrator stored a later `href` that the
scan did not read, such as `ms-msdt:x`. The scan refuses that value as a first `href`. TinyMCE
removed a script URL in the later value too, so the save stored no script.

The `setup` of `cama_get_tinymce_settings` now sets `allow_script_urls` to true (the decision of
the user). The parser and the serializer of the editor then remove no URL value. So the
first-attribute filter gets each attribute, and the editor keeps the first one. The editor also
keeps a single value with that text, which TinyMCE removed before. This follows the remedy rule:
the scan refuses a script URL of a role that it does not trust. The editor does not change the
content of a trusted role.

The setting has three results:

- A trusted role can store a script URL through a text editor. Before, TinyMCE removed it.
- An `iframe` with a `javascript:` `src` runs its script in the document of the editor. The media
  plugin shows a live preview of an `iframe`. The editor already ran the `on*` handlers of loaded
  content, and only a trusted role can store such an `iframe`.
- The first-attribute filter is now the only guard against a later script URL in a text editor.
  The scan admits `<a href="/safe" href="javascript:alert(1)">`, because the HTML parser drops the
  second `href`. Before, TinyMCE removed that second value, also in an editor without the filter.

So the `setup` sets the value, and the default settings do not hold it. An editor of a page that
gives its own `setup` has no first-attribute filter, and it keeps the URL filter of TinyMCE. The
settings of a page win. A page that gives `allow_script_urls: false` gets the URL filter of
TinyMCE. A later attribute can then take the place of a removed one (a known limit).

A paste does not change. The paste plugin parses each paste with a parser of its own, which has
the URL filter of TinyMCE.

Four options lost. A narrow rule in the `setup` can remove only a value whose scheme is a script
scheme. That rule keeps a guard for a later script URL, and it copies the URL rule of TinyMCE into
Camaleon. The `setup` can remove the later attributes in the text of the markup before the parse,
and TinyMCE then still removes the first value. The scan can refuse a URL value that TinyMCE
removes. The fourth option is a record of the limit.

### D11: Refuse a numeric character reference that TinyMCE reads in another way

TinyMCE reads a numeric character reference with the expression `&#([a-z0-9]+);?`, in any case. It
takes the number at the start of these letters and digits. The HTML parser ends the reference
after the number. So TinyMCE reads `&#106q;` as `j`, and the HTML parser reads `jq;`. With no
number, as in `&#q;`, TinyMCE reads U+0000, and the HTML parser reads the text as written.

TinyMCE also reads a number that is no character in another way. The HTML parser reads U+FFFD for
0, for a surrogate and for a number above U+10FFFF. TinyMCE reads U+0000 for 0, and a lone
surrogate for a surrogate. From a number above U+10FFFF it makes two characters, and the author of
the reference chooses the first one. It reads `&#10659840;` as `j` and a lone surrogate.

So the scan admitted `<a href="&#106q;avascript:alert(1)">`, which holds no script URL for the HTML
parser. A save by an administrator in a text editor then stored `href="javascript:alert(1)"`.
Before D10, the URL filter of TinyMCE removed that value. That filter knows only script schemes.
So the gap was there before D10 for another scheme that the scan refuses: the editor stored
`&#109q;s-msdt:x` as `ms-msdt:x`. The scan also admitted
`title="&lt;&#10659840; onmouseover=alert(1)&gt;"`, and the editor stored a `title` with the
tag-open `<j`.

The check of D5 reads each attribute value of the source text. It now also refuses a start tag
with a value that holds such a reference. Either the letters and digits after `&#` are not only a
decimal number, or `x` and a hexadecimal number, or the number is no character. A reference such
as `&#106;`, or `&#106` before a space, still saves.

The rule reads only attribute values. TinyMCE reads a reference in the text of an element in the
same way, so `it&#8217s` loses its `s` there. TinyMCE writes each `<` of that text as a reference
again, so the text cannot become a tag. So the scan does not refuse such a text.

Three options lost. The `setup` can change `tinymce.html.Entities.decode`, so that TinyMCE reads a
reference as the HTML parser does. That change is in a function of the bundled library, and it
guards only an editor that loads the `setup`. The `setup` can also remove a URL value that TinyMCE
reads as a script URL, which is the narrow rule of D10. That rule, and an editor without
`allow_script_urls`, do not close the gap for another scheme or for a tag-open.

### D12: Refuse U+FEFF in an attribute value

TinyMCE puts U+FEFF in the content as a mark of its own, for example in the bookmark of the caret.
At a save in a text editor it removes each U+FEFF from the markup, also in an attribute value. So
the editor stores another value than the one that the scan read.

The scan admitted `<a href="java&#65279;script:alert(1)">`, and a save by an administrator stored
`href="javascript:alert(1)"`. Before D10, the URL filter of TinyMCE removed that value. The gap was
there before D10 for a value that is no script URL. The scan admitted
`title="&lt;&#65279;img src=x onerror=alert(1)&gt;"`, and the editor stored that value without the
U+FEFF. The scan refuses the stored value, because a script of a theme can show such a value as
markup. The editor also stored `ms-&#65279;msdt:x` as `ms-msdt:x`.

The scan now refuses an attribute value that holds U+FEFF, as a character or as a reference. It
reads the parsed value, so each form of the reference counts. The parse holds the first of two
attributes with one name, which is the one that the editor stores (D8).

The rule reads no text of an element. TinyMCE removes U+FEFF there too, and it writes each `<` of
that text as a reference. So `&lt;`, U+FEFF and `script&gt;` in a text stay text. The allowlist
refuses U+FEFF in a tag name or an attribute name.

Three options lost. The scan can read the value also without U+FEFF, and refuse only when that
text is refused. That rule admits a plain value with U+FEFF, and it needs a second parse. The scan
can refuse U+FEFF at each place, which also refuses a text with a byte order mark. The third
option is a record of the limit.

### D13: Refuse a named character reference that TinyMCE reads in another way

TinyMCE reads a named character reference with the expression `&([a-z0-9]+);`, in any case. When
its own lists do not hold the text, the browser reads it for TinyMCE as the text of an element.
The HTML parser reads a reference in an attribute value in another way than in such a text.

The HTML standard has 106 names that need no `;`, such as `lt`, `amp` and `not`. In the text of an
element, the HTML parser reads such a name also before a letter or a digit. In an attribute value,
it then keeps the text as written. So TinyMCE reads `&ltp;` in an attribute value as `<p;`, and
the HTML parser reads `&ltp;`.

So the scan admitted `title="&ltp; onmouseover=alert(1)&gt;"`, which holds no `<` for the HTML
parser. A save by an administrator in a text editor then stored that value with the tag-open
`<p`, which the scan refuses (D12). The editor also stored `href="http://a.test/&quott;"` with a
quote, which the scan refuses in a URL value. The gap was there before this change.

The check of D5 now also refuses a start tag with a value that holds `&`, such a name, more
letters or digits, and `;`. The standard has 40 references that start with such a name and are
longer, such as `&notin;` and `&ltimes;`. The HTML parser and TinyMCE read each of them in the
same way, so they still save. The code holds both lists of names, and an example checks each name
against the HTML parser.

The rule reads only attribute values, as D11. In the text of an element, TinyMCE reads such a
reference as the HTML parser does. A name with no `;` after its letters and digits also saves, as
in `&lt b` or `?a=1&copy=2`. The HTML parser reads `&lt` before a space as `<`, and TinyMCE keeps
the text. TinyMCE alone then stores `&amp;lt`, so the page shows `&lt` in the place of `<`. That
change makes no tag and no script, so the scan does not refuse such a value (D14).

Four options lost. The scan can ask the HTML parser for both reads of each reference. That rule
costs a parse, and the fallback parser of an old Loofah reads such a reference in the same way in
both places. The scan can refuse each text of the form `&name;` that is no reference of the
standard, which also refuses `&foo;`. The scan can refuse only the names `lt` and `LT`, and the
editor then still stores another value for each other name. The fourth option is a record of the
limit.

The rules of D11 to D13 close the differences that are known today. A search gave random
attribute values that the scan admits to the editor. The scan refused no value that the editor
then returned. The planned warning of D9 will also cover a difference that nobody found yet.

### D14: The text editors read a character reference as a browser reads it

D11 and D13 refuse the references that make a script URL or a tag. TinyMCE reads more references
in another way. It reads a name with no `;`, such as `&amp` before a space, as text, and the HTML
parser reads the character. So a save stored `title="Tom &amp Jerry"` as
`title="Tom &amp;amp Jerry"`, and the page then showed `&amp`. TinyMCE also reads `it&#8217s`
without the `s`. These changes make no script, but the editor stored another value than the one
that the page showed.

A scan rule for such a reference is the wrong remedy (the decision of the user). It refuses
harmless markup of a role that the scan does not trust. It also changes nothing for a trusted
role, whose content the editor still stored in another way.

So the parse function of the editor writes such a reference again before TinyMCE reads the markup
(`sameReferences` in the `setup`). An inert document reads each attribute value, and each text
between two tags, as a browser reads it. When TinyMCE reads another value, the function writes
the value again with references that both read in the same way, such as `&amp;` and `&lt;`. The
function changes no other markup. It keeps its change only when the parser of TinyMCE reads the
same tags and attribute names in the changed markup.

The editor thus reads `&#106q;avascript:` and `&ltp;` as a browser does, so it makes no script
URL and no tag from them. The rules of D11 and D13 stay. An editor of a page with its own `setup`
has no such parse function, and the scan guards the stored content for each editor.

Four limits stay. The paste plugin reads a paste with a parser of its own, so a paste keeps the
reading of TinyMCE. A browser writes each reference of a text that it copies with its `;`, so a
paste from a browser holds no such reference. TinyMCE reads no reference in the content of a
raw text element, which in the editor is also a `video`, `audio` or `object` element. The
function does not change that content. TinyMCE still removes each U+FEFF at a save (D12).

The fourth limit is the carriage return of a reference such as `&#13;`. TinyMCE writes it as a
character, and the document of the editor reads that character as a line feed. So a save stores a
line feed in an attribute value and in a `pre` element. The function does not count this
difference between the two readings, so it does not write such content again.

Two options lost. The `setup` can change `tinymce.html.Entities.decode` (D11). That function does
not know if its text is an attribute value or the text of an element. A browser reads a reference
in these two places in different ways. The second option is the scan rule above.
