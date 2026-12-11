# Permissions

Camaleon CMS defines role permissions in two families, both rendered in the User Roles form in the admin UI so site owners can toggle them per-role:

- **Manager permissions** — `CamaleonCms::UserRole::ROLES[:manager]`, stored in a role's `_manager_<site_id>` meta, and site-wide in scope. They become
  abilities through `Ability#define_manage_rules`, which grants `can :manage, <key>` for any key present and truthy in that meta. Checked as
  `can?(:manage, :key)`.
- **Post-type permissions** — `CamaleonCms::UserRole::ROLES[:post_type]`, stored in `_post_type_<site_id>`, and scoped to a list of post type IDs.
  Checked by passing a concrete post type, e.g. `can?(:post_content_unfiltered_html, post_type)`.

Users with the `admin` role satisfy every check through `can :manage, :all` in the Ability class, independently of role meta.

## The gating rule

Every permission on this page is an instance of one rule, and a new security-sensitive capability MUST follow it:

1. **Administrators can do anything.** The `admin` role satisfies every check through `can :manage, :all`, before any role meta is read.
2. **For every other role, an action that presents a security threat is allowed only through a dedicated permission that is off by default.** The permission is never seeded onto a non-admin role, so an existing install reads it as not-granted with no migration; and the check **fails closed** — with no `CurrentRequest` user or site (a background job, a rake task, the console), the caller is treated as untrusted.
3. **A gate is the last resort, not the first.** Where the threat is *content* and that content can be judged, the save-time scan judges it (see the remedy rule below) — a blanket refusal by file type, format or category is wrong there. A dedicated permission is the remedy only where no scan can reach a verdict at all. Uploaded JavaScript is the worked example: it has no safe subset and every dangerous capability is reachable through dynamic construction (`window['fet'+'ch']`, `[]['constructor']['constructor']`), so no static rule decides it and the check fails closed. Uploaded markup is the counter-example: it has a finite grammar, so the parse-based scan decides it and `.html` is deliberately *not* gated by type.

**A signed-in role is trusted for the actions that its permissions allow.** Camaleon guards the admin panel against a visitor, and against a value
that a link brings into a page. It does not guard an admin page against a value that a role stores through an action that the role is allowed to
do. Examples are a tag name or a slug of a Contributor, and a category name of an Editor. A folder name of a role with the `media` permission is
one more. Such a value gets no gate, and a page that shows it as markup is no vulnerability.

This trust ends at the gates of this page, which say what a role is not allowed to do. A role with no `post_content_unfiltered_html` permission
still cannot store script in the content of a post. A role with the `custom_fields` permission still needs `select_eval` for a field that runs
Ruby code.

**The `settings` and `custom_fields` permissions give a role the trust of an administrator.** A role with one of these two permissions changes the
configuration of the site, or the fields of each admin form. Examples of its values are the language codes of a site, the image options of a post
type and the name of a custom field. Grant these two permissions only to a user that you would make an administrator.

Where an existing permission's holders already possess the capability, extend that permission rather than adding one — a new permission would *revoke* the capability from installs that already granted the old one. `media_unfiltered_upload` covers script uploads for exactly this reason: a holder already skips the scan and could already store them.

The gate is an **authorization** decision, never a proxy for one. A filesystem path, an output filename, a client-supplied flag or a network location can each be walked through by the caller; [#1228](https://github.com/owen2345/camaleon-cms/pull/1228) replaced exactly such a path-based upload exemption with `media_unfiltered_upload` for that reason. Where content can be substituted after the check — a `before_upload` handler rewriting the scanned bytes — the substituted content is re-checked, not trusted because the handler ran. A check that fails *open* (allowing the action when it cannot evaluate the permission) is the bug this rule exists to prevent.

**Adding a new gated capability** — the four documented below are the templates:

1. Add the key to `UserRole::ROLES[:manager]` (site-wide) or `ROLES[:post_type]` (per post type) with `color: 'danger'` and an i18n label/description.
2. Gate the dangerous work behind a predicate that mirrors `Post#trusted_for_unfiltered_html?` or `CamaleonCms::UploaderContentSecurity#cama_trusted_for_unfiltered_upload?`: read `CurrentRequest.user` and `CurrentRequest.site`, return false if either is blank, otherwise ask `CamaleonCms::Ability`, and `rescue StandardError` to false. Check it *before* doing the work.
3. Seed no non-admin role with the key. For a **post-type** permission, also add `next if key == '<key>'` to the Editor post-type seeding in `site_default_settings.rb`, which otherwise grants every post-type key.
4. Ship a spec that reproduces the threat (per `AGENTS.md`) and covers the admin-allowed, non-admin-refused, granted-allowed and no-request-context-refused cases.

The convention is specified as `openspec/specs/security-capability-gating/spec.md`.

## The remedy rule: reject, don't transform

The gating rule says *who* may perform a dangerous action; this rule says what happens when an
untrusted user submits dangerous **content**: the save is **refused with an error naming the
problem** — the content is never sanitized, stripped, escaped-away, or otherwise rewritten
(maintainer decision, 2026-08-13). Four properties follow, and every content gate relies on them:

1. **Stored content always equals authored content.** What the gate admitted is byte-for-byte what
   the author wrote, so the frontend may render it verbatim (`raw post.the_content`, editor and
   field_attrs custom-field values). There is no render-time sanitization anywhere: a transform at
   render would silently mutate a trusted author's work and mask gate regressions.
2. **Refusal is loud.** A sanitizer that silently drops markup surprises the author later and
   invites probing until a payload slips through; a refusal names the field and the remedy (remove
   the markup, or hold the relevant permission).
3. **History is reported, not rewritten.** Content stored before a gate existed is left untouched;
   `rake camaleon_cms:security:scan_content` lists everything today's gates would refuse so an
   operator can clean it up deliberately, and `rake camaleon_cms:security:scan_uploads` does the
   same for files already under the media root.
4. **The save-time decision is the only lever.** Content that passes the gate is stored *and
   served* verbatim. No response header, CSP, `X-Content-Type-Options`, `Content-Disposition`,
   separate media origin or other serving-side control constrains what a stored file does in the
   browser — a trusted user was permitted to store it, so it behaves exactly as they intended.
   This bounds the rule from below as the no-transform clause bounds it from above. The test before
   proposing any control: *would it constrain a trusted user's content?* If yes, it is outside this
   model whatever its merit as general security hygiene.

The pieces that implement the rule:

- **`CamaleonCms::UnsafeMarkup`** (`lib/camaleon_cms/unsafe_markup.rb`) is the shared detector for
  authored markup: one parse, safe-list scrub compared against the parse's own reserialization
  (only genuine removals register), plus structural guards — markup the parser drops or leaves open,
  a translation marker inside a tag, and markup smuggled through an attribute value (a value that
  entity-decodes to a tag-open, which a client-side `data-html` sink would inject). It bounds value
  size (an over-size value is refused, and callers report it with a size-specific message). A value
  that the parser cannot read (more than 400 nested elements, or more than 400 attributes on one
  element) is refused too. The checks read the elements from one walk of the tree. Never search the
  parsed fragment with `css`: its cost grows with the square of the number of top-level nodes. The
  cama_contact_form plugin calls this detector for its authored markup, so a change here applies
  there too.
- **The detector names what it refuses.** `UnsafeMarkup.refused_parts` gives the list of the refused
  parts of a value, where a refused part is one part that the scan refuses. The list names each
  refused element, attribute and CSS property, and gives each other refused part by its kind, for
  example a comment. `unsafe_html?` is true exactly when that list is not empty, because the two
  methods read the value with one list of checks. `refused_parts` searches for the names only in a
  value that the scan refuses, so only such a value costs one more parse. The method refuses nothing
  and stores nothing, and only the confirm step of a trusted save calls it (below).
- **A mis-encoded value gets a verdict.** `UnsafeMarkup` gives a verdict for mis-encoded input, and
  it does not raise. It reads a valid String in another encoding, such as UTF-16, as UTF-8, because
  a database stores it as UTF-8 text. A save of such a String, or of one with invalid bytes, still
  raises an encoding error in the model code before each scan. This also holds for an
  administrator, and nothing is stored (intended).
- **Each translation is scanned.** `UnsafeMarkup` reads the stored text and each translation of it,
  because `String#translate` removes the first marker of the locale on each line. So a translation
  can join a `<` and the text after a marker into a tag.
- **A TinyMCE state attribute is refused.** `UnsafeMarkup` admits a `data-*` attribute by the form
  of its name, except a name that starts with `data-mce-`, in any case. A save in a text editor
  writes some of these attributes back as an element, an attribute or content (`data-mce-object`,
  `data-mce-p-*`, `data-mce-html`, `data-mce-href`, `data-mce-src`, `data-mce-style`). So a stored
  one could become a script at a later save by an administrator. A save in the editor removes only
  some of these names, so content that an author saves there can hold one too.
- **A `data-*` or `aria-*` name with a dot is refused.** `UnsafeMarkup` admits no dot in such a
  name. TinyMCE splits a name such as `data-a.data-mce-href` or `data-a.onclick` at the dot, and
  reads the part after it as an attribute of its own.
- **A value with no quotes that TinyMCE splits is refused.** TinyMCE ends an attribute value with
  no quotes at each white space character of JavaScript, such as a no-break space. It also reads a
  quote in such a value as the start of a quoted value. So it reads the rest as an attribute of
  its own. `UnsafeMarkup` reads the source text, and refuses a start tag with such a value.
- **A tag that TinyMCE reads in another way is refused.** TinyMCE can end a start tag at a `>`
  inside a value in quotes. It reads an end tag with attributes, and a DOCTYPE that is not in
  capitals, as text. Then it reads a part of the tag, or a tag inside of it, that the parse does
  not hold. `UnsafeMarkup` reads the end of each tag as TinyMCE does, and refuses such a tag.
- **A numeric character reference that TinyMCE reads in another way is refused.** TinyMCE reads
  all ASCII letters and digits after `&#` as one reference, and takes the number at their start.
  So it reads `&#106q;avascript:` as `javascript:`, and the HTML parser reads `jq;avascript:`.
  TinyMCE also makes other characters from a number that is no character, such as a number above
  U+10FFFF. `UnsafeMarkup` reads the source text, and refuses an attribute value with such a
  reference.
- **A named character reference that TinyMCE reads in another way is refused.** The HTML standard
  has names that need no `;`, such as `lt`. The HTML parser keeps `&ltp;` in an attribute value as
  written, and TinyMCE reads it as `<p;`. So TinyMCE stored `title="&ltp; onmouseover=x()&gt;"` as
  a value with a tag-open. `UnsafeMarkup` reads the source text, and refuses an attribute value
  with such a name before more letters or digits and `;`.
- **U+FEFF in an attribute value is refused.** TinyMCE removes each U+FEFF from the markup at a
  save in a text editor. So it stored `java&#65279;script:` as `javascript:`, and a value with
  U+FEFF after a `<` as a value with a tag-open. `UnsafeMarkup` refuses an attribute value that
  holds U+FEFF, as a character or as a reference.
- **A text editor keeps the first of two attributes with one name.** The HTML parser drops the
  second one, so `UnsafeMarkup` reads only the first one. TinyMCE stored the second `style`,
  `href` or `src`. A filter of `cama_get_tinymce_settings` removes each later attribute, so a
  save in a text editor stores the value that the scan read. A paste that the paste plugin reads
  as Word content can keep a later attribute (a known limit).
- **A text editor removes no URL value.** By default, TinyMCE removes a URL value that
  it reads as a script URL, before the first-attribute filter gets the attributes. A later `href`
  or `src` then took its place. So the `setup` of `cama_get_tinymce_settings` sets
  `allow_script_urls` to true. The first-attribute filter is thus the only guard against a later
  script URL in a text editor, which `UnsafeMarkup` does not read. An editor of a page with its
  own `setup` has no such filter, and keeps the URL filter of TinyMCE.
- **A text editor reads a character reference as a browser reads it.** TinyMCE reads a name with
  no `;`, and a number with letters after it, in another way than the HTML parser. The parse
  function of the text editors of Camaleon writes such a reference again before TinyMCE reads it.
  So a save there stores the value that `UnsafeMarkup` read. The carriage return of a reference
  such as `&#13;` is an exception: a save stores a line feed (a known limit). An editor of a page
  with its own `setup` reads as TinyMCE does, so the refusals of such references stay.
- **TinyMCE writes a style value again (a known limit).** `UnsafeMarkup` reads a `style` value as
  a CSS parser does. At a save in a text editor, TinyMCE splits the declarations and then decodes
  a CSS hex escape such as `\3b`. So a save by a trusted role there can store a declaration that
  the scan refuses, such as `position: fixed`. The save stores no script, and the design keeps
  this difference.
- **Scan the content the renderer will emit**, not the stored encoding.
  `CustomFieldsRelationship.gate_rejection_reason` decodes every member, at each depth, of a JSON
  value of each kind before scanning, because the JSON encoder hides `<` behind unicode escapes. It
  also scans each member of a key that occurs twice, which the parse drops. It parses each
  translation of the value, as the `field_attrs` template does. It scans a member that is an object
  or an array as the Ruby text that the `field_attrs` template and `the_json_field` show. It also
  scans the value as stored, which the `data` shortcode shows.
- **The gate and the audit share one dispatch.** The `scan_content` audit task calls the same
  class-level dispatch, so the two cannot drift.
- **Gates sit on models** (`Post#reject_untrusted_dangerous_content`,
  `CustomFieldsRelationship#reject_untrusted_dangerous_value`), so a controller that validates its
  record cannot skip them. The draft save stores a draft buffer, the unsaved content of a post,
  with no validation. So it calls `Post#content_check_messages`, which runs the markup scan and the
  shortcode gate, and it stores nothing when one of them refuses the content. The admin post save
  stores the post and its field values in one transaction. So a refused value stops the whole
  save, and nothing of the post is stored. Positions the platform
  escapes by default (plain `<%= %>` output of non-markup values) carry no gate — that is the
  platform's normal output encoding, not a remedy.
- **Every custom field kind is scanned.** A custom field value is not such a position. The `data` shortcode
  (`[data field='note']`) puts a stored value of any kind into the content. The theme shows that
  content with `raw`. So the save holds the value of every kind to the post-content allowlist. A URL
  kind also gets the URL rule. A value that parses as JSON is also scanned by its decoded members and
  keys, because `the_json_field` shows them for a field of any kind.
- **A URL value cannot end an attribute.** A `data` shortcode inside a tag, as in
  `<img src="[data field='photo']">`, puts the value into an attribute. So a URL kind also refuses a
  quote, an angle bracket, a backtick and whitespace before another character. A URL can encode
  each of them, such as `%27` for `'`. Without quotes, as in `<img src=https://cdn.test/[data field='photo']>`, a leading
  space ends the attribute too. Whitespace at the end passes, because no character of the value
  follows it.
- **A translated URL passes.** The translation markers of a translated value pass, because the
  shortcode shows one translation without them. The URL rules also read each translation, which can
  keep a marker or join `javascript:` across one.
- **A value of another kind inside a tag gets no attribute rule.** The role that places the
  shortcode chooses that position.
- **Trust and fail-closed follow the gating rule above**: admins always pass; non-admins pass
  through the dedicated permission (`post_content_unfiltered_html` for a post's content and its
  field values); no request context means the gate applies. A holder of `settings` or `custom_fields` also
  passes for the field values of each owner except a post, another site and its themes. These two permissions give
  the trust of an administrator. A holder of `theme_settings` passes for those of a theme of the
  current site, the values of the theme settings save. For a site or a theme of another site, only
  an admin passes. Trusted server-side pipelines
  opt out explicitly per record (`Post#unfiltered_content!`,
  `CustomFieldsRelationship#unfiltered_value!` — bang enablers with no writers, unreachable by
  mass assignment).
- **Uploads already follow the rule** (`svg-upload-sanitization`, `upload-content-security`: scan
  and refuse, with `media_unfiltered_upload` as the trusted skip).
- **Pasted markup is not authored.** A page can put any markup on the clipboard, and the author does
  not see all of it. So the text editors remove `on*` attributes, scripts, comments, CDATA sections,
  processing instructions, `srcdoc` attributes, script URLs and `data-mce-` attributes from a paste.
  They also remove `base` elements, `meta` elements with a refresh, and each raw text element, such
  as `style`, whose text holds `<`. An SVG `use` element and an SVG animation lose a `data:` URL
  (`text-editor-paste-filter`). Content that the author writes is not changed.
- **The post editor's metas and options** are refused the same way, though they are configuration
  rather than content (`post-editor-write-integrity`). The check sits in `PostsController`, which the
  drafts save shares, not on the model. The offered lists come from the theme and the
  `post_get_list_templates`/`post_get_list_layouts` hooks, and the engine writes the reserved keys
  itself. A non-admin's `meta[template]`, `meta[layout]`, `options[default_template]` and
  `options[default_layout]` must be blank or one the editor offers. The keys the engine maintains
  (`_`-prefixed metas, `visits`, `comments_count`, `status_default`, `draft_status`) are refused from
  any request, administrators included. A meta or option key must be an ASCII word (letters, digits,
  `_`, `-`, `.`): the store resolves a key under the database's collation, and MySQL's defaults fold
  accents and compatibility variants that no request-side folding reproduces, so any other key is
  refused rather than folded (ASCII keys are still matched case-insensitively). A `meta`, `options` or
  `field_options` param that is not a set of fields (an array of pairs) is refused up front, and
  `set_metas`/`set_options` themselves refuse such a container (`Metas::InvalidContainer`, turned into
  a flash by `AdminController`), so the category, tag, site and theme saves answer the same way. The
  post's `summary` meta is content: it is held to the same scan as `content` for a user without
  `post_content_unfiltered_html`. A submitted `post[status]` must be exactly one the editor offers
  (`published`, `pending`, `draft`); a blank one on update leaves the current status alone. Every
  refusal names the field and stores nothing; the check runs before the `create_post`/`update_post`
  hooks, and a refused update re-renders the form on the request's own authorization. The non-admin's
  post type `default_template`/`default_layout` (which a post falls back to, reaching the same render
  sink) is held to the same offered list, computed for the record under creation on create. An
  offered entry's value is derived as the editor's select derives it (a `[text, value, {attrs}]` entry
  offers `value`). Separately, the publish rule — a would-be `published` becomes `pending` for a user
  who cannot publish — runs on create, update and restore alike, so a non-publisher cannot reach
  `published` by omitting the status or through restore; `restore` acts only on a trashed post and
  returns it to a status a post may be restored to (`published`, `pending`, `draft`, or the
  `draft_child` buffer), `published` only for a holder of the publish permission. A stored value
  from before these rules is never rewritten; `camaleon_cms:security:scan_content` lists it.

### The confirm step of a trusted save

The save scan refuses nothing from a trusted role: an administrator, or a role with the permission
that stops the scan for a record. So a text editor value of such a role can hold markup that the
scan refuses from other roles, for example an `iframe` element. The author can add it, a paste can
add it, and TinyMCE can write stored content again in another form.

A refused part is one part of a value that the save scan refuses. Before the browser sends a form
with a text editor, the admin panel asks the server for the refused parts of each text editor
value. This is the confirm step. It covers the content of a post, and each custom field of the
`editor` kind on each admin form that shows the custom-fields partial. It does not cover a value
that no text editor writes, such as the summary of a post.

- **When the confirm dialog box opens.** It opens when a value of the form holds a refused part,
  also a part that the stored value already holds. It lists the parts of each value in two groups:
  new in this save, and already stored. "Save anyway" sends the form as it is. "Back to the editor"
  sends nothing, and the form keeps each edit.
- **When the warning dialog box opens.** It opens when the check gives no result: an answer with an
  error, an answer that is no JSON, or no answer in 30 seconds. The browser then sends no save. The
  warning dialog box offers "Try again" and "Back to the editor".
- **The server never refuses and never changes the value.** The remedy rule holds: the check only
  names the parts. `CamaleonCms::MarkupCheck` compares the values, and the admin action
  `markup_check` answers. The action stores nothing.
- **Who gets the check.** A form carries a signed reference of its record only for a role that the
  save scan trusts for that record (`CustomFieldsRelationship.author_trusted_for_values_of?`). The
  form of another role sends no check, and the save scan refuses its unsafe content. The
  `markup_check` action gives names only for a reference of the current user and the current site.

The confirm step has these limits (intended):

- The confirm step runs in the browser. With JavaScript off, or when the script does not load, a
  trusted save gets no check. The server does not stop such a save, because a trusted role may
  store each value.
- A script that sends a form with `form.submit()` fires no submit event, so that save gets no
  check. A submit that a script sends with the trigger of jQuery gets the check.
- The draft autosave of the post editor opens no dialog box. The confirm dialog box opens when the
  author saves the post.
- While the check cannot run, the form stores nothing. The draft autosave still keeps the content
  of a post.
- A change of `secret_key_base` makes the reference of an open form invalid. The check then fails
  until the author loads the form again.
- The check reads the values that the browser sends. When a hook changes a value after that, the
  check does not read the changed value.
- Each save of a value with refused markup opens the confirm dialog box, for example each save of a
  post with an embedded video.
- No native speaker checked the 11 translations of the texts.

The rule is codified as a requirement in `openspec/specs/security-capability-gating/spec.md`.

## The admin role

Because administrators can do anything (rule 1 above), the `admin` role is the most powerful grant on a
site. Three properties of it matter to operators:

- **Only an admin may grant or remove it.** Holding the `users` manager permission (`can?(:manage, :users)`)
  lets a role create and edit user accounts and assign roles, but it is **not** a path to superadmin.
  Assigning a user the `admin` role — the role `User#admin?` tests, which maps to `can :manage, :all` — or
  changing the role of a user who is *already* an admin, is permitted only when the acting user is
  themselves an admin. This is enforced server-side in `CamaleonCms::UserDecorator#role_grantor?` and
  applied by `Admin::UsersController#user_params` (the user form also hides the `admin` option, and
  disables the role selector, for anyone who cannot grant it). A non-admin user manager can still assign
  every non-admin role. Pinned by `openspec/specs/admin-role-grant-authorization/spec.md`.
- **Only an admin may edit an admin's account.** The role restriction alone would not close the escalation:
  a `:manage, :users` holder who could reset an admin's password would simply sign in as that admin, and
  one who could repoint the admin's email would hijack a password-reset link. Changing an existing admin's
  password or recovery identifiers (email/username) therefore also requires being an admin. This is
  enforced server-side in `CamaleonCms::UserDecorator#may_edit_credentials?`, applied by
  `Admin::UsersController#user_params` and `#updated_ajax` (the user form likewise disables those inputs
  and hides the change-password action for anyone who cannot use them). A non-admin user manager keeps full
  control of every non-admin account, and of their own — only other admins are off-limits.
- **It is global, not per-site.** `User#admin?` is `role == 'admin'` with no site scope, so a user with the
  `admin` role administers **every** site in the installation — most visibly when `users_share_sites` is
  enabled and all users are shared across sites. Treat granting `admin` as granting site-wide superadmin
  across the whole install, not just the current site. Per-site administration would require a
  per-`(user, site)` role model and is not currently supported.

Editing another user's account at all requires `:manage, :users`; the admin-only rules above are
exceptions layered on top of that base boundary. The boundary holds at every write path, not only the
user form: `Admin::MediaController#crop` gates its `saved_avatar` avatar write on `:manage, :users` for
any non-self target — a caller may set **their own** avatar with only `:manage, :media`, but not
another user's — so the media library cannot be used to edit another user's profile without the
user-management permission. As on the profile endpoint, the decision is read from the request
parameter before the target is resolved, so it discloses nothing about which users exist.

## Manager permissions

- `custom_fields` — Controls who can read, create, update, delete and reorder Custom Field Groups and Custom Fields. This is a manager-level permission
  and should be granted only to trusted users. The admin controller checks the permission when a role reads or writes a field group. So only
  permitted roles can read or persist custom field definitions that may contain advanced behavior.
- `contact_form_unfiltered_html` — Permits storing raw HTML anywhere in the bundled contact-form plugin. Without it, a save carrying such content is
  refused rather than rewritten. See [Security: Unfiltered HTML](#security-unfiltered-html) below.
- `media_unfiltered_upload` — Permits uploading files without the malicious-content scan. Without it, every upload is scanned whatever its source, and
  a file carrying scripts, event handlers, blocked elements or blocked URI schemes is refused rather than cleaned up. See
  [Security: Unfiltered HTML](#security-unfiltered-html) below.

Where enforcement happens
- Controller enforcement: `CamaleonCms::Admin::Settings::CustomFieldsController` uses CanCan (`authorize! :manage, :custom_fields`) to require the
  `custom_fields` manager permission for each action except `list`. Users without the permission cannot read, save or reorder Custom Field
  Groups or fields. The `list` action gives the fields of a post, or of a new post of a post type. It checks the right of the user on
  that post or post type.
- Render-time behavior: certain field types (notably the `select_eval` field) evaluate stored data when rendering. The project maintains render-time
  behavior for backward compatibility, but write-time restrictions are the primary control: only users with the `custom_fields` permission can create
  or modify fields that might include executable commands. If you need a more restrictive runtime policy, consider auditing/clearing any stored
  `select_eval` commands in the database.

### Security: select_eval Custom Field Type

The `select_eval` custom field type is **restricted due to security concerns** as it can execute arbitrary Ruby code. Starting from version 2.9.2, explicit permission is required to create or modify `select_eval` fields.

**For Administrators:**
- Users with the 'admin' role automatically have full access to all custom field types including `select_eval`
  - This access is granted through `can :manage, :all` in the Ability class, not through role meta
  - Note: The Admin role's "Select Eval" checkbox in the UI will remain unchecked (this is expected behavior)
- Client users are restricted by default

**For Custom Roles:**

To grant `select_eval` permission to a non-admin role:

```ruby
# Via Rails console or application code
role = site.user_roles.find_by(slug: 'editor')
current_meta = role.get_meta("_manager_#{site.id}", {})
role.set_meta("_manager_#{site.id}", current_meta.merge(select_eval: 1))
```

**Via Admin UI:**
1. Navigate to Settings → User Roles
2. Edit the desired role
3. Check the "Select Eval" permission under Manager Permissions
4. Save the role

**Security Implications:**

⚠️ **WARNING**: The `select_eval` field type can execute arbitrary Ruby code. Only grant this permission to **fully trusted users** who understand the security implications.

Example of dangerous usage:
```ruby
# A malicious select_eval command could do:
`rm -rf /` # System command execution
User.destroy_all # Database destruction
ENV['SECRET_KEY_BASE'] # Access to sensitive data
```

**Best Practices:**
- Only grant `select_eval` permission to site administrators or developers
- Regularly audit users with this permission
- Consider removing `select_eval` fields from production sites if not actively needed
- Use alternative field types (select, radio, checkbox) when possible

**For Existing Installations:**

If upgrading from a version prior to 2.9.2, you can use this rake task to ensure admin roles have the `select_eval` permission:

```bash
# Run from your application root
bundle exec rake camaleon_cms:backfill_select_eval_permission
# This task does NOT grant new permissions to admins (they already have all permissions by design via `can :manage, :all`).
# It only corrects the display of the select_eval checkbox for admin roles in the UI, so it appears enabled as expected.
```

This task is idempotent and safe to run multiple times.

**Note:** Custom roles (e.g., 'editor', 'contributor') will need manual permission grants via Rails console or the Admin UI if they require `select_eval` access.

**Background Jobs & Console Usage:**

When creating `select_eval` fields from background jobs or Rails console, you must set the user context:

```ruby
# In a background job or console
user = User.find_by(username: 'admin')
site = Site.first

CurrentRequest.user = user
CurrentRequest.site = site

# Now you can create select_eval fields
group.add_field({ name: 'My Field', slug: 'my_field' }, 
                { field_key: 'select_eval', command: 'my_command' })

# Clean up
CurrentRequest.reset
```

Backfilling existing roles
- If you are upgrading an existing installation to `2.9.2`, see the [migration guide](../upgrading-to-2.9.2.md) for the one-off backfill task and rollout steps.

Security notes
- The `custom_fields` manager permission can allow storing code-like commands (e.g., `select_eval`) 
- Treat `custom_fields` as a high-privilege permission — grant it only to trusted administrators. If you inherit a
  database with pre-existing `select_eval` fields, audit their contents before granting the permission widely

## Security: Unfiltered HTML

Camaleon restricts the HTML a role may store, and three permissions lift that restriction. **They are different permissions with similar names**, they
do not all live in the same family, and holding one does not grant the others. All three are introduced in 2.9.3.

All three work the same way: without the permission, an untrusted author's save or upload is **refused** outright, and nothing is ever
rewritten — the remedy rule above. (Post content was sanitized rather than refused before
[#1263](https://github.com/owen2345/camaleon-cms/pull/1263).)

| | `post_content_unfiltered_html` | `contact_form_unfiltered_html` | `media_unfiltered_upload` |
|---|---|---|---|
| Family | post-type (`ROLES[:post_type]`) | manager (`ROLES[:manager]`) | manager (`ROLES[:manager]`) |
| Role meta | `_post_type_<site_id>` | `_manager_<site_id>` | `_manager_<site_id>` |
| Scope | per post type | all contact forms on the site | all uploads on the site |
| Checked as | `can?(:post_content_unfiltered_html, post_type)` | `can?(:manage, :contact_form_unfiltered_html)` | `can?(:manage, :media_unfiltered_upload)` |
| Without it | the save is refused; nothing is stored | the save is refused; nothing is stored | the upload is refused; nothing is stored |
| Covers | `Post#content` | every contact-form value that reaches the page | every upload, whatever its source |
| Introduced in | [#1206](https://github.com/owen2345/camaleon-cms/pull/1206) | [#1215](https://github.com/owen2345/camaleon-cms/pull/1215) | [#1228](https://github.com/owen2345/camaleon-cms/pull/1228) |

⚠️ **WARNING**: all three permissions let a role publish markup that is later served without escaping — including `<script>`. Because the admin panel
and the media library are served from the same origin as the public site, script stored by a holder of any of them executes with the session of any
administrator who views the affected page or opens the affected file. Grant them only to users you would be willing to make administrators.

### `post_content_unfiltered_html` — raw HTML in post content

Without this permission, a `Post#content` save carrying disallowed markup — `<script>`, `<iframe>`, event-handler attributes such as
`onerror`/`onload`, `javascript:` URLs — is refused with an error naming the remedy (`Post#reject_untrusted_dangerous_content`, judged by
`CamaleonCms::UnsafeMarkup` against the post's allowed tags and attributes); ordinary formatting passes. With it, content is stored exactly as
submitted. `Post#unfiltered_content!` opts a trusted server-side pipeline out per record.

The permission is granted per post type, so a role may hold it for one post type and not another.

**Defaults:** the `admin` role satisfies the check through `can :manage, :all`. The default `editor` role is explicitly excluded from it during role
seeding — `site_default_settings.rb` skips this key when granting every other post-type permission — so upgrading does not widen anyone's trust.

### `contact_form_unfiltered_html` — raw HTML in contact forms

The bundled contact-form plugin renders every value a form holds **verbatim** — no escaping, no sanitization. What makes that safe is this permission:
without it, a save carrying content that could escape the position it renders in is refused outright, so what is stored always equals what the author
wrote. With it, an author may put markup, event handlers or script anywhere in a form and have visitors receive it exactly as written.

The gate covers every authored value that reaches the page:

| value | refused without the permission when it contains |
|---|---|
| `previous_html`, `after_html` (the markup wrapping a form) | markup rule |
| the mail `subject` and `subject_answer` | markup rule |
| the mail `body` and `body_answer` | markup rule |
| the submit button label | markup rule |
| any response message (`mail_sent_ok`, `invalid_required`, …) | markup rule |
| a field's `template` | markup rule |
| a field's `description` | markup rule |
| a field's `label`, or an option label | markup rule, **or** a `"` |
| a field's `field_class` | a `"` |
| a field's `default_value` | `</textarea` on a paragraph/textarea field; a `"` on any other |
| a field's `field_attributes` | an invalid or event-handler attribute name, `style`, a script URL, or a `"` in a value |
| `recaptcha_site_key` | a `"` |

The **markup rule** refuses a value when a sanitizer would change it, when it leaves a tag open, or when a tag it writes does not survive the parse. The
last two matter because the first is blind to anything the parser discards before the sanitizer runs: `<div class="a" onmouseover="alert(1)" x="` is
dropped at EOF by both sides and compares equal, while a browser — which is not at EOF — finishes the attribute at the next quote in the document; and
`<td onmouseover="alert(1)">x</td>` parses to bare text on its own, then becomes a live cell as soon as anything opens table context around it.

The mail values are included because the mailer renders the subject and the body with `raw`. A response message is included because it is rendered with
`raw` into the public page when a visitor's submission succeeds or fails.

`label` and an option label carry the quote rule because the renderer itself puts both into a double-quoted attribute. `description` does not, because it
can only ever be element content — see the placeholder rule below.

**Four things the permission does not lift:**

- **Structural values.** `cid`, `field_type`, `maxlength`, `required`, a choice field's option list and the JSON shape of `field_attributes` are generated
  by the form editor, not typed, and are held to an allowlist for *everyone*, administrators included. A field typed `text" onfocus="x` is a corrupt
  record, not a capability, and each of the others is a permanent 500 on every public page carrying the form.

- **Where a template may put a placeholder.** A `template` that places `[ci]`, `[label ci]` or `[descr ci]` **inside a tag** is refused for everyone. That
  is what makes the table above true: without it the template decides the HTML context of a value written somewhere else, possibly by someone else. A
  template of `<div class='[descr ci]'>` put a description inside a single-quoted attribute, where an apostrophe escaped and no rule was looking for one;
  `<div title="[ci]">` put a whole `<textarea>` element inside an attribute, where neither the quote rule nor the RCDATA rule described the position. A
  trusted author who wants markup in an attribute writes it literally rather than through a placeholder.

- **A visitor's own submission.** It is refused, never escaped, and refused whole — if any field carries a payload, none of the submission is echoed
  back into the form. No permission changes this; the path is reachable without credentials. A visitor is held to a *narrower* rule than an author,
  because their content reaches two sinks rather than one: the redisplayed form (a double-quoted attribute, or `<textarea>` content) and the notification
  e-mail, which splices every submitted value into the author's body and renders the result with `raw`. For the e-mail the test is script elements, event
  handlers and script URLs — deliberately not a sanitizer, which would refuse ordinary prose: being told "your message contains characters that are not
  allowed" for writing `Fish & Chips <today>` is both wrong and infuriating.
- **Existing content.** Nothing is re-checked retroactively. See *Auditing* below.

The grant is deliberately scoped to contact forms rather than to raw HTML in general. A future feature needing its own escape hatch will introduce its
own permission, so enabling this one never silently authorizes a surface you did not intend.

**Defaults:** administrators hold it, and always did. `Ability#initialize` answers `can :manage, :all` for any user whose role is `admin` and returns
before `_manager_` meta is read at all, so the grant does not depend on that meta being present. Seeding writes the key alongside every other manager key,
but seeding runs once, when the site is created — so on a site created before this release the key is simply absent from the stored meta, and the role
editor used to render an absent key as an unchecked box. It now derives the checkboxes of any role slugged `admin` from the role rather than from the meta,
which is both what `can :manage, :all` actually does and what keeps the display correct for keys added later. **No backfill task is needed**, and none
should be written: that meta is never read for an administrator.

Those checkboxes are also **locked**, and `Admin::UserRolesController` declines to write the metas for such a role — the view and the controller test the
same predicate, `UserRole#permissions_editable?`. Locking only the view would have been worse than leaving it alone: a disabled checkbox is not submitted,
so the next save would have cleared whatever the role had stored. Withholding a permission from a role whose users are administrators is not possible
anyway, so offering the toggle would only invite an edit that silently does nothing.

The default `editor` and `contributor` roles never receive manager meta at all, and `client` receives an empty set, so no non-admin role holds it after an
upgrade.

### `media_unfiltered_upload` — unscanned file uploads

Uploads are served from the site's own origin, and there is no server-enforced extension allowlist: `settings[:formats]` defaults to `'*'` and arrives
as `params[:formats]`, so the client picks its own restriction. What stands between an authenticated uploader and an active file in the site origin is
the content scan, and this permission is what decides whether it runs.

Without the permission every upload is scanned, whatever its source — a browser file, a `data:` payload, a remote download, a private-media file, or a
file already published under `public/`. Nothing is stripped or rewritten; the upload simply fails with `Potentially malicious content found!`.

**The ruleset is chosen by how the stored file will be rendered**, which the output filename's extension determines, because that is the extension the
web server will serve the bytes under. There are three:

- **Markup** (`svg svgz svg.gz html htm xhtml xht shtml xml xsl xslt`) is parsed — as XML, or as HTML for the formats that are not well-formed XML —
  and refused if it carries any attribute whose name begins with `on` (matched case-insensitively, by *shape*, so no list of handler names is involved),
  any of the banned elements (`script`, `foreignObject`, `handler`, `iframe`, `object`, `embed`, `form`, `meta`, `base`, `style`, `link`, `applet`,
  `frameset`, `frame`, `template`, `portal`, `marquee`, `math`), or a dangerous URI scheme. A byte-level pass over the same bytes backs the parse up:
  it strips the NUL/C0 padding and matches the element and handler patterns, so a document that declares a bogus encoding (a `utf-16` `<meta charset>` a
  browser resolves to UTF-8) cannot hide a handler from a parser that re-decoded the bytes differently than the browser will. Every member of a
  compressed upload is decompressed first, under a size ceiling, since compressed bytes are opaque to every rule and a compliant decoder concatenates
  all members.

  A file in an XML format with a fatal XML error is refused, because a browser does not show the document that a parser repairs.

  An HTML file is parsed two times: with an HTML 4 parser, and with an HTML5 parser, which builds the tree of a browser. The rules apply to both
  trees. A file that gives the HTML5 parser no tree is refused, for example a file with more than 400 nested elements. A file with a `select`
  element is refused, because Chrome 158 keeps most elements there and the HTML5 parser drops them. With Nokogiri before 1.17, a file with a
  `noscript` element is refused, because that parser cannot read its content as text.

  An `xml-stylesheet` processing instruction is refused, as the `link` and `style` elements are. A file that declares the XSLT namespace is refused
  too: a stylesheet is a program, and the scan cannot judge the page that it gives.

  A file in an XML format can declare an entity in its DTD. The scan reads such a file as a browser reads it, with each entity reference replaced by
  the value of the entity. It refuses a file that declares an entity of another resource, and a file whose entities expand past the limit of the
  parser. An attribute default that the DTD declares follows the rules for an attribute.
- **Executable script** (`js mjs cjs wasm swf`) is refused outright rather than scanned. No scan can reach a verdict on JavaScript — see rule 3 of
  the gating rule above — so the check fails closed, and this permission is what lifts it. Its holders skip scanning entirely and could already store
  these files, which is why the capability lives here rather than in a second permission.
- **Everything else** is scanned by the pattern ruleset: `<script>`, event-handler attributes, blocked elements, and dangerous URI schemes —
  `javascript:`, `vbscript:`, or a non-raster `data:` URI such as `data:text/html` or `data:image/svg+xml` (an embedded raster image like
  `data:image/png;base64,…` is allowed, since a browser renders it as an inert bitmap). Its element and handler lists are enumerations and therefore
  incomplete, which is why nothing a browser parses as markup is left to it.

Before the match of a URI scheme, each ruleset decodes the character references of the content. These include the named references that complete a
scheme, such as `&colon;` in `javascript&colon;alert(1)`. A file in an XML format can declare an entity that holds the other
part of the scheme. The scan refuses a file that declares an entity when it uses such a name and does not declare it.

With the permission, none of that runs.

Uploading the same bytes as `x.svg` and as `x.html` is two different questions, and both are asked of an uploader without the permission. Before this
permission existed, a source already under `public/` was exempt from re-scanning on the reasoning that its bytes were already served — which let an SVG
that the SVG ruleset accepted be re-cropped under an `.html` name and served as live markup, unscanned. Authorization now decides, so where the file
sits is irrelevant.

Files stored before these rules are never re-examined and never rewritten. `rake camaleon_cms:security:scan_uploads` lists what today's rules would
refuse, read-only, for an operator to review. The task reads the media folders of each site, the private media folder and the whole
contact form folder.

**Defaults:** administrators hold it through `can :manage, :all`, exactly as for `contact_form_unfiltered_html`, and the same reasoning about seeding,
locked checkboxes and the absence of a backfill applies unchanged. `editor`, `contributor` and `client` never receive it. **`manage :media` does not
imply it** — reaching the upload and crop endpoints is a different question from skipping the scan, which is the whole point of the split.

### Granting to a custom role

Via the Admin UI:

1. Navigate to Settings → User Roles
2. Edit the desired role
3. For contact forms, check **Allow unfiltered HTML in contact forms** under Manager Permissions
4. For uploads, check **Allow unscanned media uploads** under Manager Permissions
5. For post content, check **Allow unfiltered HTML in post content** under the relevant post type
6. Save the role

Via the Rails console:

```ruby
site = CamaleonCms::Site.first
role = site.user_roles.find_by(slug: 'editor')

# Manager family — contact-form markup settings (all forms on the site) and unscanned uploads
manager_meta = role.get_meta("_manager_#{site.id}", {})
role.set_meta("_manager_#{site.id}", manager_meta.merge(contact_form_unfiltered_html: 1,
                                                        media_unfiltered_upload: 1))

# Post-type family — per post type, for Post#content
post_type = site.post_types.find_by(slug: 'post')
pt_meta = role.get_meta("_post_type_#{site.id}", {})
pt_meta[:post_content_unfiltered_html] = (pt_meta[:post_content_unfiltered_html] || []) + [post_type.id]
role.set_meta("_post_type_#{site.id}", pt_meta)
```

As with `select_eval`, the Admin role's checkboxes may appear unchecked in the UI even though the permission is effective — admin access comes from
`can :manage, :all`, not from role meta.

### Background jobs and console usage

All three checks, and the scan of a custom field value at save, read the acting user and site from `CurrentRequest`. Each of them **fails
closed**: when the user or the site is missing, the caller is untrusted, whatever the permissions of its role. A post-content save with disallowed
markup is refused, and so is a custom field value that the scan refuses. A contact-form save is refused, and an upload is scanned. Saves and
uploads from background jobs, rake tasks, or the console therefore get the untrusted treatment by default. To save raw HTML or upload an unscanned file from those
contexts, set the request context first, as shown in the `select_eval` section above:

```ruby
CurrentRequest.user = CamaleonCms::User.find_by(username: 'admin')
CurrentRequest.site = CamaleonCms::Site.first
# ... perform the save ...
CurrentRequest.reset
```

### Auditing

To find roles holding any of the three permissions:

```ruby
CamaleonCms::Site.all.each do |site|
  site.user_roles.each do |role|
    manager = role.get_meta("_manager_#{site.id}", {})
    post_type = role.get_meta("_post_type_#{site.id}", {})
    puts "#{site.name}/#{role.slug}: contact_form=#{manager[:contact_form_unfiltered_html].inspect} " \
         "upload=#{manager[:media_unfiltered_upload].inspect} " \
         "post_type=#{post_type[:post_content_unfiltered_html].inspect}"
  end
end
```

No permission applies retroactively. Revoking a role's access stops future raw saves and unscanned uploads but leaves previously stored markup and
already-uploaded files untouched — audit existing post content, contact-form settings and the media library after revoking.

This matters more for contact forms than for post content, because the gate runs on save rather than on render: a form saved before 2.9.3, or by a
holder of the permission, keeps rendering whatever it holds until someone saves it again. Re-saving a form as an untrusted author is a way to find out
whether it holds anything the gate would refuse — the save will fail and name the field.

## Security: Off-site redirect allowlist

Unlike the controls above, this is not a role permission — no user holds it. It is a site- and plugin-level allowlist that governs where the admin
session flows (`login`, `logout`, registration) will send the browser after they run.

By default those flows follow only a **same-host** destination: a relative path, or an absolute `http`/`https` URL whose host matches the request host
(compared case-insensitively per RFC 3986). A caller-supplied `return_to` (URL parameter or cookie), an `after_login`/`user_registered` hook's redirect,
and `login_user`'s explicit `redirect_url` are all held to that rule, so a value such as `return_to=https://evil.example/phish` is dropped in favour of
the flow's safe default — the dashboard, or the login page on logout. That is what closes the open redirect
([#1258](https://github.com/owen2345/camaleon-cms/pull/1258)); a non-`http` scheme that embeds the request host (`javascript://your-host/…`) is refused
for the same reason.

A legitimate off-site redirect — an SSO hand-off to an identity provider, a payment provider's hosted checkout — is permitted in one of two ways, both
**fail closed** (nothing off-site is reachable until you opt a specific host or destination in) and both **`http`/`https` only**.

### Trusting a host (the allowlist)

Add the destination's host to the site's `redirect_allowed_hosts` option — a comma-separated list, hosts compared case-insensitively. Once listed, any
session flow (including a user-supplied `return_to`) may redirect to that host:

```ruby
site = CamaleonCms::Site.first
site.set_option('redirect_allowed_hosts', 'idp.example.com, checkout.stripe.com')
```

A plugin can contribute a host at runtime instead of relying on site configuration, by handling the `safe_redirect_hosts` hook and appending to
`args[:hosts]` — the idiomatic way for an SSO or payment plugin to declare its own provider. Declare the hook in the plugin's `config/config.json` and
append the host in the named helper method:

```json
"hooks": { "safe_redirect_hosts": ["add_trusted_redirect_hosts"] }
```

```ruby
# in the plugin's helper (declared under "helpers" in config.json)
def add_trusted_redirect_hosts(args)
  args[:hosts] << 'idp.example.com'
end
```

Exact host match only — there is no wildcard or subdomain matching; list each host you trust.

### Vouching for a destination (the opt-in)

When the destination host is not known in advance — a per-request checkout URL, say — an `after_login` or `user_registered` hook may vouch for its own
redirect by setting `allow_external_redirect` alongside the `redirect_to`/`redirect_url` it sets:

```ruby
def after_login(args)
  args[:redirect_to] = my_dynamic_checkout_url   # any host
  args[:allow_external_redirect] = true
end
```

This is the one path that follows an off-site host without allowlisting it, so use it only for a destination the plugin has itself constructed and
trusts — **never** one derived from request input, which would re-open the open redirect. It is available only on these server-set hook redirects; a
caller-supplied `return_to` can never opt itself in this way, so it cannot be reached from a crafted URL. (`login_user` exposes the same control as an
`allow_external:` keyword for code that calls it directly.)

A followed off-site redirect is emitted with Rails' `allow_other_host` where the framework supports it (7.0+), so the redirect backstop permits it; a
same-host redirect keeps that backstop as a second layer.

### Auditing

The allowlist is per site. Hook-contributed hosts are added per request and are not stored, so they live in plugin code rather than the database:

```ruby
CamaleonCms::Site.all.each do |site|
  puts "#{site.name}: redirect_allowed_hosts=#{site.get_option('redirect_allowed_hosts', '(none)').inspect}"
end
```

An empty or unset `redirect_allowed_hosts`, with no plugin handling `safe_redirect_hosts` and no hook setting `allow_external_redirect`, is the default
strict same-host posture.

## Security: Post decorator class option

Not a role permission either, but a validity rule that applies to every writer, administrators included. A post type's
`cama_post_decorator_class` option names the class `Post#decorator_class` loads to decorate every post of the type, and post type options are
written by plugin and theme save hooks as well as by core. Every option writer (`set_option`, `set_options`, `delete_option`,
`data_options` and a direct `set_meta`, whatever form the options arrive in) ends in `set_meta`. Its check in `CamaleonCms::PostType`
holds the option to an allowlist. A write that changes the option to a value that is not blank must name a subclass of
`CamaleonCms::PostDecorator`.

A blank value clears the option, and a write that leaves a stored value unchanged is not refused for it. Any other write that names no such
subclass is refused. The error names the option, and the value when it is a class name. The admin panel answers that refusal as
`openspec/specs/custom-field-value-rejection/spec.md` specifies for a refused admin save. It raises a refusal that comes while serving a
page, where a redirect would only reach another page that refuses. A value passed in `data_options`, or in the `_default` meta of
`data_metas`, fails the save as a validation, before anything is written.

A post resolves its decorator through `PostType#post_decorator_class`: the named class when it passes the same check, otherwise the default,
with a warning naming the ignored value once per request. Rows written around `set_meta`, such as an importer creating `CamaleonCms::Meta`
rows directly, are not checked at save; the read and the audit below still cover them. Nothing stored is rewritten. The convention is
specified as `openspec/specs/post-decorator-class-integrity/spec.md`.

### Auditing

`bundle exec rake camaleon_cms:security:scan_content` lists, next to the content today's gates would refuse, every post type whose stored
decorator option names no loadable post decorator (written before the check, left behind by a removed plugin, or imported) and every post
type whose options cannot be read. Clear such a value or point it at a post decorator by hand.
