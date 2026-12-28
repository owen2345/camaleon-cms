# text-editor-script-end Specification

## Purpose

The place where a TinyMCE text editor of Camaleon ends a `script` element. A save then stores the whole
script that a page runs, and no part of the script text becomes content. The spec also gives the element
that stores the text of a `plaintext` element, which no tag ends.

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
