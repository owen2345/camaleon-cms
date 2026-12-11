# Confirm refused markup at a trusted save, and scan the content of a draft buffer

## Why

The save scan (`CamaleonCms::UnsafeMarkup`) refuses markup outside an allowlist for a role that it
does not trust. It does not read the values of a trusted role, such as an administrator.

TinyMCE 4.9.11 is the text editor of the admin panel. It writes the content again at each save, and
it reads some markup in another way than the scan does. PR #1386 closed each known case with one
more refusal rule. One case stays as a known limit: TinyMCE decodes a CSS hex escape in a `style`
value. A save by an administrator then stores `position: fixed`, which the scan refuses. Another
case that nobody found can exist.

So content that a contributor stored, and that the scan admitted, can change at a later save by an
administrator. The administrator does not see that change. A check of the values that the save
stores finds each such case, also a case that no refusal rule knows.

The work on this change found a gap of the draft save. The post editor stores a draft buffer, the
unsaved content of a post, while the author works. The draft save skips the validations of a post.
So it skips the two checks that refuse unsafe content. One is the markup scan. The other refuses a
shortcode from a role without the `content_shortcodes` permission.

A probe on 2026-12-11 confirmed the gap. An editor with neither `post_content_unfiltered_html` nor
`content_shortcodes` stored a `<script>` and a shortcode in a draft buffer. The preview of the post
then showed the script to an administrator.

## What Changes

The draft save (a security fix):

- The draft save runs the two content checks of the post save on the content of a draft buffer.
  A role without `post_content_unfiltered_html` is refused markup outside the allowlist. A role
  without `content_shortcodes` is refused a shortcode.
- A refused draft save stores nothing, and it answers with the message of the check.
- Camaleon does not rewrite a stored draft buffer. The `camaleon_cms:security:scan_content` task
  lists it.

The confirm step, a check and a confirm dialog box before a save:

- Before the browser sends a save, the admin panel sends each text editor value of the form to the
  save scan.
- A confirm dialog box opens when a value holds refused markup. It names the field, and each
  refused element, attribute and CSS property. It shows which of them are new in this save, and
  which are already stored.
- "Save anyway" sends the save. "Back to the editor" closes the confirm dialog box, and the form
  keeps each edit.
- The confirm dialog box stays open until the author chooses. Camaleon never sends the save alone.
- When the check answers with an error, or gives no answer in 30 seconds, the browser does not
  send the save. A warning dialog box says so, and the author can run the check again.
- The confirm dialog box opens only for a role that the scan trusts for the record. The server still
  refuses unsafe content of each other role, as before.
- The confirm step covers the post content and each custom field of the `editor` kind, for each
  record with such a field. Examples are a post, a category, a post tag, the site, a theme, a user,
  a post type, a nav menu item and a widget.
- The save actions do not change. The server never refuses and never changes a value of a trusted
  role.
- `UnsafeMarkup` gets a method that names each part of a value that it refuses. `unsafe_html?`
  keeps its contract.
- Each of the 12 admin locale files gets the texts of the two dialog boxes.

Non-goals:

- No confirm step for a save with JavaScript off, for a save from code, or for the draft autosave.
- No confirm step for the summary or for a custom field of another kind. TinyMCE does not write
  these values.
- No change of the preview of a draft buffer, and no filter when a page shows content.
- No change for the contact form plugin.

## Capabilities

### New Capabilities

- `refused-markup-confirmation`: the admin panel asks a trusted author to confirm a save with
  markup that the save scan refuses.

### Modified Capabilities

- `post-content-sanitization`: the markup gate also names each part of a value that it refuses.
  The draft save runs the content scan on the content of a draft buffer.
- `content-shortcode-gating`: the draft save runs the shortcode gate on the content of a draft
  buffer.

## Impact

- `app/controllers/camaleon_cms/admin/posts/drafts_controller.rb` and
  `app/models/camaleon_cms/post.rb`: the draft save runs the two content checks.
- `lib/camaleon_cms/unsafe_markup.rb`: a new public method, `refused_parts`.
- `app/models/camaleon_cms/custom_fields_relationship.rb`: the trust test of a custom field value
  becomes a class method.
- A new admin action and route for the check, and a helper that gives a form a signed reference
  of its record.
- `app/models/camaleon_cms/markup_check.rb`: a new class, which signs the reference and compares
  the values.
- `app/views/camaleon_cms/admin/posts/form.html.erb` and the partial of the `editor` field: data
  attributes on the text editor textareas.
- A new admin script, which the admin manifest loads.
- `config/locales/camaleon_cms/admin/*.yml`: new keys.
- `docs/security/permissions.md` and `docs/upgrading-to-2.9.5.md`.
- Plugins: a plugin form that shows the custom-fields partial gets the confirm step too.
  `cama_contact_form` calls `unsafe_html?`, which does not change.
