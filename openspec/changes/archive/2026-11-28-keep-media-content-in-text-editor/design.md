# Design

## Context

See `proposal.md`, "Why". The media plugin of TinyMCE 4.9.11 changes a media element in two
places:

- When the editor reads content, a parser filter replaces each media element with a placeholder.
  The placeholder is an `img` element, or a `span` element for a live `iframe` embed. The
  attributes of the media element go to `data-mce-p-*` attributes of the placeholder. Its content
  goes, escaped, to the `data-mce-html` attribute.
- When the editor gives content, a serializer filter writes the media element again from the
  placeholder.

The HTML filter runs in both places, on the content of the media element only.

## Decisions

### D1: Turn the filter off in the default settings

`cama_get_tinymce_settings` sets `media_filter_html: false` beside `convert_urls: false`. The
function merges the settings of a page over its defaults with `$.extend`, so a page that gives its
own value keeps it. A handler in `tinymce_global_settings["settings"]` can also change the default.
With the filter on, the filter writes a tag name in lower case, so an empty paragraph in the
content of a media element stays `<p></p>`.

### D2: The document of the editor runs no script of media content, with or without the filter

The placeholder holds the content of a media element only as the text of an attribute. The editor
thus puts no element of that content into its document. A live `iframe` embed gets a new `iframe`
element with only the `src`, `allowfullscreen`, `style`, `class`, `width`, `height` and
`frameborder` attributes, and no content. The filter changes neither of these. The spec checks that
no script and no `on*` attribute of the content runs in the document of the editor.

The plugin makes no placeholder for a media element inside an element with a
`data-ephox-embed-iri` attribute. The filter does not run on such an element either, so the
setting does not change it.

The Preview command of the editor writes the content into a frame with `sandbox="allow-scripts"`.
On Internet Explorer and the legacy Edge (`tinymce.Env.ie`), the frame has no sandbox.
Without the filter, the scripts and the `on*` attributes of media content run in that frame. With
the filter, the Preview ran none of them.

## Risks / Trade-offs

- An `on*` attribute of the media element itself was never filtered. The plugin keeps it as a
  `data-mce-p-*` attribute, and the editor does not run it.
- A resize of the placeholder and an OK in the media dialog write the content of the media element
  again, with or without the filter. For example, `<P></P>` becomes `<p></p>`, and an `img` of the
  content gets the new size.
- A TinyMCE upgrade needs the spec run again. A later media plugin can show the content in a
  different way.
