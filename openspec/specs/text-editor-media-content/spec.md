# text-editor-media-content Specification

## Purpose

The TinyMCE text editors of Camaleon do not filter the content of a media element.
Camaleon refuses unsafe content at the save and never changes it, so the editor must not change it
either. The document of the editor still runs no script of that content.

## Requirements

### Requirement: A text editor returns the content of a media element as written

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. With the `media_filter_html: false` default, the editor SHALL return
the content of a `video`, `audio`, `iframe` or `object` element as written. This includes scripts,
`on*` attributes and `style` values. This requirement does not apply after a resize or an edit in
the media dialog, or when an ancestor has a `data-ephox-embed-iri` attribute. The text after a
`plaintext` tag is an exception.

#### Scenario: A script and an on* attribute in a video element

- **WHEN** the content is a `video` element that holds a `source` element with an `onerror`
  attribute, a `script` element and a `span` element with `style="color:red"`
- **THEN** the editor returns that content of the `video` element as written

#### Scenario: The content of an audio, an iframe and an object element

- **WHEN** the content is an `audio`, an `iframe` or an `object` element with the same content
- **THEN** the editor returns that content as written

#### Scenario: A resize of a video element

- **WHEN** the author resizes a `video` element that holds `<P></P>`, or clicks OK in its media dialog
- **THEN** the editor returns `<p></p>` in the content of the `video` element

### Requirement: A page keeps its own media_filter_html value

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. A page that gives its own `media_filter_html` value SHALL keep it.

#### Scenario: A page turns the filter on

- **WHEN** a page gives `media_filter_html: true` to `cama_get_tinymce_settings`
- **THEN** the editor of that page removes the `script` tags and the `onerror` attribute

### Requirement: The document of a text editor runs no script of media content

This requirement applies to each TinyMCE text editor with the settings of
`cama_get_tinymce_settings`. The editor SHALL show a placeholder for a media element. It SHALL keep
the content of that element out of its document.
Thus no `script` element and no `on*` attribute of that content SHALL run in that document.
The media plugin shows no placeholder for a media element inside an element with a
`data-ephox-embed-iri` attribute. This requirement does not apply to such an element.

#### Scenario: A video and an iframe element with a script in the content

- **WHEN** the content is a `video` and an `iframe` element that each hold a `script` element and an
  `onerror` attribute
- **THEN** the document of the editor holds no element of that content, and no script of it runs

#### Scenario: The Preview of a video element with a script in the content

- **WHEN** the author opens the Preview of a `video` element that holds a `script` element
- **THEN** the script runs in the frame of the Preview, outside the document of the editor
