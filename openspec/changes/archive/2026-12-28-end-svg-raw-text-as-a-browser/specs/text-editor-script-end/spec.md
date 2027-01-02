# Spec Delta

## ADDED Requirements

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
