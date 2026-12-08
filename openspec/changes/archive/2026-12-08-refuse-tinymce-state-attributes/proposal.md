# Refuse TinyMCE state attributes at save

## Why

The save scan (`CamaleonCms::UnsafeMarkup`) admits each `data-*` attribute by the form of its name.
TinyMCE 4.9.11 keeps its own state in `data-mce-` attributes, and a save in a text editor writes
some of them back as markup:

- The media plugin makes an element from `data-mce-object`, which can name any element, `script`
  too. It gives the element each `data-mce-p-<name>` attribute as `<name>`, and the unescaped value
  of `data-mce-html` as its content. Camaleon sets `media_filter_html` to `false`, so nothing
  filters that content.
- The serializer writes `data-mce-href`, `data-mce-src` and `data-mce-style` as `href`, `src` and
  `style`.

So a role without the unfiltered-content permission could store such attributes. When an
administrator opened that content in a text editor and saved it, the editor stored a script, an
event handler or a `javascript:` link. The page then showed it.

## What Changes

- The scan refuses each attribute whose name starts with `data-mce-`, in any case. It still admits
  every other `data-*` and `aria-*` attribute by the form of its name.
- This applies to each caller of the scan: post content, the summary, custom field values and the
  markup of the contact form plugin. A role that the scan trusts is not scanned, as before.

## Capabilities

### Modified Capabilities

- `post-content-sanitization`: the post allowlist admits no `data-mce-` attribute.

## Impact

- `lib/camaleon_cms/unsafe_markup.rb`.
- Specs: `spec/requests/security/tinymce_internal_attributes_spec.rb` and
  `spec/lib/camaleon_cms/unsafe_markup_spec.rb`.
- The 2.9.5 upgrade guide and `docs/security/permissions.md` describe the change. The scan task
  `camaleon_cms:security:scan_content` lists stored values with such an attribute.
