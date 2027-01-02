# A text editor ends a script element where a browser ends it

## Why

A browser does not always end a `script` element at the first `</script>`. After `<!--` and then
`<script` in the text of the element, the next `</script>` is a part of that text. A `-->` after that
`<!--` ends this rule. TinyMCE ends the element at the first `</script>`. So a text editor stored such a
script cut at that place, and the rest of its text as a paragraph. On the page, the cut script had no
end, and the content after it did not show.

`camaleon_editor` has a rule of its own for this. Only an editor of a page that loads that plugin gets
that rule.

## What Changes

- Each text editor with the `setup` of `cama_get_tinymce_settings` ends a `script` element where a
  browser ends it, for each role.
- A plugin can still give the editor its own object for the end of a script. That object takes the
  place of the object of Camaleon.
- In an `svg` or `math` element, the editor reads the text of a script as markup, as a browser does.
- An insert can end in a script with no end tag, or in an open comment or CDATA section of an `svg` or
  `math` element. An insert that ends in a script gets the ends that it lacks. It gets no form end tag
  that a browser ignores, and no end tag after that one. For a role that is not trusted, it gets none in
  text that TinyMCE reads as raw text.
- An insert of a trusted role can end in an open comment or CDATA section of an `svg` or `math` element,
  outside a script. It gets that end too. So does other content of that role. An open comment that
  holds the end tag of an element whose content TinyMCE reads as text, such as `style`, gets no end.
- In an `svg` or `math` element, content of a trusted role can end in a tag with no end, such as
  `<a b="`. That tag leaves the content, as a browser drops it.
- A browser reads each character after a `plaintext` start tag as text, and no tag ends that element.
  Each text editor stores that text in a `pre` element.

`camaleon_editor` does not change here. It can remove its own rule after a release of Camaleon has
this one.

## Capabilities

### New Capabilities

- `text-editor-script-end`: the place where a text editor ends a `script` element, and how a plugin
  changes that place.

### Modified Capabilities

None.

## Impact

- `app/assets/javascripts/camaleon_cms/admin/_data.js`.
- Specs: `spec/features/admin/text_editor_script_end_spec.rb`.
- The 2.9.5 upgrade guide and `docs/ai/ecosystem.md`.
- `CHANGELOG.md`, and one requirement of the `text-editor-trusted-markup` spec that named its exceptions
  with a wrong count.
