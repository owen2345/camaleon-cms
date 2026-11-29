# Keep the content of a media element as the author wrote it

## Why

The TinyMCE text editors of Camaleon load the media plugin of TinyMCE 4.9. The plugin keeps the
content of a `video`, `audio`, `iframe` or `object` element as text. Its `media_filter_html`
setting is on by default. Each time that the editor gives its content, this filter writes that text
again:

- It removes each `script`, `noscript` and `svg` tag, but it keeps the text of a script as text.
- It removes each `on*` attribute, for example `onerror`.
- It writes each `style` attribute again, so `color:red` becomes `color: red;`.

The filter runs in the browser, before the save. A trusted author thus saves content that is not
what the author wrote, and gets no message. This is against the remedy rule of
`docs/security/permissions.md`: Camaleon refuses unsafe content at the save and never changes it.
The filter also gives no security. A request that does not come from the editor skips it, and the
save scan is the only control.

## What Changes

- The settings of `cama_get_tinymce_settings` set `media_filter_html: false`. The editor no longer
  filters the content of a media element.
- A page that gives its own `media_filter_html` value keeps that value.
- The filter also wrote a tag name in lower case, for example `<P></P>` as `<p></p>`. The editor
  now keeps the case of a tag name in the content of a media element. A resize or an edit in the
  media dialog still writes that content again.
- A theme or a plugin turns the filter on for the editors of Camaleon with a
  `tinymce_global_settings["settings"]` handler.

## Capabilities

### New Capabilities

- `text-editor-media-content`: a text editor does not filter the content of a media element, and
  runs no script of that content in its document.

### Modified Capabilities

- `text-editor-empty-paragraphs`: the filter no longer changes the content of a media element,
  also `<P></P>`. A new requirement says that, with the filter on, an empty paragraph there stays
  `<p></p>`.

## Impact

- `cama_get_tinymce_settings` in `app/assets/javascripts/camaleon_cms/admin/_data.js` holds the
  setting. It applies to each text editor that takes these settings.
- The save scan does not change. Media elements are not in the content allowlist, so a role without
  the `post_content_unfiltered_html` permission cannot save them, before and after the change.
- Without the filter, the Preview command of the editor runs the scripts of media content in its
  frame (`design.md` D2).
- The specs are `spec/features/admin/post_editor_media_content_spec.rb` and
  `spec/features/admin/post_editor_empty_paragraph_spec.rb`.
- The 2.9.5 upgrade guide describes the change, and how a page or a handler turns the filter on.
