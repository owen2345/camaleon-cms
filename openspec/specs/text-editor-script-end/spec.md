# text-editor-script-end Specification

## Purpose

The place where a TinyMCE text editor of Camaleon ends a `script` element. A save then stores the whole
script that a page runs, and no part of the script text becomes content. The spec also gives the element
that stores the text of a `plaintext` element, which no tag ends. It also gives the end of each other
element with raw text in an `svg` or `math` element.

## Requirements

### Requirement: A text editor ends a script element where a browser ends it

This requirement applies to each TinyMCE text editor with the `setup` of
`cama_get_tinymce_settings`, for each role. The editor SHALL end a `script` element where a browser
ends it. After `<!--` and then `<script` in the text of the element, the next `</script>` is a part of
that text. After a later `-->`, a `</script>` ends the element again. In an `svg` or `math` element, a
browser reads the text of a script as markup. There, an end tag in a comment or in a CDATA section ends
no element.

#### Scenario: A script that writes a second script from a comment

- **WHEN** the editor of an administrator gets
  `<script><!--<script></script><noscript><b></noscript>--></script>`
- **THEN** the editor returns that markup unchanged, also after a second save

#### Scenario: The same script for a role that is not trusted

- **WHEN** the editor of a role that is not trusted gets that script between two paragraphs
- **THEN** the editor returns the two paragraphs only

#### Scenario: A script with no comment

- **WHEN** the editor of an administrator gets `<script>a("<script>")</script><p>c</p>`
- **THEN** the script ends at the first `</script>`, and the paragraph stays content

#### Scenario: A CDATA section of a script in an svg element

- **WHEN** the editor of a role that is not trusted gets
  `<svg><script><![CDATA[a("<!--<script>")]]></script></svg><p>c</p>`
- **THEN** the editor removes the `svg` element with its script, and returns the paragraph

### Requirement: A text editor stores the text of a plaintext element in a pre element

This requirement applies to each TinyMCE text editor with the `setup` of
`cama_get_tinymce_settings`, for each role. A browser reads each character after a `plaintext` start
tag of HTML as text. The editor SHALL store that text in a `pre` element, with the attributes of that
tag, also for a paste. The rules of TinyMCE then apply to that `pre` element. A `plaintext` tag with no
text after it SHALL leave the content. A `plaintext` element of SVG or MathML SHALL stay.

#### Scenario: Markup after a plaintext start tag

- **WHEN** the editor of a role gets `<p>a</p><plaintext>y<b>z`
- **THEN** the editor returns the paragraph and `<pre>y&lt;b&gt;z</pre>`

#### Scenario: A plaintext element of an svg element

- **WHEN** the editor of an administrator gets `<svg><plaintext>y</plaintext></svg>`
- **THEN** the editor returns that `plaintext` element

#### Scenario: A place where TinyMCE permits no pre element

- **WHEN** the editor of a role that is not trusted gets `<table><plaintext>y<b>z`
- **THEN** the editor returns `y&lt;b&gt;z` in a `p` element, as it does for a `pre` element there

### Requirement: The rules for a script and a plaintext element have limits

The other requirements of this spec apply to markup within the limits of the editor, which keep it fast.
The 2.9.5 upgrade guide lists the limits. Some limits are for the open elements in or around an `svg` or
`math` element. Past such a limit, the editor SHALL end a script of that element as a script of HTML
ends. Past a limit for the markup before a `plaintext` start tag, the text after that tag SHALL stay
markup, as TinyMCE reads it.

#### Scenario: More than 512 open elements in an svg element

- **WHEN** the editor of a role that is not trusted gets `<svg>`, 513 `<g>` start tags and
  `<script><!-- </script> --><p>b</p></script>`
- **THEN** the editor ends the script at the first `</script>`, and returns `-->` and `b` in two paragraphs

#### Scenario: More than 100 formatting tags with no end tag before a plaintext start tag

- **WHEN** the editor of a role that is not trusted gets 101 `<b>` start tags and then `<plaintext>y<i>z`
- **THEN** the editor returns `y` and `z` as markup, with `z` in an `i` element

### Requirement: A plugin can set its own rule for the end of a script element

A plugin sets the rule in `editor.schema.getSpecialElements().script`, in a `PreInit` listener that it
adds after the `setup` function of `cama_get_tinymce_settings`. The rule is an object with a `lastIndex`
property and an `exec` method. `exec` returns `null`, or a result with the place of the end tag in
`index` and that tag in `[0]`. TinyMCE SHALL use the object of the plugin to read content. The paste
filter SHALL keep the rule of Camaleon.

#### Scenario: A plugin that sets an object in its PreInit listener

- **WHEN** a plugin adds a `PreInit` listener at the `AddEditor` event of TinyMCE
- **AND** that listener sets an object with an `exec` method
- **THEN** TinyMCE ends a script of the content where that object ends it
- **AND** the paste filter ends a script where Camaleon ends it

### Requirement: A text editor ends an element with raw text of an svg or math element where a browser ends it

This requirement applies to each TinyMCE text editor with the `setup` of `cama_get_tinymce_settings`, for
each role. TinyMCE reads the content of some elements as text, such as `title`, `style` and `textarea`.
In an `svg` or `math` element, a browser reads that content as markup. There, the editor SHALL end such
an element where a browser ends it. An end tag in a comment, in a CDATA section or in a value SHALL end
no element.

#### Scenario: A comment that holds the end tag of the element

- **WHEN** the editor of an administrator gets `<svg><title>x<!y</title></svg><p>c</p>`
- **THEN** the editor returns the `title` element with `y</title` as a comment, and then its end tag
- **AND** the paragraph stays after the `svg` element, also at a second save

#### Scenario: A start tag that ends the element

- **WHEN** the editor of an administrator gets `<svg><textarea><p>x</p></textarea></svg>`
- **THEN** the editor returns a `textarea` element with no content, and the paragraph after the `svg`
  element, as a page shows it

#### Scenario: An element of HTML with raw text

- **WHEN** the editor of an administrator gets `<svg><desc><textarea>x<!y</textarea></desc></svg>`
- **THEN** the editor returns `x<!y` as the text of the `textarea` element, as TinyMCE reads it

### Requirement: An element that TinyMCE keeps for a role that is not trusted ends at its first end tag

For a role that is not trusted, TinyMCE removes an `svg` or `math` element. It keeps some elements in it
whose content it reads as text, such as `video`, `audio`, `iframe` and `textarea`. They are then elements
of HTML. Such an element SHALL end at the first end tag with its name, as the next load ends it. A
`RegExp` that a plugin sets for such an element SHALL give that end, also in an `svg` or `math` element.

#### Scenario: A video element with a comment start

- **WHEN** the editor of a role that is not trusted gets `<svg><video><!--x</video></svg><p>c</p>`
- **THEN** the editor returns the `video` element with the text `<!--x`, and the paragraph after it
- **AND** a second save returns the same markup

### Requirement: A save keeps the text of a noscript element of an svg or math element as written

TinyMCE reads the content of a `noscript` element as text. At a save, it writes each character reference
in that text as its character. In an `svg` or `math` element, a browser reads markup in a `noscript`
element. There, each text editor SHALL store that text as the author wrote it.

#### Scenario: A character reference in a comment, in text and in an attribute value

- **WHEN** the editor of an administrator gets `<svg><noscript><!--&lt;b&gt;-->&lt;i&gt;</noscript></svg>`
- **OR** it gets `<svg><noscript><a title="&quot;&gt;&lt;b&gt;">t</a></noscript></svg>`
- **THEN** the editor returns the `svg` element as written, also at a second save
- **AND** a read with the `no_events` option returns it as written too

### Requirement: A plugin can set its own rule for the end of an element with raw text

A plugin sets the rule in `editor.schema.getSpecialElements()`, under the name of the element. An object
with an `exec` method SHALL take the place of the rule of Camaleon. A `RegExp` SHALL give the end of the
element outside an `svg` or `math` element. In such an element, the rule of Camaleon SHALL stay. The media
plugin of TinyMCE sets a `RegExp` for `iframe`, `video`, `audio` and `object`.

#### Scenario: The RegExp of the media plugin of TinyMCE

- **WHEN** the editor of an administrator gets `<svg><video>x<!y</video></svg><p>c</p>`
- **THEN** the editor ends the `video` element where a browser ends it
- **AND** a `video` element outside an `svg` element ends where the `RegExp` of that plugin ends it

#### Scenario: A plugin that sets an object

- **WHEN** a plugin sets an object with an `exec` method for `style` in a `PreInit` listener
- **THEN** TinyMCE ends each `style` element where that object ends it

### Requirement: The text editor of a trusted role reads an insert with the elements around the caret

This requirement applies to an insert, to a paste and to markup that a script sets at the selection. A
browser reads such markup with the rules of the element at the caret. For a caret in an element of `svg`
or MathML, the editor of a trusted role SHALL read it with those rules too. An end tag in that markup
SHALL end no element around the caret. An open comment, an open CDATA section and a tag with no end in
that markup SHALL leave no marker of TinyMCE in the content.

#### Scenario: A comment that holds the end tag of an element with raw text

- **WHEN** a script inserts `<style>x<!--y</style>z` at a caret in the `g` element of `<svg><g>ab</g></svg>`
- **THEN** the insert ends with no error
- **AND** the editor returns `<style>x<!--y</style>z--></style>` at the caret, in the `g` element

#### Scenario: A tag with no end, and an end tag of an element around the caret

- **WHEN** a script inserts `<a b="` at such a caret
- **OR** it inserts `</svg><style>x<!--y</style>z`
- **THEN** the editor returns no marker of TinyMCE
- **AND** the `svg` element still holds the `g` element with the text before and after the caret

#### Scenario: A caret in an element of HTML

- **WHEN** a script inserts `<style>x<!--y</style>z` at a caret in a `p` element
- **THEN** the editor returns the same markup as before this requirement
