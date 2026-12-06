# Design

## Context

See `proposal.md`, "Why". The paste plugin of TinyMCE 4.9.11 fires `PastePreProcess` with the pasted
markup as text. Its own filters and the `paste_preprocess` setting of a page listen to that event.
The plugin gives a drop of dragged markup to the same event, unless a page sets `paste_filter_drop`
to `false`. At `PastePostProcess`, the plugin puts the markup into the document of the editor. Then
`insertContent` parses it with the parser of the editor.

## Decisions

### D1: Filter at PastePreProcess, after the other filters

The setup adds the listener at `PreInit`, after the plugins add theirs. The filters of the paste
plugin and of the page thus run first. In a WebKit browser, the paste plugin removes `style`
attributes from tags, which can make an `on*` attribute from a name that spelled none. At
`PastePostProcess`, the markup is already in the document of the editor, where a handler can run.

### D2: Parse with a new schema and no validation

The filter parses the markup with a TinyMCE parser, a new schema from the settings of the editor, and
no validation. It removes nodes and attributes, and writes the rest back. The insert of the editor
validates the markup later, as before.

The schema of the editor is not used. The media plugin makes `video`, `audio`, `iframe` and `object`
raw text there, but a browser reads the content of `video`, `audio` and `object` as markup. A new
schema reads as raw text only the elements that a browser reads as raw text in HTML content, for
example `iframe` and `textarea`.

The schema of the editor ends the raw text of a `video`, `audio` or `object` element at the first
end tag of that element. That end tag can also be in an attribute value, or in the raw text of an
`iframe` or a `style` element. The editor reads the markup after that end tag as markup, which the
walk read as text. So the filter writes a paste with such an element again, and the serializer
escapes `<` in text and attribute values.

The serializer writes the text of a raw text element as it is. That text can hold such an end tag.
Inside an `svg` or a `math` element, a browser reads that text as markup, and the walk read it as
text. The editor validates nothing in the content of a `video`, `audio` or `object` element, so an
`on*` attribute or a script in that text stayed. So the filter removes each raw text element whose
text holds `<`.

### D3: What the filter removes

- Each attribute whose name starts with `on`, whatever the element.
- Each `script` element. A page can keep scripts, as `camaleon_editor` does.
- Each comment, CDATA section and processing instruction. The editor reads such a node to its end.
  A browser can end it at the first `>` (`<!--->`, `<![CDATA[ >`) and read markup after it. Pasted
  markup has no use for them.
- Each attribute whose name starts with `data-mce-`. The editor writes some of these attributes
  back under another name. For example, the serializer of the editor writes `data-mce-href` as
  `href`, with no check of the URL. The serializer writes some other `data-mce-` attributes as
  they are, for example one that the author wrote. A copy from the editor can thus hold such an
  attribute, and a paste loses it. The filter first reads the attributes of a media placeholder
  (D6) and the marker of a helper element (D7).
- Each `srcdoc` attribute. Its document has the origin of the page, and runs its scripts.
- Each URL attribute with a script URL: `src`, `href`, `data`, `background`, `formaction`,
  `poster`, `xlink:href` and `action`. A script URL starts with `javascript:`, `vbscript:` or
  `mhtml:`. The filter reads a URL as the parser of the editor does: without white space and control
  characters, and with its %-escapes decoded. The editor removes such a URL too, but not from the
  content of a `video`, `audio` or `object` element, and not from `action`.
- Each `to`, `from`, `by` and `values` attribute with a script URL. An SVG `set` or `animate`
  element puts its value into another attribute, such as `href`, and a browser follows that link.
- Each `href` and `xlink:href` attribute of an SVG `use` element with a `data:` URL. The same
  applies to each `to`, `from`, `by` and `values` attribute with such a URL. A `use` element copies
  the elements of its target into the page, with their `on*` attributes. The target can be in the
  document of a `data:` URL. Chrome 158 loads no such target. No other browser was tested, so the
  filter removes the URL.
- Each `base` element, and each `meta` element with an `http-equiv` attribute that holds `refresh`.
  The page that shows the content resolves its relative URLs, also the `src` of a script, against
  the `base` element. A refresh sends the visitor to another page. The editor removes both at the
  top level, but not in the content of a `video`, `audio` or `object` element. In such content, the
  filter keeps a `meta` element with no refresh. The paste plugin removes each `meta` element that
  is not in such content.

The parser of the filter keeps script URLs (`allow_script_urls`). Else it drops them, the filter
sees no change, and the paste stays as it was (D5).

### D4: Only a paste

The filter reads only pasted markup. Content that the author writes in the editor, the source view,
a dialog or `setContent` does not pass the filter. The editor keeps that content as before, for
example the `on*` attributes of the `i`, `div`, `p`, `li`, `a`, `ol`, `ul` and `span` elements.
The save scan decides about that content. A paste from the same editor is filtered too, because
any markup can say that it comes from the editor.

### D5: A paste with nothing to remove is not changed

The filter writes the markup again when it removes something or when the paste has a `video`,
`audio` or `object` element (D2). The second case applies only in an editor with the media plugin,
which makes these elements raw text. The filter also writes a paste that holds the text
`data-mce-bogus` again (D7). Other pastes go to the editor as before.

### D6: A media placeholder becomes its media element again

A drag from another text editor holds the DOM markup of that editor, not the output of its
serializer. In that markup, the media plugin shows a `video`, `audio`, `object`, `embed` or
`iframe` element as a placeholder. The placeholder is an `img` or a `span` element with a
`data-mce-object` attribute. It holds most attributes of the media element as `data-mce-p-`
attributes, and the content in `data-mce-html`. Without these attributes, a `video`, `audio`,
`object` or `embed` element is lost, and a blank image stays. A copy and paste holds the output
of the serializer, which has no placeholder.

So the filter makes the media element from its placeholder again, before the walk. It follows the
serializer of the media plugin, but it parses the content of `data-mce-html` as markup. The walk
then filters the element as any pasted media element (D3), and removes each `data-mce-` attribute
that is left. A placeholder that names another element, such as `script`, does not become that
element. The walk filters it as any pasted element.

### D7: A helper element is read as the editor reads it

The DOM markup of an editor also holds helper elements, which have a `data-mce-bogus` attribute
with a value. Examples are the marks of the "Show invisible characters" command and of the search,
and the resize handles. The parser of the editor removes such an element and keeps its content. It
removes the element with its content when the value is `all`, or when the content is raw text for
the editor. The parser of the filter does not validate, so it keeps the element, with one exception
(below). Without its `data-mce-bogus` attribute (D3), the element becomes content.

So the walk does to a helper element what the parser of the editor does. An unwrap of a raw text
element writes its text as markup, so the walk removes such an element with its content.

The exception is an element whose first attribute is `data-mce-bogus="all"`. The parser of the
filter can skip such an element with its content, and the walk then does not see that content. The
parser of the editor does not always skip the same element. After an element that has an attribute
and that its schema does not know, it can miss that first attribute on the next element. When it
misses the attribute and its schema does not know the next element either, it does not skip that
element. The editor then read the content that the filter skipped, with its `on*` attributes.

So the filter writes each paste that holds the text `data-mce-bogus` again. The markup that it
writes holds only what the walk saw.

## Risks / Trade-offs

- An author who cuts an element with an `on*` attribute and pastes it loses the attribute.
- A page that gives its own `setup` does not get the filter. No surveyed caller does.
- A URL that has a script scheme after its start, such as `/go?to=javascript:x`, is removed too.
  The parser of the editor does the same.
- The filter removes an attribute because of its `data:` URL only in the cases of D3. In another
  attribute, the document of such a URL has its own origin.
- A page that gives `paste_postprocess` makes the paste plugin read the filtered markup back from a
  `div` of the editor document. A browser before the 2025 change of the HTML serializer, such as
  Chrome 137, writes `<` in an attribute value as it is. A media end tag in such a value then ends
  the media element for the editor, and the markup after it is live. The filter does not guard
  against this (intended): no such listener exists by default, and a current browser escapes `<`.
- A paste keeps a `link`, a `plaintext` and a `style` element in the content of a `video`, `audio`
  or `object` element. The `style` element stays only when its text holds no `<` (D2). The editor
  removes these elements from a paste outside that content. A stylesheet of another host then
  applies to the whole page that shows the content. The filter does not remove them (intended):
  they run no script.
- After a paste of a media element next to other markup, the saved content can hold
  `data-mce-fragment="1"` on that element. TinyMCE adds this attribute after the filter, and it
  does so without the filter too. The design keeps this (intended): the attribute runs nothing.
