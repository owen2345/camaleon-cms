# Remove event handlers and scripts from pasted markup

## Why

The TinyMCE text editors of Camaleon give all attributes to the `i`, `div`, `p`, `li`, `a`, `ol`,
`ul` and `span` elements (`extended_valid_elements` in `cama_get_tinymce_settings`). A paste thus
keeps the `on*` attributes of these elements. A page can put any markup on the clipboard in its copy
handler, and a browser copies the `on*` attributes of a selection.

The document of the editor has the origin of the admin page. A pasted handler thus runs there with
the rights of the user, when the mouse moves over the pasted text. An admin save also stores the
handler, and the page shows it. The editor reads the content of a `video`, `audio` and `object`
element as text. It thus removes no script URL and no `srcdoc` attribute there.

The author did not write this markup and does not see it. The remedy rule of
`docs/security/permissions.md` keeps the content that an author writes. It does not apply to markup
from another page.

## What Changes

- At each paste, the text editors remove each `on*` attribute, each `script` element, and each
  comment, CDATA section and processing instruction from the pasted markup. They also remove each
  attribute whose name starts with `data-mce-`. They also remove each `srcdoc` attribute and each
  script URL, such as `javascript:`, from a URL attribute or from an attribute of an SVG animation.
- The filter reads the content of a `video`, `audio` and `object` element as markup, as a browser
  does.
- A paste also loses each raw text element, such as `style`, whose text holds `<`. A browser can
  read that text as markup.
- A paste also loses each `base` element, and each `meta` element with a refresh.
- A paste also loses each `data:` URL of an SVG `use` element and of an SVG animation. A `use`
  element copies the elements of its target into the page.
- A placeholder of the media plugin in the pasted markup becomes its media element again, and the
  filter then reads that element. A drag from another text editor holds such placeholders.
- A helper element of an editor in the pasted markup, which has a `data-mce-bogus` attribute, is
  removed as the editor removes it. A drag from another text editor can hold such elements.
- Content that the author writes in the editor, in the source view or in another way is not
  changed.
- A paste from the same editor also loses its `on*` attributes.
- A paste with nothing to remove is not changed, unless it has a `video`, `audio` or `object`
  element or the text `data-mce-bogus`.

## Capabilities

### New Capabilities

- `text-editor-paste-filter`: a text editor removes from pasted markup what could run a script.

## Impact

- `cama_get_tinymce_settings` in `app/assets/javascripts/camaleon_cms/admin/_data.js` holds the
  filter, in its `setup`. Each text editor that takes these settings gets it: the post content, the
  `editor` custom fields, and the surveyed editors of plugins and themes (`docs/ai/ecosystem.md`).
  A page that gives its own `setup` replaces the setup of Camaleon and does not get it.
- The save scan does not change.
- The spec is `spec/features/admin/text_editor_paste_handlers_spec.rb`.
- The 2.9.5 upgrade guide, `docs/ai/ecosystem.md` and `docs/security/permissions.md` describe the
  change.
