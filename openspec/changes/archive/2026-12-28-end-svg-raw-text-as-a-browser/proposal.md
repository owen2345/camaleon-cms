# A text editor ends an element with raw text of an svg element where a browser ends it

## Why

TinyMCE reads the content of some elements as text, up to the first end tag with the name of the element.
Examples are `title`, `style` and `textarea`. In an `svg` or `math` element, a browser reads the content
of such an element as markup. There, an end tag in a comment ends no element. So TinyMCE and a browser
ended such an element at different places:

- For `<svg><title>x<!y</title></svg>`, a browser reads `y</title` as a comment. The text editor of a
  trusted role stored a comment start with no end. A page then hid the content after it, and each later
  save added a paragraph with `-->`.
- The same applied to a comment with its end that holds the end tag, as in
  `<svg><style><!--</style>--></style></svg>`.

The `text-editor-script-end` spec has this rule for a `script` element only.

## What Changes

- In an `svg` or `math` element, each text editor ends an element with raw text where a browser ends it.
  This applies to each name that TinyMCE reads as raw text: `title`, `style`, `textarea`, `noscript`,
  `xmp`, `noembed`, `noframes`, `iframe`, `video`, `audio` and `object`.
- Outside an `svg` or `math` element, such an element keeps the rule of TinyMCE. So does an element of
  HTML in an element that holds HTML, such as `foreignObject`.
- The rule applies to each role, as the rule for a script does. The paste filter uses it too.
- A save keeps the text of a `noscript` element of `svg` or MathML as written. Before, TinyMCE wrote each
  character reference there as its character.
- For a role that is not trusted, an element that TinyMCE keeps as an element of HTML keeps the rule of
  TinyMCE and its `RegExp`. An example is a `video` element.
- `editor.schema.getSpecialElements()` now gives an object for each of these names, and no `RegExp`. A
  plugin can still set its own rule.

The change has these effects on content that a browser already reads in another way than TinyMCE:

- For a role that is not trusted, the text of such an element no longer leaves a part in the content,
  such as `-->`. An open comment in such an element hides the content after it on a page. The editor of
  that role now removes that content with the element.
- The paste dialog box lists an element with an `on*` attribute that a browser reads after a start tag
  such as `<svg><style>`. Before, that dialog box listed the `style` element as one item.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `text-editor-script-end`: four new requirements. One gives the end of an element with raw text in an
  `svg` or `math` element. One gives the end of an element that TinyMCE keeps for a role that is not
  trusted. One gives the rule for the text of a `noscript` element at a save. The last tells how a plugin
  sets its own rule for an element with raw text.

## Impact

- `app/assets/javascripts/camaleon_cms/admin/_data.js`.
- Specs: `spec/features/admin/text_editor_script_end_spec.rb`, and one example of
  `spec/features/admin/text_editor_paste_handlers_spec.rb`.
- The 2.9.5 upgrade guide, `docs/ai/ecosystem.md` and `CHANGELOG.md`.
