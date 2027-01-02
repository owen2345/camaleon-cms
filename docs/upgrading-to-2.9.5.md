# Upgrading to 2.9.5

Version `2.9.5` is a bug-fix and security release. It corrects the long-standing inversion of the
media `is_public` flag (with a repair task for existing installs and hardening around stale media
caches), contains media folder deletion to the media root, lets sites carrying taxonomy rows from
a removed plugin be deleted again, and raises the bundled `cama_contact_form` floor to the release
that completes its security series.

**Your stored files are never touched by upgrading.** One change in this release does rewrite
database rows: the media *cache* table (which mirrors your storage) is purged and rebuilt by the
repair task below — the files themselves, their locations, and their access control are unchanged.
Each change is described in full in [CHANGELOG.md](../CHANGELOG.md), where **breaking changes**
are flagged per entry; this guide is the upgrader runbook — what to do, what you may observe, and
what theme/plugin developers should know.

## At a glance — what applies to you

| If your install… | Do this |
| --- | --- |
| **Any install** | `bundle update camaleon_cms`, deploy, then **immediately** run the [media visibility repair](#media-visibility-repair) |
| Reads `site.public_media` / `site.private_media` or `media.is_public` **directly** (reports, plugins, exports) | Those now return what their names say — drop any compensating inversion ([details](#notes-for-theme--plugin-developers)) |
| Hit `NameError: undefined local variable or method custom_field_groups` deleting a site or taxonomy row | Nothing — retry the delete after upgrading ([details](#deleting-legacy-taxonomy-rows-no-longer-crashes)) |
| Uses the **contact form** | The same bundle update raises `cama_contact_form` to `~> 0.1.15` |
| Has plugins or themes that submit post template or layout values, non-ASCII meta keys or a status other than published/pending/draft, or relies on a non-publisher reaching `published` | Offer templates through the hooks; a user without the publish permission now stays at `pending` on create, update and restore; run the scan task for stored values ([details](#post-templates-reserved-keys-and-restore)) |
| Has colorpicker custom fields that ever held free text | Review affected records — sibling field values may have been blanked ([details](#audit-custom-field-values-after-a-colorpicker-crash)) |
| Has **checkboxes** custom fields | Admin saves store them again. Check the options again on the records that a user saved through an admin form since 2.9.2 ([details](#admin-saves-store-checkboxes-custom-fields-again)) |
| Has a custom field whose slug is a number, such as `2020` | Admin saves store the fields beside it again. Review the records that a user saved through an admin form on 2.9.2 to 2.9.4 ([details](#a-field-with-a-numeric-slug-no-longer-removes-the-values-beside-it)) |
| Sets `cama_post_decorator_class` on a post type (a plugin or theme decorator) | It must name a `CamaleonCms::PostDecorator` subclass; the scan task lists stored values that are now ignored ([details](#cama_post_decorator_class-must-name-a-post-decorator)) |
| Runs a plugin or theme whose manifest names a hook handler its helpers don't define | That hook now raises `NoMethodError` on controllers too — define the handler or drop the entry; camaleon-ecommerce's **Upgrade** button is one such case ([details](#hook-handlers-run-once-per-dispatch)) |
| Has a plugin or theme that reads a saved record's `data_options`/`data_metas` back, or overrides `save_metas_options_skip` | They read `nil` once written and the hook is gone — read `options`/`get_meta` instead ([details](#data_options-and-data_metas-are-written-once)) |
| Sets `$current_site` anywhere: an initializer, a console script, a rake task | It is no longer read. On a server, map your domains to your sites; elsewhere, pass the site to `current_site(site)` ([details](#the-current_site-global-is-no-longer-read)) |
| Has a client that sends multipart requests with a charset on a part, or has its own Rack middleware that must run before Rack parses the body of a request | A multipart request with a part in a charset that is not ASCII-compatible (UTF-16) gets a 400, not a 500. Camaleon adds the `CamaleonCms::MultipartEncodingGuard` middleware for it ([details](#a-multipart-request-with-a-part-in-utf-16-gets-a-400)) |
| Calls `reset_ability`, assigns `PostDefault.current_user`/`current_site`, compares a boolean meta to `'t'`/`'f'`, or reads a record after `reload` or on a `dup` copy | `reload` rebuilds the ability and drops memoized reads; a boolean meta reads as the boolean whenever it was stored ([details](#reload-and-dup-drop-a-records-memoized-state)) |
| Has plugin or theme code that changes a `get_meta` default in place and reads the meta again without `set_meta`, reads back the object it passed to `set_meta` on the same instance, or passes a numeric meta it just wrote to a String method | Write changes with `set_meta`, and call `.to_s` before a String method; a read returns what a reloaded record reads ([details](#get_meta-and-set_meta-read-as-a-freshly-loaded-record)) |
| Calls or wraps the post editor's draft save (`window.save_draft`, `App_post.save_draft_ajax`, `App_post.save_draft`), wraps `$.ajax`, or listens to the post form's `submit` or an editor textarea's `change` | The save is asynchronous now: read the draft in the callback, and check the notes on wrappers and listeners ([details](#the-post-editors-draft-save-is-asynchronous)) |
| Has a plugin controller that confines its settings save with `cama_permitted_field_options`, or custom fields placed on a nav menu through the settings form | Pass `field_groups: @plugin.get_field_groups` to keep other plugins' slugs out; a menu item's custom fields are stored again ([details](#admin-custom-field-saves-store-only-the-records-own-fields)) |
| Has plugin or theme code that passes a group number to `set_field_value`, `set_field_values`, `update_field_value`, `get_field_value` or `get_field_values`, or rescues an error of those methods | The group number must be nil, or an integer from 0 to 2147483647 (an Integer, or a String of 1 to 16 digits). `set_field_value`, `set_field_values` and `update_field_value` raise `ActiveRecord::RecordInvalid` for any other number. The exception is a negative Integer in `update_field_value`: it raises no error, and it finds a stored value with that number down to -2147483648. The two readers read no value for any other number, except a negative Integer down to -2147483648. They read each group of a list of such numbers (`[0, 1]`, `[-1, 0]`) ([details](#custom-field-group-numbers-are-validated)) |
| Copies a custom-field value (`dup`), or clones posts with the master branch of `camaleon-post-clone` | The copy of a stored value with a negative group number is invalid, and the clone of its post raises `ActiveRecord::RecordInvalid` ([details](#custom-field-group-numbers-are-validated)) |
| Has plugin or theme code that passes a plain Hash with String keys (a `JSON.parse` result) to `set_field_values`, or args with String keys to `set_field_value` | The call now stores the values as the payload or the args give them. Before, `set_field_values` deleted every stored value of the record and stored nothing, and `set_field_value` ignored each String key of its args. A String key and its Symbol twin at one level now raise `ArgumentError` ([details](#set_field_values-reads-a-plain-hash-with-string-keys)) |
| Has plugin or theme code that changes the slug of a site, or destroys a site, in a transaction of its own, and reads `PluginRoutes.get_sites` before the commit | The list holds the change after the commit. Call `PluginRoutes.reload` in the transaction when the code needs the change sooner ([details](#a-site-asks-for-the-reload-of-the-routes-after-its-commit)) |
| Has plugin or theme code that gives a post type a new slug, or destroys a post type, in a transaction of its own, and needs the routes before the commit | The routes change after the commit. Call `PluginRoutes.reload` in the transaction when the code needs them sooner ([details](#a-post-type-draws-the-routes-after-its-commit-for-a-new-slug-and-a-delete)) |
| Has plugin or theme code that stores a value with `PluginRoutes.cache_variable` in a transaction, and reads it after the commit | The value is gone after the commit. Store it after the transaction ([details](#pluginroutes-keeps-the-data-of-a-transaction-with-its-thread)) |
| Sees the admin message that Camaleon cannot draw the routes | Repair or deactivate the plugin or the theme whose route file raises the error that the message names ([details](#a-reload-of-the-routes-draws-them-on-trial-first)) |
| Has plugin or theme code that rescues an error of `PluginRoutes.reload` or `PluginRoutes.request_reload`, or a `routes_*.txt` file that mounts an engine | A route file that raises an error now gives `CamaleonCms::RouteDrawError`, and the routes of the app stay. Do not mount an engine in a `routes_*.txt` file ([details](#a-reload-of-the-routes-draws-them-on-trial-first)) |
| Has plugin or theme code that posts an admin save by XHR, without the `cama_ajax_request` param, and reads the answer | A refused save answers that XHR with the message as text and a 422, not with a redirect and a flash ([details](#an-xhr-admin-save-that-is-refused-gets-a-422)) |
| Has authors who saw a refused draft save in the post editor | Nothing. A refused draft save now stores nothing. The draft rows of the earlier refusals stay in the Drafts list. There, an author with the Delete permission of the post type can move their own rows to the trash ([details](#a-refused-draft-save-stores-nothing)) |
| Runs more than one site, and has administrators who change the slug of a site in its settings form | A site settings save that Camaleon refuses now stores nothing, so the site keeps its slug. Before, the site got the new slug, and the redirect of the refusal went to the old host. Check that each site answers on its host: a site keeps a slug that a refused save stored before the upgrade ([details](#a-refused-site-settings-save-stores-nothing)) |
| Has a plugin form, a script or a client that posts custom-field `values` to an admin save as a list that holds a hash or a list, or as a non-empty scalar, or the entry of a field as a non-empty scalar or a list | The save is now refused with a message, and the stored values stay. Before, such `values`, or such an entry beside a valid entry, removed the stored values of that field, and the save reported success. Send `values[<index>]` or a list of scalars ([details](#a-save-with-custom-field-values-in-an-unknown-shape-is-refused)) |
| Has plugin or theme code that passes a Hash, an Array, `ActionController::Parameters` or a boolean to `update_field_value` | The value is now stored as `set_field_value` stores one value: JSON for a Hash, an Array or `ActionController::Parameters`, and `"true"` or `"false"` for a boolean ([details](#update_field_value-stores-a-value-as-set_field_value-stores-one-value)) |
| Has plugin or theme code that passes an Array to `set_field_value` or `save_field_value` | The items are now read in the order of the Array. To append an Array after the stored items (`clear: false`), give an order after the last stored order ([details](#set_field_value-stores-the-items-of-an-array-in-order)) |
| Has plugin or theme code that passes a Hash or an Array that holds `ActionController::Parameters` to a meta, option or custom-field writer | Each Parameters object in it is stored as a JSON object, not as the inspect String of its Hash ([details](#parameters-in-a-hash-or-an-array-are-stored-as-json-objects)) |
| Has plugin or theme code that links to an admin form with `field_options` values in the query, to fill the form | A GET request now shows the values of the record. Store the values on the record, or create a record with them, then link to its edit form ([details](#a-get-request-shows-the-values-of-the-record-in-the-custom-field-form)) |
| Has a theme that reads one instance of a repeatable field group by its group number, a plugin with its own copy of the custom-fields partial, or code that reads `get_fields_grouped` for values that code stored with an `order` | A save in the admin no longer moves values to other group numbers, also after a delete of an instance. A plugin copy of the partial must pass the group numbers to the editor. `get_fields_grouped` gives its groups in ascending order of the group number ([details](#a-repeatable-field-group-keeps-its-group-numbers-in-the-editor)) |
| Has plugin or theme code that calls `tagEditor` | A tag name is now text, not HTML, in each value that the editor gets or gives ([details](#the-admin-javascript-shows-a-value-as-text)) |
| Has a role other than an administrator that stores markup in a plain custom field (`text_box`, `text_area`) or a quote or a space in a URL field, or a role with `settings`, `custom_fields` or `theme_settings` | Such a role is now refused markup outside the content allowlist in a field of any kind, unless it is trusted for the owner of the field. In a URL field, it is also refused a quote, an angle bracket, a backtick and whitespace before the end of the value. A role with `settings` or `custom_fields` can store any markup in the fields of each owner except a post, another site and its themes, and a role with `theme_settings` in the theme fields. Run the scan task ([details](#a-custom-field-value-of-every-kind-is-scanned-at-save)) |
| Has plugin or theme code that saves a `field_attrs` pair as a Hash for a role other than an administrator | A tag with an attribute in the pair, such as a link, can now be refused. Pass `pair.to_json`, which escapes `<` ([details](#a-custom-field-value-of-every-kind-is-scanned-at-save)) |
| Has a role that opens the custom field group pages with no `custom_fields` permission | That role now gets a redirect to the dashboard. Give it the permission ([details](#the-custom-field-group-pages-check-the-custom_fields-permission)) |
| Has authors who saw a server error on a save of deeply nested content, or of an element with many attributes | Nothing. The save is now refused with the message for disallowed markup ([details](#content-past-the-limits-of-the-markup-parser-is-refused)) |
| Runs a server with more than one thread, or has its own Rack middleware or code that reloads the routes | A reload of the routes now waits until the requests that run are done, for 10 seconds at most. Camaleon adds the `CamaleonCms::RouteReloadLock` middleware for it ([details](#a-reload-of-the-routes-waits-for-the-requests)) |
| Has plugin or theme code that registers a callback with `PluginRoutes.add_after_reload_routes`, or that makes more than one change that reloads the routes | The callback runs less often for the create and the delete of a site. The new `PluginRoutes.reload_once` draws the routes one time for the changes of a block ([details](#a-site-create-draws-the-routes-less-often)) |
| Has a top-level model, other than the configured user class, with the short name of a Camaleon model, such as `Post`, `Category`, `Site`, `User` or `Main` | The `owner` of a Camaleon meta or custom-field row is now the Camaleon record, not a record of your model ([details](#a-short-owner-name-resolves-to-the-camaleon-class)) |
| Has a plugin or host model with custom-field values and an `after_touch` callback | Each save of a value whose `owner` is a record of that model now touches the record and runs the callback ([details](#a-short-owner-name-resolves-to-the-camaleon-class)) |
| Has a plugin model that inherits `CamaleonRecord`, with a polymorphic association to a top-level host model, other than the configured user class, with the short name of a Camaleon model | That association now gives the Camaleon record of the same id. Define `polymorphic_class_for` in the plugin model ([details](#a-short-owner-name-resolves-to-the-camaleon-class)) |
| Has a plugin or theme shortcode whose output holds a backslash, or the text of another shortcode | The output now shows as written, and the other shortcode in it stays as text ([details](#a-shortcode-output-shows-as-written)) |
| Has a plugin or theme shortcode that reads `args[:shortcode_content]` | A shortcode with no closing tag now reads `nil` there. Before, it read the inner text of an earlier enclosing shortcode ([details](#a-shortcode-output-shows-as-written)) |
| Has plugin or theme code that calls `cama_replace_codes` with a value that holds a backslash or another code | The value now shows as written, and the code in it stays as text ([details](#cama_replace_codes-shows-each-value-as-written)) |
| Has a menu item name with a backslash sequence, such as `\0`, or theme code that passes `{__}` in the `container_prepend` or `container_append` option of `draw_menu` | The menu now shows the name and the `{__}` as written ([details](#a-menu-item-name-shows-as-written)) |
| Has a theme whose `on_active` handler installs a plugin, fires another hook, or reads `current_theme` or a theme helper | The handler now gets its own theme, and the theme gets the hooks that the handler fires. A handler that the theme also calls directly now runs two times ([details](#a-theme-is-the-current-theme-in-its-on_active-hook)) |
| Has a theme with a handler for a hook of a plugin install, such as `plugin_after_install`, a theme with an `on_inactive` handler, or code that replaces `site_install_theme` | On a site create, the theme of the site now gets the hooks of the default plugins, before its `on_active` hook. The create runs no `on_inactive` hook, and it no longer calls `site_install_theme` ([details](#a-site-create-gives-its-hooks-to-the-theme-of-the-site)) |
| Has code that calls `site_install_theme` or `site_after_install` with a theme key that comes from a request, or a `default_template` in `config/system.json` that is not installed | A key that no installed theme has now raises `ArgumentError` before the install changes the site. A site create with such a default theme now shows an error and creates no site ([details](#an-install-refuses-a-theme-that-is-not-installed)) |
| Has a theme or plugin hook that runs in a theme switch, or code that rescues an error of `site_install_theme` | A switch whose hook raises now rolls back, and the site keeps its old theme. A hook that undoes its work with `ActiveRecord::Rollback` must open its block with `requires_new: true` ([details](#a-theme-switch-that-fails-rolls-back)) |
| Lets a role without `media_unfiltered_upload`, or a visitor through a contact form, upload SVG, XML, XHTML, XSL or HTML files | The upload scan now reads the content of the DTD of such a file. List the stored files that the scan now refuses ([details](#the-upload-scan-reads-the-content-of-a-dtd)). The scan also refuses a file with a fatal XML error ([details](#an-upload-that-is-not-well-formed-xml-is-refused)), a file with an `xml-stylesheet` instruction and an XSLT stylesheet ([details](#an-upload-with-a-stylesheet-instruction-or-an-xslt-stylesheet-is-refused)). In a file of each type, the scan also refuses a blocked URI scheme that a named reference such as `&colon;` completes ([details](#the-upload-scan-reads-a-named-reference-in-a-uri-scheme)). It also reads an HTML file as a browser parses it ([details](#the-upload-scan-reads-an-html-file-as-a-browser-parses-it)) |
| Has authors who save a `video`, `audio`, `iframe` or `object` element in a text editor, or a page that needs the HTML filter of the TinyMCE media plugin | The text editors no longer filter the content of such an element, so its scripts and `on*` attributes stay. A page that needs the filter gives `media_filter_html: true` to `cama_get_tinymce_settings`. A `tinymce_global_settings["settings"]` handler turns it on for the editors of Camaleon ([details](#the-text-editors-keep-the-content-of-a-media-element)) |
| Has authors who paste markup with event handlers, such as `onclick`, into a text editor | A paste now loses its `on*` attributes, scripts, comments, `srcdoc` attributes, script URLs and `data-mce-` attributes. It also loses `base` elements, `meta` refreshes, raw text elements whose text holds `<`, and `data:` URLs of SVG `use` elements. A drop of dragged markup is a paste too. Content that an author writes does not change ([details](#a-paste-loses-its-event-handlers-and-scripts)) |
| Has authors who paste markup with event handlers into a text editor, or a plugin with a text editor of its own | Before such a paste, the editor now asks the author in a dialog box. An administrator, and a role that is permitted to store such markup, can keep the paste as it came. A script that calls `mceInsertClipboardContent` gets the insert only after the choice of the author, or none ([details](#a-text-editor-asks-before-a-paste-with-code)) |
| Has administrators, or roles that the save scan trusts for unfiltered markup, who write scripts or event handlers in a text editor | The text editor of such a role now keeps each element, each attribute and each script URL. Before, TinyMCE removed some of them at each save. A handler that needs no action, such as `onerror` of an image, now runs in the editor of such a role ([details](#the-text-editor-of-a-trusted-role-keeps-all-markup)) |
| Has trusted roles that save content with missing or wrong end tags in a text editor, such as `<p>a <i>b</p><p>c</p>` | A save now stores what a page shows: `c` in italics here. A block in a paragraph can leave an empty line, and a link around a block in a paragraph becomes two links ([details](#the-text-editor-of-a-trusted-role-reads-markup-as-a-browser)) |
| Has a role other than an administrator that stores content with a `data-mce-` attribute, such as `data-mce-src`, or with a `data-*` or `aria-*` name that holds a dot, or with an attribute value with no quotes that holds a quote or a no-break space, or with a tag that TinyMCE reads in another way than the browser, or with a character reference such as `&#106q;` or `&ltp;`, or the character U+FEFF, in an attribute value | The save of such a value is now refused, unless the role is trusted for the owner of the value, as for other markup outside the allowlist. Run the scan task ([details](#a-data-mce--attribute-a-name-with-a-dot-or-a-value-that-the-editor-splits-is-refused-at-save)) |
| Has content with a script that holds `<!--` and then `<script`, or a tag such as `</scripts>`, in its text | The text editor of a trusted role now keeps the whole script at a save. Before, a text editor with no rule of a plugin cut such a script. If an earlier save cut a script, correct it ([details](#a-text-editor-ends-a-script-where-a-browser-ends-it)) |
| Has content with a `title`, `style` or `textarea` element in an `svg` or `math` element | A text editor now ends such an element where a browser ends it. Before, an end tag in a comment ended it, and a save could store a comment start with no end. If an earlier save did so, end that comment in the source code ([details](#a-text-editor-ends-a-script-where-a-browser-ends-it)) |
| Has content with a `plaintext` element | In most places, a save in a text editor now stores the text of that element in a `pre` element. A page then shows that text as written there. Before, that element also made text of the rest of the page. After that save, the rest of the page shows as it does on other pages ([details](#a-text-editor-stores-the-text-of-a-plaintext-element-in-a-pre-element)) |
| Has content with `<![CDATA[` or `<!--[CDATA[` that a trusted role saves in a text editor | A save in the text editor of that role no longer stores a hidden comment in a form that a page shows. If an earlier save did so, correct that content ([details](#the-text-editor-of-a-trusted-role-keeps-a-comment-that-starts-with-cdata-hidden)) |
| Has content with two attributes of one name on an element, such as two `style` attributes | A save in a text editor now keeps the first one, as a browser shows it. Before, it kept the second `style`, `href` or `src` ([details](#a-text-editor-keeps-the-first-of-two-attributes-with-one-name)) |
| Has content with a character reference that needs no `;` for a browser, such as `&amp` or `&copy` before a space | A save in a text editor now keeps the value that the page shows, and stores `&amp` as `&amp;`. Before, it stored `&amp;amp`, and the page then showed `&amp` ([details](#a-text-editor-reads-a-character-reference-as-a-browser-reads-it)) |
| Has content with a `/` before the end of the start tag of an element that can have content, such as `<i class="fa fa-check" />` | A save in a text editor now keeps that element open, as a page shows it. Write `<i class="fa fa-check"></i>` for an element with no content ([details](#a-text-editor-keeps-an-element-open-after-a-slash-in-its-start-tag)) |
| Has a trusted role that saves a script URL in a text editor, or content with an `href` or `src` that holds the text `javascript:` | A save in a text editor no longer removes such a value, so a trusted role can store a script URL there. The save scan still refuses it for each other role ([details](#the-text-editors-remove-no-url-value)) |

---

## Media visibility repair

Media rows stored `is_public` as the *opposite* of each file's real visibility, ever since the
media cache table was introduced (2018): `site.public_media` returned the site's private files and
vice versa. The media browser and file serving were unaffected — they key off the upload mode and
storage path, never the stored flag — but any direct reader of the flag or the associations got
inverted answers. Uploads now store the flag matching real visibility.

**Action required (one step, right after deploying):**

```bash
RAILS_ENV=production bundle exec rake camaleon_cms:repair_media_visibility
```

What it does: the media table is a pure cache of your storage, so the task purges the cached rows
(in batches) and rebuilds them through the corrected code, deriving every flag from where each
file actually lives. Local sites get their public cache rebuilt eagerly by the task; private
caches and cloud-storage (AWS) sites rebuild automatically on their next media browse. The task
is **convergent — safe to run again at any time**, including on an already-correct database, and
it also cleans up stale, duplicate, or orphaned cache rows from before the upgrade.

**Run it before further media activity.** Until it runs, pre-upgrade cache rows sit in the
opposite collection from where the corrected code looks, so the media browser can mislist
existing entries, and the first browse may trigger a full storage re-scan (a slow request that
also duplicates rows). None of this damages your files — uploads that collide with an uncached
name are renamed (`file_1.ext`), deletes tolerate a missing cache row, and the repair task heals
any cache rows disturbed in the window — but the clean sequence is: deploy, run the task, resume
normal use. Expect the task to take roughly as long as a first browse of your media library
(it walks local storage and reads image dimensions).

**Also in this change** (each active immediately after deploy):

- Upload name-collision checks now consult storage as well as the cache: a file present on disk
  or S3 without a cache row gets a `_1` rename instead of being silently overwritten.
- Deleting a file or folder whose cache row is missing no longer errors after removing the file.
- Browsing an unknown media folder (stale bookmark, cleared cache) renders an empty listing
  instead of an error page.
- The admin media **clear cache** action now purges both the public and the private cache, and
  each rebuilds on its next browse.

---

## Media folder deletion is contained to the media root

A media folder-delete whose key resolved to the media root (e.g. `/.`) let a user with the media
permission delete the site's **entire upload directory** from disk. Deletion is now contained to
the media root; folders whose stored name or path collapses (e.g. one named `.`) no longer crash
with `SystemStackError` or delete sibling media on destroy, and such non-canonical names and
paths are refused at save. No operator action; you may observe the save-time refusal if something
was creating such folders programmatically.

---

## Deleting legacy taxonomy rows no longer crashes

A `term_taxonomy` row whose `taxonomy` value matches no model — typically left behind by a plugin
that was removed or that renamed its taxonomy, such as `ecommerce_coupon` — loads as the base
`CamaleonCms::TermTaxonomy` by design. Destroying one raised `NameError: undefined local variable
or method custom_field_groups` (the identifier's quoting in the message varies by Ruby version),
which also aborted **`Site#destroy`** for any site owning such a row: the site could not be
deleted at all. Both now complete normally. No operator action, and
nothing to repair — simply retry the delete. Rows that map to a real model are unaffected.

---

## Pick up the dependency fix

```bash
bundle update camaleon_cms
```

- **`cama_contact_form` `~> 0.1.15`** covers 0.1.14, the release completing its contact-form security
  series (output escaping, auto-reply recipient validation, a submission throttle, an
  attachment-count cap, upload-scan coverage, an e-mail tracking-pixel block, and
  response-file-cleanup confinement). Drop-in; no config or API change.
- **`cama_meta_tag` `>= 1.7.3`** saves only its six SEO options from the category and post type
  forms. A theme or plugin that adds its own `options[...]` inputs to those forms must save them from
  its own hooks.
- **json stays below 3.** Every released Rails fails under json gem 3 in ActiveSupport's JSON
  encoding or decoding, so camaleon_cms requires json `< 3`. The update moves a bundle that already
  resolved json 3 back to 2.x; a gem that requires json 3 cannot be bundled with this release.

---

## Post templates, reserved keys and restore

The admin post save and its draft autosave stored every `meta[...]` and `options[...]` key a request
carried. A non-admin could point a post at any view the template lookup finds, and an admin view
broke that post's public page. Anyone could replace the post's whole options hash with `meta[_default]`.
A contributor without the publish permission could store `options[status_default]=published` and
restore the post to publish it.

- A non-admin's template or layout value must be blank or one the post editor offers. An
  administrator's is stored as written. The same offered-list rule applies to a post type's
  `default_template`/`default_layout` for a non-admin, since a post falls back to it.
- Keys the engine maintains itself are refused from any request: `_`-prefixed metas, `visits`,
  `comments_count`, `status_default` and `draft_status`. A meta or option key must be an ASCII word
  (letters, digits, `_`, `-` and `.`), since MySQL's collations fold accented and fullwidth spellings
  onto those keys. A `meta`, `options` or `field_options` value that is not a set of fields (an array
  of pairs) is refused too, and the category, tag, site and theme saves now answer such a value with
  an error message instead of a server error.
- A submitted post status must be exactly `published`, `pending` or `draft`; any other spelling is
  refused. A blank status on an update leaves the post's current status alone.
- The post summary is content: for a user without the unfiltered-content permission it is held to the
  same scan as the body, since themes render the excerpt unescaped.
- A user without the publish permission can no longer reach `published` on any path: not by omitting
  the status on create (the column default), not on a blank-status draft update, and not through
  `restore`. `restore` acts only on trashed posts and returns a post to the status it had when that is
  a status a post may be restored to (`published` only for a publisher; a `draft_child` autosave buffer
  comes back as a buffer, not a standalone post).
- A refused save is decided before the `create_post`/`update_post` hooks run, and a refused update
  shows its refusal on the form rather than an authorization error for a role whose right rests on
  the post being published. A post with an unreadable options row no longer breaks its pages.
- Creating a post from an autosaved new-post draft now removes that draft buffer.

Either refusal names the field and saves nothing. Values stored before the upgrade are left as they
are, and a template or layout pointing at an admin view keeps breaking that post's public page until
it is cleared by hand: run `bundle exec rake camaleon_cms:security:scan_content` (read-only), which
now also lists posts and post types whose template, layout or default view is not a view of the site's
theme (a plugin hook may still offer it), options rows that are not JSON objects, and post summaries
the content scan would refuse.

---

## Audit custom-field values after a colorpicker crash

A colorpicker custom field accepts free text, and a saved non-colour value (for example a bare
number) crashed the admin edit form's field rendering on 2.9.4 and earlier. The damage was wider
than the broken picker: the crash aborted the rendering of every custom field registered after it,
and **saving the record in that state silently blanked those unrendered fields' stored values**
(the save replaces all of a record's field values with what the form posts, and the broken form
posted empties).

**Action:** if any of your colorpicker custom fields ever held a non-colour value, review records
of that post type that were edited and saved while on an affected version — their *other*
custom-field values may have been emptied and need re-entering. Rendering now survives bad values,
and a picker that is opened but not used no longer rewrites the field on close.

Separately, the per-kind field options in the custom-fields settings — colorpicker **Color
Format**, the date field's date-vs-datetime toggle, image **versions**, file **formats**, and the
posts field's post-type filter — were silently discarded on every save. They persist now, but any
choice made before this release was never stored: reopen the field group and pick them again.

---

## Admin saves store checkboxes custom fields again

Releases 2.9.2 to 2.9.4 had a defect in the admin saves of a **checkboxes** custom field. A save
dropped the checked options. It also removed the options that the record held, because a save
replaces all field values of a record. These admin saves had the defect in one or more of those
releases:

- Site settings and theme settings.
- Post types, posts and drafts.
- Categories and tags.
- Users and widget assignments.
- Plugin settings that a plugin saves through `cama_permitted_field_options`.

The menu item save stored no custom field on 2.9.2 to 2.9.4, so a menu item kept the options that it
held.

This release stores the checked options.

**Action:** this release does not restore the options that those saves removed. Review the records
with a checkboxes field that a user saved through an admin form on 2.9.2 to 2.9.4. Check their options
again. Code that calls `set_field_value` or `save_field_value` stored its values correctly.

---

## A field with a numeric slug no longer removes the values beside it

A custom field can have a slug that is a number, such as `2020`. Releases 2.9.2 to 2.9.4 had a defect
in the admin save of a form that shows such a field. The save dropped the other fields that the form
posted in the same group, and it removed their stored values. The defect applied in two cases:

- The save of a post or a draft, when a field group of the post or of its categories holds such a
  field.
- Each admin save of a form that shows such a field, when the host app runs Rails 6.1.

This release stores the fields beside such a field.

**Action:** this release does not restore the values that those saves removed. Find the fields with
such a slug in a Rails console:

```ruby
CamaleonCms::CustomField.where(object_class: '_fields').select { |field| field.slug.to_s.match?(/\A-?\d+\z/) }
```

Review the records whose form shows one of these fields, and that a user saved through an admin form
on 2.9.2 to 2.9.4. Code that calls `set_field_value` or `save_field_value` stored its values
correctly.

---

## A custom field value of every kind is scanned at save

Before, the save scanned only the values of the `editor`, `field_attrs` and URL kinds. So a `text_box` value, or a value of another kind, could hold a `<script>`. The `data` shortcode puts such a value into a page as markup, and the script ran there.

Now the save scans the value of every kind for an author who is not trusted. A value with markup outside the post-content allowlist is refused, and the author sees an error that names the field. A `<` before a letter starts a tag. So `x<y`, `John <john@example.com>` and `Fish & Chips <today>` are refused, because their tags are outside the allowlist. A `<` that starts no tag, as in `a < b & c`, and allowed formatting, such as `<b>bold</b>`, are stored as written.

A value of a URL kind (`url`, `image`, `audio`, `video`, `file`) is also refused when it holds a quote, an angle bracket or a backtick. Whitespace at the start or inside the value is refused too, but whitespace at its end passes. Encode such a character, for example `%20` for a space. In a translated value, the translation markers pass. The URL rules also read each translation, as the page shows it.

A value of any kind that parses as JSON is also scanned by its decoded members and keys, because `the_json_field` shows them. So a `text_area` value that is the `to_json` form of `{ label: '<script>alert(1)</script>' }` is refused, although the JSON escapes `<`.

A `field_attrs` value is also scanned as stored, because the `data` shortcode shows the stored JSON. Code that saves a pair as a Hash stores `<` as it is and writes each quote of an attribute as `\"`. So a tag with an attribute in such a pair, such as a link, can be refused. Pass `pair.to_json` instead, which escapes `<` as the admin form does. The template of the field shows a member that is an object or an array as Ruby text, which also writes each quote as `\"`. So a tag with an attribute in such a member, such as a link, can be refused, also in the `to_json` form.

These authors are trusted:

- An administrator, for each value.
- A role with `post_content_unfiltered_html` for a post type, for the fields of its posts.
- A role with `settings` or `custom_fields`, for the fields of each owner that is not a post, except another site and its themes. Examples are the current site, its theme and a category. This is new.
- A role with `theme_settings`, for the fields of a theme of the current site. This is new.

**Action:** run `bundle exec rake camaleon_cms:security:scan_content`. It now lists a stored value of any kind that the scan refuses. Stored values do not change. A plugin that saves such a value from a job or a rake task sets the request context first. [Background jobs and console usage](security/permissions.md#background-jobs-and-console-usage) shows how.

---

## The `$current_site` global is no longer read

`current_site` resolved the `$current_site` global ahead of everything but an explicit argument, and
when no site matched a request the error log advised setting it to `CamaleonCms::Site.first.decorate`.
A server that followed that advice served every request of a process from that one site record, and a
record keeps the options and metas it has read in memory. The process then never saw site settings
saved by another worker, a console or a job, it kept serving cached pages that other workers'
`front_cache` invalidations retired, and its threads updated one shared options hash. The global is
gone from the resolution order, and the log points to domain mapping instead.

**Action:** search your app for `$current_site`. On a server, remove the assignment and map your
domains to your sites ([how](https://camaleon.website/documentation/category/139779-examples/how.html)).
In a console, a script or a rake task, pass the site instead; later `current_site` calls in that
process return it:

```ruby
include CamaleonCms::SiteHelper
current_site(CamaleonCms::Site.find(id))
```

The `camaleon_cms:generate_thumbnails` task, which set the global, is removed: it iterated a `fog`
connection the uploader no longer opens, so it raised before reaching a file.

---

## A multipart request with a part in UTF-16 gets a 400

A part of a multipart request can name a charset, for example
`Content-Type: text/plain; charset=UTF-16LE`. For a charset that is not ASCII-compatible (UTF-16,
UTF-32, UTF-7), the param parser of Rack raises an encoding error. Rack 3.2 converts a part in
ISO-2022-JP to UTF-8, so that part gets the error only for bytes that Rack cannot convert. Before,
the server answered such a request with a 500, in each controller of the host app. Now the request
gets a 400 with the body `Bad Request`, and no controller action starts. No browser form sends such
a part.

Camaleon adds the Rack middleware `CamaleonCms::MultipartEncodingGuard` to the host app, directly
after `ActionDispatch::Executor`. It parses the params of each multipart request, and it answers an
encoding error of the parser with the 400. Each other error of the parser stays with Rack and
Rails.

**Who must act.** Nobody, with the default middleware stack. Check your app if it has its own Rack
middleware that must run before Rack parses the body of a multipart request. Examples:

- A middleware that reads or changes that body.
- A middleware that changes a header that the parser reads, for example `Content-Type`.
- A middleware that sets an option of the parser, for example `rack.multipart.tempfile_factory`.
- A middleware that refuses a request before the parse, for example for its size.

Rack now parses that body in the guard, before each middleware that comes after the guard. Before,
`Rack::MethodOverride` parsed the body of a POST, and Rails parsed the body of each other method
later. An API-only app has no `Rack::MethodOverride`, so there Rails parsed the body of a POST too.

---

## A reload of the routes waits for the requests

Camaleon reloads the routes when an admin saves a post type or a site. A change of a plugin, a theme
or the languages of a site reloads them too. Before, a request that ran during the reload on another thread could
get a 500 (`NameError` for `cama_root_url`, or `ActionController::UrlGenerationError`). Now the reload
waits until the requests that run are done, and new requests wait until the reload is done.

The reload waits for 10 seconds at most. Then it reloads the routes while the requests run, as before,
and it writes a warning to the log: `Camaleon CMS: the routes reload while N requests still run`.

Camaleon adds the Rack middleware `CamaleonCms::RouteReloadLock` to the host app, directly after
`CamaleonCms::MultipartEncodingGuard`.

**Who must act.** Nobody. A job or a thread outside a request that uses a route helper is not covered.

---

## A site create draws the routes less often

The create of a site in the admin panel reloaded the routes 8 times, and the delete of a site 3
times. Now the create draws the routes 3 times, and the delete draws them one time. The create
draws them one more time for each default plugin that no other site has. A site delete in other
code, such as `site.destroy` in a plugin, also draws them one time. Before, a site delete drew them
one time for each post type of the site, and one more time.
`PluginRoutes.reload` does not change: it draws the routes at once.

Two new methods are there for code that makes more than one change:

```ruby
PluginRoutes.reload_once do
  %w[my_plugin my_other_plugin].each { |key| plugin_install(key) }
end
```

`PluginRoutes.reload_once` runs the block. In the block, `PluginRoutes.request_reload` leaves the
draw to the end of the block when the draw adds no route. The block then draws the routes one time,
unless it drew them after that call.

`site_install_theme` and the activation of a plugin with `plugin_install` call
`PluginRoutes.request_reload`. The create of a post type calls it too. For a new slug and for a
delete, a post type calls `PluginRoutes.reload_after_commit`
([details](#a-post-type-draws-the-routes-after-its-commit-for-a-new-slug-and-a-delete)). A post type
that its site destroys does not call it: the site calls it after its own delete.

A site calls it for its create and its delete, after the commit of its transaction. For a new slug,
it calls it when the list of `PluginRoutes.get_sites` is loaded and does not hold that slug. The
main site calls it also when the last reload drew another default host than its stored slug
([details](#a-site-asks-for-the-reload-of-the-routes-after-its-commit)).

A draw that adds a route does not wait. These changes draw the routes at once, as before:

- a new post type, or a new slug of a post type after its commit
- a language that no site had
- the first activation of a plugin or a theme

So a route helper exists at the same moment as before. Outside a block,
`PluginRoutes.request_reload` reloads the routes at once.

A callback of `PluginRoutes.add_after_reload_routes` runs after each draw. It now runs 3 times for
a site create, not 8 times. For a site delete, it runs one time, not 3 times.

**Who must act.** Nobody.

---

## A site asks for the reload of the routes after its commit

A site asks for a reload of the routes when it is created, when it gets a new slug, and when it is
deleted. It now asks after the commit of the transaction that holds the change. Before, it asked in
the transaction. When that transaction rolled back, `PluginRoutes.get_sites` kept the data of the
transaction. The list held a slug that was not stored, or it lacked a site that was not deleted.

A create or a delete outside a transaction reloads the routes right after it, as before. A new slug
outside a transaction reloads them too while the list of `PluginRoutes.get_sites` is loaded. While
the list is not loaded, the site asks for no reload: the next read of the list loads the sites
from the database. The main site is the exception: it asks for the reload when the routes hold
another default host than its stored slug. In a transaction that rolls back, the site asks for no
reload. A new post type still reloads the routes in the transaction.

**Who must act:** code that reads `PluginRoutes.get_sites` in a transaction, after it changed the
slug of a site or destroyed a site there. The list holds the change after the commit. Call
`PluginRoutes.reload` in the transaction when the code needs the change sooner.

---

## A reload of the routes draws them on trial first

`PluginRoutes.reload` now loads the route files of Camaleon into an empty route set first. Only
then does it draw the routes of the app. A route file can raise an error, for example the
`routes_*.txt` file of a plugin or a theme with a syntax error. The reload then raises
`CamaleonCms::RouteDrawError`, and the routes of the app stay as they were. Before, the app lost
its routes, and each request failed until the next good draw.

The message of the error names the error of the route file, and `cause` is that error. The new
`PluginRoutes.check_routes` runs the trial alone: it raises the same error, and it draws nothing.

`PluginRoutes.trial_routes` runs the trial too, and returns it. `PluginRoutes.reload(trial:)` then
draws from the data of that trial. It runs a trial of its own when another reload drew the routes
after that trial, for example a reload of another thread. It also runs one when the transaction of
that trial rolled back. It runs a trial of its own also after the commit of the outermost
transaction that was open at that trial. It draws nothing when the last draw is a reload of the
same thread that read the stored rows after that trial.

A trial reads the database with no query cache. So a reload in a request draws the rows that
another request stored, also when the request read the sites before. `PluginRoutes.get_sites` and
the lists of the enabled plugins read the database the same way when they fill the data of all
threads.

A site runs the trial in the transaction that gives it a new slug or deletes it. When the trial
fails, the site does not change.

In the admin panel, a request whose trial fails answers as a refused save
([the answers](#an-xhr-admin-save-that-is-refused-gets-a-422)). The message names the error of the
route file, and it says that Camaleon did not save the change. A change such as the languages of a
site is stored before the draw. The message then says that Camaleon kept the routes as they were.
Before, such a request gave a server error.

A theme switch that fails the trial redirects to the list of the themes. Its message says that
Camaleon did not save the change, because the switch rolls back, and the site keeps its old theme
([details](#a-theme-switch-that-fails-rolls-back)). Repair the route file that raises the error.

The switch draws the routes of the app after its transaction. After the commit of the switch, that
draw runs a trial again, so it has the rows that other connections stored during the switch. A route
file can start to raise an error after the trial in the switch. It then fails the trial of that
draw. The theme then stays switched, and the message says that Camaleon kept the routes as they
were. If your code lets that error through a transaction of its own, that transaction rolls the
switch back.

The trial loads `config/routes.rb`, `config/routes/admin.rb` and `config/routes/frontend.rb` of
Camaleon. Those files read the `routes_*.txt` files of the enabled plugins and themes. The trial
does not load the route file of the host app or of a plugin gem. Each reload now loads the three
files two times. In an app with one site, a reload took 94 ms, and 63 ms before.

**Who must act:**

- An operator who sees that message. Repair or deactivate the plugin or the theme whose route file
  raises the error. The log has the backtrace of the error.
- Code that rescues the error of a route file by its class, around `PluginRoutes.reload` or
  `PluginRoutes.request_reload`. Rescue `CamaleonCms::RouteDrawError`.
- A plugin or a theme with a `routes_*.txt` file that mounts an engine. The trial runs that
  `mount` too, and a `mount` changes the route set of the engine. Mount the engine in the route
  file of the host app.

---

## PluginRoutes keeps the data of a transaction with its thread

`PluginRoutes` keeps the site list of `get_sites` and the values of `cache_variable` for all
threads. A read while a transaction is open can give data that is not committed. Such a read now
fills data that only the thread of that transaction uses. The other threads read the data from
before the transaction.

After the commit, each thread reads the committed data. After a rollback, the thread reads the
stored data again. Camaleon then draws the routes again when a draw used the data of the
transaction. Before, a post type that a transaction created was in the site list of each thread
before the commit. After a rollback, it stayed in that list, and the app kept its route.

The rollback of a savepoint that used the data drops all of it. A `cache_variable` value that the
transaction stored before the savepoint is gone too, and the next read fills the data again.

The new `PluginRoutes.reload_after_commit` asks for a reload that waits for the commit of the open
transaction. A rollback drops the request, and with no open transaction the method calls
`PluginRoutes.request_reload` at once. A `requires_new` transaction is a savepoint: its request
waits for the commit of the outermost transaction. The reload runs right after the commit when
the transaction saved a site or a post type. Else it runs at the next call of `PluginRoutes`.

**Who must act:** code that stores a value with `PluginRoutes.cache_variable` in a transaction, and
reads it after the commit. The value is gone after the commit, so store it after the transaction.

---

## A post type draws the routes after its commit for a new slug and a delete

A new post type still draws the routes in its transaction. So a hook later in that transaction can
call the route helper of the post type, `cama_post_type_<id>_path`. A new slug and a delete of a
post type add no route helper. For them, the post type now calls
`PluginRoutes.reload_after_commit`, and the draw comes after the commit. A transaction that rolls
back draws nothing. A save or a delete outside a transaction draws the routes right after it, as
before.

**Who must act:** code that changes the slug of a post type, or destroys one, in its own
transaction. It must act when it needs the routes before the commit, for example for a call of
`recognize_path` with the new slug. Call `PluginRoutes.reload` in the transaction, after the save.

---

## Content past the limits of the markup parser is refused

The markup scan reads post content, the post summary and the custom-field values of each kind that
a non-admin user saves. It skips post content and the summary for a role with the
`post_content_unfiltered_html` permission. It skips a custom-field value for a role that it trusts
for the owner of the field ([details](#a-custom-field-value-of-every-kind-is-scanned-at-save)).

Its HTML5 parser raises an error past 400 nested elements, or past 400 attributes on one element.
Before, a save of such content gave a server error. Now the save is refused with the message for
disallowed markup. Content that the scan skips does not change.

The scan also reads post content and custom-field values that code saves with no request, such as
an import. Such code skips the scan only when it calls `unfiltered_content!` or
`unfiltered_value!`. Before, such a save raised `ArgumentError`. Now the record is invalid, and
`save` returns false.

The scan of content with many translated blocks is also faster. A value with 20,000 translation
markers took about 27 s to scan, and now takes about 3 s.

**Who must act.** Nobody.

---

## A refused draft save stores nothing

The post editor saves a draft by XHR: for Save Draft and Preview, and each minute after a change of
the form. A draft save that Camaleon refuses for a custom-field value now stores nothing, as a
refused post save does. Before, it stored the draft row with its metas, its categories and its
tags, without the custom-field values. The editor of a new post got no draft id. So each later
draft save of that editor stored one more draft row, up to the first save that passed.

**Who must act.** Nobody. The Drafts list of the post type shows the draft rows that the earlier
refusals left. There, their author, with the Delete permission of the post type, moves them to the
trash, and then deletes them in the Trash list.

---

## A refused site settings save stores nothing

The site settings form stores the name, the slug and the description of a site. It also stores the
options, the metas and the custom-field values of the site. Camaleon refuses such a save for a
custom-field value, or for custom-field `values` in an unknown shape. It also refuses an options or
metas container that is not a set of fields. A refused save now stores nothing, as a refused post
save does. Before, it stored the name, the slug and the description, and each part that came before
the refused part.

In an install with more than one site, the slug of a site is the host of its requests. A refused
save with a new slug stored that slug, and then redirected back to the form on the old host. The old
host named no site, so the browser went to the main site, and no page showed the message. Now the
site keeps its slug, and the form on the old host shows the message.

**Who must act.** The operator of an install with more than one site, when a site no longer answers
on its host. A site that got a new slug from a refused save keeps that slug. List the slug of each
site in a Rails console, and compare each slug with the host of its site:

```ruby
CamaleonCms::Site.order(:id).pluck(:id, :name, :slug)
```

The settings form of such a site is on the host that its slug names. Store the old slug there.

---

## The upload scan reads the content of a DTD

Camaleon scans each upload of a user who does not have the `media_unfiltered_upload` permission. A
visitor who sends a file through a contact form gets the same scan. The scan refuses a markup file
(SVG, XHTML, XML or XSL) that holds a script, an event handler or another unsafe construct.

A markup file can declare an entity in its DTD, such as `<!ENTITY x "...">`, and use it as `&x;`. A
browser replaces `&x;` with the value of the entity. Before, the scan did not read that value as
markup. So a file passed when its entity value held an element with an event handler, and a
character reference hid the name of the handler. Now the scan reads the file with each entity
replaced by its value.

A DTD can also declare a default for an attribute, such as `<!ATTLIST svg onload CDATA "...">`. A
browser then gives the `svg` element that `onload` handler. Before, the scan did not read the
default. Now it refuses a default for an attribute whose name starts with `on`, and a default with
a blocked URI scheme.

The XML parser of the scan cannot read each default. It keeps no default that does not fit the type
of its attribute, as in `<!ATTLIST svg onload NMTOKEN "alert(1)">`. It keeps only the first
declaration of an attribute. A browser uses the default in both cases. So the scan refuses a file
with such a declaration.

The scan also refuses a file that declares an attribute when the XML parser gives 100 reports of an
error. The parser gives no report after them.

The scan now also refuses these files:

- A file that declares an entity of another resource, with `SYSTEM` or `PUBLIC`.
- A file whose entities expand past the limit of the XML parser (an entity bomb), or refer to
  themselves. Before, the scan accepted such a file, and ImageMagick then read it for the thumbnail
  for a long time.

A file with harmless entities passes as before. An example is an SVG file of Adobe Illustrator,
which declares its namespaces as entities.

**Who must act.** The operator of a site where a role without `media_unfiltered_upload`, or a
visitor, can upload files. Camaleon does not scan a stored file again. List the stored media files
that the scan now refuses:

```bash
RAILS_ENV=production bundle exec rake camaleon_cms:security:scan_uploads
```

The task reads the media folders of each site and the private media folder. It also reads
the whole `public/contact_form` folder, where `cama_contact_form` stores the files of visitors
under the id of each site. Review each file that the task lists, and delete each file that you do not trust.

---

## An upload that is not well-formed XML is refused

The upload scan parses an SVG, XHTML, XML or XSL file as XML. Before, its parser repaired a file
with a fatal XML error, and the scan gave its verdict on the repaired document. A browser does not
read the repaired document. Now the scan refuses the file. As before, the scan runs
only for a user who does not have the `media_unfiltered_upload` permission, and for a visitor.

Examples of a fatal error are an element with no end tag, and text after the root element. An
entity that the file does not declare is one too in a file with no DOCTYPE, such as `&nbsp;` in an
SVG file. Chrome 158 shows an error for a file with one of these errors.

The parser of the scan has limits, and it reports a fatal error for a file past a limit. So the
scan also refuses an SVG file with 300 levels of `g` elements, and an SVG file with an attribute
value of 11 MB. Chrome 158 shows these two files with no error.

A file with an error that is not fatal passes as before. An example is a prefix with no namespace.
Another is `&nbsp;` in an SVG file with the public SVG 1.1 DOCTYPE and without `standalone="yes"`.
The parser does not load the DTD of that DOCTYPE, so it does not know which entities the DTD
declares. The scan of an HTML file does not change.

**Who must act.** A user whose upload is now refused. Correct the error in the file. For a file
past a limit of the parser, let an administrator upload it. This command names the error:

```bash
xmllint --noout file.svg
```

---

## An upload with a stylesheet instruction or an XSLT stylesheet is refused

The upload scan refuses the `link` and `style` elements in a markup file, because they load a
stylesheet. An `xml-stylesheet` processing instruction loads one too. Before, the scan accepted a
file with that instruction, and Chrome 158 loaded the CSS file that it names. Now the scan refuses
a markup file with an `xml-stylesheet` instruction.

The scan now also refuses an XML, XHTML, SVG or XSL file that declares the XSLT namespace,
`http://www.w3.org/1999/XSL/Transform`. An XSLT stylesheet is a program, and it can build the name
of an event handler when it runs. So a scan of the stylesheet file cannot find that handler.
Before, the scan refused a stylesheet with an `xsl:template` element, and it accepted a stylesheet
without one.

In a file with a public XHTML DOCTYPE, a browser reads a named reference such as `&sol;` in a
namespace declaration. So the scan also refuses a file whose namespace is the XSLT namespace when
`&colon;`, `&sol;` or `&period;` gives one of its characters.

As before, the scan runs only for a user who does not have the `media_unfiltered_upload`
permission, and for a visitor.

**Who must act.** The operator of a site where a role without `media_unfiltered_upload` uploads
XSLT stylesheets, or files with an `xml-stylesheet` instruction. Give that role the permission, or
let an administrator upload those files.

---

## The upload scan reads a named reference in a URI scheme

The upload scan refuses a link with a blocked URI scheme, such as `javascript:`. Before, the scan
did not read a named character reference as its character. A browser reads `&colon;` as a colon in
an HTML file, and in an XML file with a public XHTML DOCTYPE. So a file with
`href="javascript&colon;alert(1)"` passed the scan, and a click on that link ran the script.

Now the scan decodes the named references for the characters of a scheme before it looks for a
scheme. Examples are `&colon;`, `&Tab;`, `&NewLine;` and `&sol;`. The rule holds for an HTML file,
for a file in an XML format and for a file of another type. As before, the scan runs only for a
user who does not have the `media_unfiltered_upload` permission, and for a visitor.

A file in an XML format can declare its own entities, and one of them can hold a part of a scheme.
The scan now refuses such a file when it uses one of the names that the scan decodes and does not
declare it. It also refuses such a file when the XML parser gives 100 reports of an error, because
the parser gives no report after them. An example is a file with 100 references to `&nbsp;`, which
it does not declare.

**Who must act.** The operator of a site where a role without `media_unfiltered_upload`, or a
visitor, can upload files. List the stored files that the scan now refuses, with the task of the
section [The upload scan reads the content of a DTD](#the-upload-scan-reads-the-content-of-a-dtd).

---

## The upload scan reads an HTML file as a browser parses it

The upload scan parses an HTML file with an HTML 4 parser. A browser follows the HTML5 rules, and
the two do not build the same tree. Inside an `xmp`, `title`, `textarea` or `noscript` element, a
browser reads `<!--` as text. The parser of the scan read the start of a comment there. So an
element after the end tag was in the page of the browser, and in a comment for the scan. Such an
element passed with an event handler whose name the byte patterns of the scan do not list.

Now the scan also parses an HTML file with an HTML5 parser, and it applies its rules to both trees.
As before, the scan runs only for a user who does not have the `media_unfiltered_upload`
permission, and for a visitor.

The HTML5 parser has limits. So the scan now refuses an HTML file with more than 400 nested
elements, and one with more than 400 attributes on one element. It also refuses a UTF-16 file with
a byte sequence that is not valid. Nokogiri before 1.17 cannot read the content of a `noscript`
element as text, as a browser with scripting on does. With such a version, the scan also refuses an
HTML file with a `noscript` element. Use Nokogiri 1.19.7 or later, which CI tests.

Chrome 158 keeps most elements in a `select` element, and the HTML5 parser drops most elements there,
such as `xmp` and `img`. So the scan also refuses an HTML file with a `select` element. The scan
refuses a `form` element and each handler, so a `select` element in a file that passes has no use.

**Who must act.** The operator of a site where a role without `media_unfiltered_upload`, or a
visitor, can upload HTML files. List the stored files that the scan now refuses, with the task of
the section [The upload scan reads the content of a DTD](#the-upload-scan-reads-the-content-of-a-dtd).
For a file past a limit of the parser, let an administrator upload it.

---

## Notes for theme & plugin developers

### `public_media` / `private_media` / `is_public` now mean what they say

If your code reads `site.public_media`, `site.private_media`, or `media.is_public` directly, it
was receiving inverted answers on every install since 2018. If you compensated (swapped the
associations, negated the flag), **drop the compensation** — after the repair task runs, the
stored flag matches real visibility. If you read them uncompensated, your feature starts
returning the right rows.

### `cama_post_decorator_class` must name a post decorator

A post type's decorator class option is loaded as code, so a write that sets or changes it now has
to name a subclass of `CamaleonCms::PostDecorator`: any other value is refused at save with an
error naming the option, whoever writes it. A value already stored that fails the check (written
before this release, left behind by a removed plugin, or imported) is ignored instead: the posts
decorate with the default, a warning is logged once per request, and saving the post type's other
options keeps working. A decorator inheriting from `CamaleonCms::PostDecorator`, as
camaleon-ecommerce's does, is unaffected. `bundle exec rake camaleon_cms:security:scan_content`
lists the post types whose stored value is ignored.

### Hook handlers run once per dispatch

A handler registered for a hook now runs exactly once when the hook fires, and an error it raises
reaches the code that fired the hook; the dispatcher no longer rescues the failure, reloads the
plugin's helpers and runs the handler again, so a handler that fails after a side effect no longer
repeats it. The plugin's helper modules are included before its handlers run, so a handler one of
them defines is called even where the controller or view already has a method of that name.

A handler that none of the plugin's helper modules defines now raises `NoMethodError` when its hook
fires from a controller, as it always has in views and as it did on controllers through 2.9.2; 2.9.3
and 2.9.4 skipped it there silently. A hook that gates content, such as `filter_post` or
`post_can_visit`, therefore fails instead of serving what its missing handler would have held back.
If a plugin or theme manifest (`config.json`, `camaleon_plugin.json`) names a handler its helpers
do not define, define the method or remove the entry. camaleon-ecommerce's manifest names an
undefined `ecommerce_on_upgrade`, so its **Upgrade** button in the plugins list raises until that
entry goes; the plugin itself keeps working.

### Uploader behavior changes

- `search_new_key` (and therefore `add_file` without `same_name: true`) now treats a file present
  in storage as a name collision even when no cache row exists, so uploads are renamed rather
  than overwriting. Pass `same_name: true` where replacing in place is intended — unchanged from
  before.
- `objects(prefix)` returns an empty relation instead of `nil` for an unknown folder key; code
  that branched on `nil` should branch on `.empty?`.
- `clear_cache` purges both visibility collections for the site, not just the current mode's.

### Post template and layout values

A plugin or theme that submits its own post template or layout name must offer it through the
`post_get_list_templates` or `post_get_list_layouts` hook, or a non-admin's save is refused
([details](#post-templates-reserved-keys-and-restore)); a handler may add any shape Rails' `select`
renders, and on post type create it receives the post type under creation. Every other
`meta[...]`/`options[...]` field is still stored as submitted, as long as its key is an ASCII word.
`set_metas`/`set_options` now raise `CamaleonCms::Metas::InvalidContainer` for a container that is not
a Hash or request parameters (blank stays a no-op); `cama_t` honors `scope:`/`raise:` in its English
fallback again.

### `data_options` and `data_metas` are written once

A record's `data_options` and `data_metas` are written by the first save that completes and then read
`nil`, so a later save of the same instance no longer writes them again over options or metas set
since; a copy taken with `dup` after that save carries none of them. A save rolled back after writing
them (a later callback raising, an enclosing transaction rolled back) queues them again for the next
save of the instance; a record whose creation was rolled back also stores the metas set before that
save when it is saved again, and a record that already existed drops the metas that save wrote,
reading them again on demand, in the options hash or list it handed out too, and stores with its next
save a meta you built on it and had not saved yet. A `created_post_type` or `updated_post_type` handler that read the submitted
options from `args[:post_type].data_options` now gets `nil`: read the stored ones with `options` or
`get_option`.

A post type's `data_metas` are stored at creation rather than on its first update; its default options
fill in under the options set on the record before its first save and under the ones given. A
`_default` meta given in `data_metas`, the options row itself, merges with `data_options` instead of
replacing them, on every record, and a `cama_post_decorator_class` value in it is validated like one
given in `data_options`. A `data_options` or `data_metas` value that is not a Hash or request
parameters raises `CamaleonCms::Metas::InvalidContainer` before the row is written. The
`save_metas_options_skip` and `fix_save_metas_options_no_changed` methods of `CamaleonCms::Metas` are
removed: the concern's `after_create` and `before_update` write the queues through `save_metas_options`
with no hook in between, and no surveyed plugin or theme overrides either.

### `reload` and `dup` drop a record's memoized state

A record memoizes its `get_meta` and `get_option` reads, and the values plugins memoize through
`cama_fetch_cache`, for the request. `reload` now drops them once it has replaced the record's state,
so reads after it return what is stored, and it rebuilds the record's ability and a user's role; a
reload that fails leaves everything as it was. `cama_clear_cache` drops them on demand. A copy made
with `dup` starts with no memoized values, no record of the original's last queued write and its own
`data_options`/`data_metas`, so a rollback of the original's transaction no longer queues the
original's values on the copy. `Site#get_languages` follows the `languages_site` meta like any other
read. `CamaleonRecord#reset_ability` is removed: call `reload` where a spec or a plugin used it. The
`CamaleonCms::PostDefault.current_user` and `current_site` class attributes are removed too: they held
one value for every request of the process and hid the per-request user and site every other record
reads, so a post's own `can?` answered `false` outside a request; a post now reads `CurrentRequest`
like every record, and code that assigned them assigns `CurrentRequest.user`/`CurrentRequest.site`.

Two read forms change. A boolean written with `set_meta` reads back as the boolean; earlier releases
stored the text column's `t`/`f`, which every read returned as a String, so a `false` flag read as set
once loaded again. A row stored that way is read as the boolean and stored again as `true`/`false` on
its first read (a read where writes are prevented, on a replica for instance, leaves the row for a
later one), so nothing needs rewriting; a plugin that compared such a read to `'t'` or `'f'` compares
to the boolean now. The hashes inside a stored array now read by Symbol or String key, as a stored hash
always did.

### Options read by either key type on the instance that wrote them

- After `set_meta` writes a record's options as a plain Hash, request parameters or a JSON string,
  `options` on that same object returns an indifferent copy, so `options[:key]` and `get_option` find a
  String or a Symbol key alike, as a freshly loaded record already did, and a nested option is a hash, not
  an `ActionController::Parameters` object. The copy carries no default your hash may have. An option
  written on that object afterwards is stored beside the options you passed. A post type created with a
  `_default` meta in `data_metas` keeps the options that meta holds under its defaults, whichever key type
  names them. `get_meta` on that object returns that same indifferent copy, never the hash you passed, and
  the option writers store and return their own hash instead of writing into yours as 2.9.4 did; a change
  made to the hash `options` returns, or to a hash nested in it, without an option writer, no longer
  reaches it.
- Options that are nil, an empty string or absent read as empty options: `options` returns a new empty
  hash on each read instead of `nil` or `''`, `get_option` and the option writers no longer raise, and a
  change made to that empty hash without an option writer is neither read back nor stored. Code that
  branched on `options.nil?` should branch on `.empty?`.

### `get_meta` and `set_meta` read as a freshly loaded record

On the object that reads or writes a meta, 2.9.4 could return something a freshly loaded record would not:
the default an earlier read had passed, or the very object you gave `set_meta`. Every read on that object
now returns what a freshly loaded record reads.

- A read of a meta with no value — no row, or a stored null or empty string — returns the default passed to
  that call. Before, a record memoized the default of its first read of that meta, so later reads on the
  same object got that default, with any in-place change you made to it, and a meta stored as null read as
  nil whatever the default. `get_option` returns its default for an option stored as null, as it already
  did for an empty string, and `set_meta(key, nil)` or `set_meta(key, '')` reads back as the default.
- A value written with `set_meta` reads back as `set_meta` stores it: a Hash or request parameters as an
  indifferent hash (`[:key]` and `['key']` alike), a JSON string as the value it holds, a numeric or
  boolean String as the number or the boolean, and any other String as a plain String in UTF-8, so a view
  escapes an `html_safe` String you wrote. A one-letter `'t'` or `'f'`, a String or a Symbol, is stored as its JSON
  string (`"f"`) and reads back as that String, since a row holding the bare letter reads as the boolean an
  earlier release stored that way. A value of another class reads back as a reload reads the text it is stored as: a `BigDecimal`
  as a Float, and a `Time` or a `Date` as its String. Your own object is left as passed and never handed
  back by a read (`set_meta` still returns it), so a change made to it after the write is not read; code
  that compared a read to its own hash, or iterated its Symbol keys, on the writing object sees the stored
  form now, as it already did once the record was loaded again. Code that passes such a read to a String
  method, like a tracking number of digits to `gsub`, calls `.to_s` on it first, as a loaded record already
  required.
- A meta with a stored value is memoized on the object and handed back as that one value: a change made to
  it in place shows in later reads on that object, and in `options` for the `_default` row, but is not
  stored. Write changes with `set_meta` whether or not a row exists, as the option writers already do. A
  hash or list you read and write back stays the one the object reads, so a hash `options` returned, and a
  hash or list nested in it that a write leaves unchanged, keep reading the option writes made after it, as
  in 2.9.4; if that write is refused or fails, it reads what is
  stored again.
- A meta or option written or deleted directly inside a transaction that is rolled back no longer keeps its
  rolled-back value on the object that wrote it: its next read reads what is stored, and its next save no
  longer stores again a meta the rollback removed.
- `set_meta` raises `ActiveRecord::RecordInvalid` or `ActiveRecord::RecordNotSaved` when a validation or a
  callback you added to `CamaleonCms::Meta` refuses the row it updates or creates, as it raises when the
  database refuses it, instead of returning as if the value were stored and reading it back on the object
  that wrote it. A meta set on a record not saved yet is stored by the record's save, which fails when the
  meta is refused, as before.
- `set_settings` on a post type or a post writes every setting in one options write, through `set_options`,
  instead of one per setting, so it takes what `set_options` takes, a Hash or request parameters, and a
  setting a post type refuses leaves the others unwritten.
- `the_meta` and `the_option` return a meta or option stored as a number, a boolean or a hash as read, where
  they raised on a loaded record. A String still reads through the locale, and so does every item of an
  Array, as a String whatever it holds: `[1, true]` reads as `['1', 'true']`, as it did before.

### The post editor's draft save is asynchronous

`window.save_draft(callback)` (the save `App_post.save_draft_ajax` runs, without a wrapper on it) no
longer blocks the page: it returns at once and runs `callback(response)` when the save succeeds. Code
that reads the draft id, `#post_draft_id` or the Preview link right after the call must read them in the
callback.

A third argument, `on_failure`, runs when the save does not succeed:

- the server refuses it, with `error` messages in a 200 or the message in a `text/plain` 422 (shown
  as text);
- the request fails or has not returned after `App_post.save_timeout_ms` (30 seconds);
- the answer names no draft (`{}`, `null`, `{draft: {}}`) or refuses without a message, blank ones not
  counting (both count as a failed request);
- the save could not be sent (a change handler or a `$.ajax` wrapper threw);
- the save was aborted because a held submit went out (see below);
- the call was dropped: made or still queued after another page was loaded in place of the form, or
  queued behind an aborted save.

A failed request the caller asked for (not the timer's) shows an error, unless a submit is waiting on the
save or the save was aborted: the post save reports for itself then. Shown after another page was loaded in
place, the error (or a refusal) is prefixed with the post's title. A call made during a save waits for
it and reuses its draft id, and runs without the overlay unless it was Save Draft's or Preview's.
`App_post.submit_wait_ms` and `App_post.save_timeout_ms` are defaulted only when unset, so `0` is kept
(no hold, no timeout).

Four notes for code that wraps the save:

- A wrapper on `App_post.save_draft_ajax` sees the editor's own calls (the timer, Save Draft, Preview),
  once each. A call made through `window.save_draft` goes to the editor's function, not the wrapper, and
  each post form the editor is set up on, one loaded in place included, assigns both names again: a
  wrapper put on before that is gone.
- Save Draft's or Preview's call is known by its callback or its failure handler, however the wrapper
  passes it on, and by the call the wrapper makes at once through the function it wraps, unless that is an
  earlier Save Draft or Preview call, which is known by its own. Passed on later, or through
  `window.save_draft`, with a callback and a failure handler of its own, it is not known: its save runs
  without the overlay when it starts late, and the call counts as not passed on, so unless the save has
  returned by then it fails once `App_post.save_timeout_ms` passed, and its callback may still run
  afterwards. A save the wrapper makes of its own through `window.save_draft`, or after passing the call
  on, is a plugin's call. A Save Draft or Preview call the wrapper throws on before passing it on fails at
  once (the overlay comes down, Preview's window closes); one it has not passed on after
  `App_post.save_timeout_ms` fails then, and is dropped if it is passed on later.
- A wrapper on `App_post.save_draft`, the function the Save Draft link calls, runs on each click. Save
  Draft clicked on a post form loaded in place before the editor was set up on it reaches the previous
  form's function (through a wrapper on it, if any). That function waits under the overlay for the setup
  (five seconds at most, while the form is on the page), then calls `App_post.save_draft` again, so a
  wrapper put on again after each setup sees that click twice. When that second call throws or keeps the
  click, the overlay comes down.
- A wrapper on `$.ajax` must return the jqXHR, or the editor cannot abort the request: the held submit
  then goes out with the save still running, and a submit made afterwards waits another
  `App_post.submit_wait_ms`.

The form is compared by reading its own TinyMCE editors; a textarea behind an editor is written only when
a draft is sent (and by TinyMCE on blur and submit, as before), so content a plugin writes into it stays
as written until then. The `change` event that went with each write goes with it: it was triggered on
every editor's textarea at each comparison (every minute, and whenever the leave prompt ran), and is now
triggered only when a draft is sent, so code that follows an editor through its textarea's `change`
should listen to the editor itself. An editor elsewhere on the page is neither compared nor sent; one
whose textarea names the form with `form=` is compared and sent through that textarea, as TinyMCE last
wrote it.

Submitting the post while a save runs shows the loading overlay and holds the submit until the save
finishes, or for `App_post.submit_wait_ms` (15 seconds), after which the save is aborted and the submit
goes out. A refused save keeps the post on the form with the refusal shown; a failed request lets it go.
The held submit is stopped before validation and before listeners bound after the editor's own see it,
then dispatched again as the browser's own submit event (`form.requestSubmit` with the button that
submitted the form; jQuery's trigger in Safari before 16), so every listener, delegated or native, and the
form's default action run once, with the button's name, value and formaction. A listener bound on the
form before the editor is set up (at DOM ready) sees the submit both times.

### Admin custom-field saves store only the record's own fields

Every admin save of custom-field values (site, theme, post type, post, draft, category, tag, user, widget
assignment, nav menu item) now stores only the fields of the groups its form renders for the record being
saved. A slug registered on another record of the same kind — another post type, another site's settings,
theme or users, another widget — was permitted before and stored under the field id the request named; it
is dropped now, and a menu item accepts only the fields placed on its own menu. A permitted value is
stored under its slug's own field in those groups, whatever id the request names and whatever field of
the same slug another group holds (a post type's posts, a post's own or its categories' groups, a site
whose id equals the user's), so the value gate checks it as the field it is. The admin forms only submit
the fields they render, so nothing changes for them except the menu item's, whose values are stored again
(see below). A value already stored under such a slug is not migrated: the record's next custom-field
save removes it, as every such save has replaced the record's stored values with the ones submitted, and
until then only a theme asking that record for that slug reads it.

A plugin controller that confines its settings save with `cama_permitted_field_options('Plugin')` still
accepts the slugs every plugin registered. Pass the groups its settings form renders to keep the others
out, as the generator template now does:

```ruby
@plugin.set_field_values(cama_permitted_field_options('Plugin', field_groups: @plugin.get_field_groups))
```

The keyword takes the field-group relation the `custom_fields/render` partial received; the positional
class stays the intersect, so a mismatch permits nothing rather than too much. `set_field_values` takes a
field-group relation as an optional second argument and resolves each slug's field in it instead of the
record's `get_field_groups`; pass the groups the save permits where the two differ, as core's post type,
post, draft, user and widget assignment saves do (a post and its draft pass the post type's post groups,
not the per-post and category groups the editor also renders). Without it `set_field_values` resolves
slugs through the record's `get_field_groups`, as before, matching field rows only, never a group of
the same slug.

`cama_permitted_field_options` keeps the `values` of a slug sent as a list of scalars (`values[]`, what
the checkboxes field submits) and the `values` keyed by index. It refuses a save with a list that holds
a non-scalar ([details](#a-save-with-custom-field-values-in-an-unknown-shape-is-refused)). A plugin
that re-keyed a list of scalars by index before the `cama_permitted_field_options` call can remove
that step when it requires `camaleon_cms` 2.9.5 or later. On 2.9.2 to 2.9.4
`cama_permitted_field_options` drops a list of scalars.

`cama_permitted_field_options` no longer reports a group or a slug that it drops as an unpermitted
parameter. Before, with `config.action_controller.action_on_unpermitted_parameters = :raise`, a save
that posted a slug outside the scope of the permit raised `ActionController::UnpermittedParameters`.
The post editor posts such slugs, for the field groups of the post itself and of its categories. The
helper still reports an unknown key inside the entry of a field. `cama_custom_field_allowed_slugs`
gives the slugs that the helper keeps.

Custom fields placed on a nav menu through the settings form (the **NavMenu** placement) are stored again
when a menu item's configuration is saved, and an external item's options keyed by those slugs with them;
both were silently dropped since 2.9.2.

### Custom-field group numbers are validated

An author can add a repeatable field group to a post several times, for example a "Slide" group, one
time for each slide. The group number of a custom-field value is the index of the slide that the
value belongs to: 0 for the first slide.

A group number is now valid only in these cases:

- nil.
- An Integer from 0 to 2147483647.
- A String of 1 to 16 digits with such a number (`'5'`).

For any other group number, `set_field_value`, `set_field_values`, `update_field_value` and
`custom_field_values.create!` raise `ActiveRecord::RecordInvalid`. `update_field_value` still
accepts a negative Integer: it finds a stored value with that number down to -2147483648 (see
below). In the admin, the save shows the error in a flash message, and the record keeps its stored
values. The admin forms of Camaleon always send a valid number.

**Who must act:** check plugin or theme code that passes a group number to `set_field_value`,
`set_field_values` or `update_field_value`. Also check code that rescues an error of those methods.
Also check code that passes a group number to `get_field_value` or `get_field_values`.
`update_field_value` raised no error before: it updated group 0 for `false`, and group 1 for
`true`. It still returns false for a value that a validation refuses, and nil for each other error
in the lookup or the write.

| Group number | Before | Now |
| --- | --- | --- |
| A number above 2147483647 | `ActiveModel::RangeError` on PostgreSQL and on MySQL, where `update_field_value` found no value and returned nil. SQLite stored it up to 9223372036854775807, and `update_field_value` updated the value stored with that number | Invalid |
| A negative number | `set_field_values` stored it in group 0. `set_field_value` stored it as given, and `update_field_value` updated the value of that group | Invalid. `update_field_value` raises no error for a negative Integer, and still updates a stored value with that number down to -2147483648 |
| A String that is not digits only (`'abc'`, `'1abc'`, `' 5'`, `'2.5'`), or a Float | `'abc'` went to group 0, `'1abc'` to 1, `' 5'` to 5, `'2.5'` and 2.5 to 2. For `'abc'`, `set_field_value` deleted no stored value, and `update_field_value` updated no value | Invalid |
| A String of more than 16 digits | Read as its number. On Rails 8.1.4 with a 4-byte column (PostgreSQL, MySQL), `set_field_value` deleted the values of that number, but stored the new value under the number of its first 16 digits | Invalid |
| `''` in `set_field_value` or `update_field_value` | `set_field_value` stored it with no group number. `update_field_value` found no value and returned nil | Invalid. Pass nil for no group number |
| A list or a hash in an admin request | The value went to group 0 | Invalid |
| `true`, `false` or a file in an admin request | `NoMethodError` | Invalid |

`set_field_values` still reads an absent or empty group number as group 0.
`cama_permitted_field_options` now keeps a group number that is a list or a hash, with its content
removed, so the save fails.

**Reads.** With or without a loaded `custom_field_values` association, `get_field_value` and
`get_field_values` now read no value for an invalid group number. The exceptions are a negative
Integer down to -2147483648, which reads its group, and a list, which reads each of its groups
(below). For a group number that reads no value, `get_field_value` returns its default. Before,
without a loaded association, `false` read group 0, and `'1abc'` and `true` read group 1. There,
`' 5'` read 5, `'-1'` read -1, and `2.5` and `'2.5'` read 2. Before, a Float with no fraction
(`1.0`) read its group also with a loaded association.

With a loaded `custom_field_values` association, a String of digits (`'1'`) now reads its group, as
it does without one. Before, it read no value there.

A list now reads each group in the list, with or without a loaded association. Each number of
the list must be a valid number or a negative Integer down to -2147483648 (`[0, 1]`, `[-1, 0]`). A
list with any other group number reads no value.
Before, a list read its groups only when the association was not loaded, and it read `'1abc'` as
group 1. A Range (`0..2`) or a Set is not a list, and it now reads no value. Before, without a
loaded association, the readers read each group of a Range or a Set.

With a loaded `custom_field_values` association, a Symbol key (`:note`) now reads the values of its
slug, as it does without one. An Integer key (`5`) now reads the values of the slug `'5'` there. A
Date key now reads the values of the slug that the connection quotes for it (`'2020-01-01'`). A list
of keys (`['note', 'other']`) now reads the values of each key there, and a list in a list
(`[['note']]`) reads as the list. A Range key (`'a'..'c'`) now reads the values of each slug in the
Range there. Before, each of them read no value there.

`get_fields_grouped` now reads the values of a Symbol key too, and each group gives them under that
key (`[{ note: ['a'] }]`). Before, no group held the values of a Symbol key. An Integer key,
a Date key and a Range key read in the same way. The decorator
methods `the_fields_grouped` and `the_field_grouped` read through it, so they now give the values
of a Symbol key.

**Other changes of `set_field_value` and `set_field_values`**

- Both methods validate the group number also when they get no value to store: an empty list, or an
  entry with no values. Before, `set_field_value` with an empty list deleted the values of the
  group that `to_i` gave: `'1abc'` was group 1.
- Inside a transaction of your code, a failed call now rolls back to a savepoint. When your code
  rescues the error and commits, the old values stay. Before, they were lost.
- After a failed call, the record reads its stored values again. Before, it kept the unsaved values
  of the failed call, and its next save failed or stored some of them.
- After `set_field_value`, a loaded `custom_field_values` association no longer holds the values
  that the call deleted. Before, the record still read them.

**Stored values with a negative group number**

A value from an earlier release can hold a negative group number. Code can still update such a
value with a number down to -2147483648 while the number stays. Use `row.update(value: 'new')`, or
`update_field_value` with that number as an Integer. A copy of the value (`dup`) is validated as a
new value, so its `save` returns false. The master branch of `camaleon-post-clone` copies the
custom-field values of a post, so its clone of such a post raises `ActiveRecord::RecordInvalid`.

**Limits**

- `update_attribute`, `save(validate: false)`, `update_column`, `update_all` and `insert_all` skip
  the validation, as before. `update_attribute` and `save(validate: false)` now refuse a String that
  the type cannot cast.
- The group number has a 4-byte range also on SQLite and on a `bigint` column, which can hold a
  larger number. For a stored number n outside that range:
  - `where(group_number: n)` finds no row.
  - `get_field_value` and `get_field_values` read no value with n, also with a loaded
    `custom_field_values` association. Before, a loaded association read the value.
  - A write of n, or a serialization of the row (`Marshal.dump`, a cache write), can raise
    `ActiveModel::RangeError`.
  - On Rails 7.0 or earlier, each save of the row raises `ActiveModel::RangeError`.
- Rails 8.1 permits no savepoint while the connection pool has a transaction isolation level
  (`with_transaction_isolation_level`). A failed call that your code rescues inside its own
  transaction then loses the values that the call deleted.
- On PostgreSQL, more than 64 calls in one transaction can slow other sessions, because each call
  is a savepoint that writes. Split a long loop into shorter transactions.
- The transaction of the two methods is on the connection pool of `ActiveRecord::Base`, as before.
  It does not cover custom-field values on another pool.
- A callback of a custom-field value that raises `ActiveRecord::Rollback` is not a failed call, as
  before.
- `custom_field_values` must be a `has_many` association. On a model that defines it as a plain
  relation, the two methods now raise `NoMethodError`.

### `set_field_values` reads a plain Hash with String keys

`set_field_values` now reads a plain Hash payload by a String key or its Symbol twin alike. An
example is a `JSON.parse` result, or the sample in the comment of the method. Before, such a call
read no entry: it deleted every stored value of the record, stored nothing, and raised no error.
The admin saves of Camaleon pass a Hash with indifferent access, so they do not change.

A plain Hash with a String key and its Symbol twin at one level, such as `:note` and `'note'`, now
raises `ArgumentError`. The call raises before the delete, so the record keeps its stored values.

`set_field_value` now reads its args by a String key or its Symbol twin alike. Before, it ignored a
String key: `{ 'group_number' => 1 }` cleared and wrote group 0, and a String `field_id` for a slug
with no field raised `ArgumentError`. Args with a String key and its
Symbol twin raise `ArgumentError` before the delete.

**Who must act:** plugin or theme code that builds such a payload or such args. Give each key one type. Code
that converted its payload with `with_indifferent_access` before the call can keep the conversion.
It can drop the conversion only when the payload holds no String key and its Symbol twin.

### `Site.main_site` reads the main site again

`CamaleonCms::Site.main_site` kept one site object for the life of the process. After a new slug
of the main site, it returned the old slug until the process started again. A site whose slug has
no dot then built its URLs on the old domain of the main site.

Now `main_site` reads the main site again after a reload of the routes, and after the commit of a
site. After that commit, the routes also get the new slug of the main site as their default host.
It is still the site with the lowest id. A host app that redefines `main_site` with the same
memo, `@main_site`, gets the same refresh: Camaleon clears that memo.

The `main_site` of Camaleon reads the site for its memo with no query cache. So a request that read
the main site before the new slug gives the other threads no old row. The routes then get the
stored slug.

**Who must act:** a host app that redefines `main_site` with the memo `@main_site`. The method of
that host still reads through the query cache of a request, so the memo can keep an old row. Wrap
the read of that method in `CamaleonCms::Site.uncached { ... }`. Code that keeps the object that
`main_site` returned still holds the old values of that object.

### An XHR admin save that is refused gets a 422

The admin panel refuses a save in these cases:

- a custom-field value with unsafe or too large content, with an invalid group number, or with a
  slug that names no custom field
- a `cama_post_decorator_class` option that names no post decorator
- a meta or options container that is not a set of fields
- custom-field `values`, or a field entry, in a shape that the shared permit cannot read
  ([details](#a-save-with-custom-field-values-in-an-unknown-shape-is-refused))

Before, each refused save answered with a redirect
back and the message in a flash. A script that posted the save by XHR followed the redirect and got
the admin page. The nav menu item settings modal then closed as if the save had passed, and no page
showed the flash.

Now the answer depends on the request:

| Request | Answer |
| --- | --- |
| A submitted form | A redirect back, with the message in a flash. As before |
| An XHR with the `cama_ajax_request` param (`camaleon_admin_ajax`) | The same redirect and flash. The plugin shows the redirected page |
| Any other XHR | The message as text (`text/plain`) with a 422, and no flash |

The nav menu item settings modal shows the refusal and stays open. The draft save of the post editor
shows the refusal in its alert and keeps the post on the form, as it does for a refused meta or
option. Before, it showed "The draft could not be saved".

**Who must act:** plugin or theme code that posts an admin save by XHR, without `cama_ajax_request`,
and reads the answer. Read a `text/plain` 422 as the refusal, with the message in the body. A 422
of another type is an error page, for example of a CSRF failure.

### A save with custom-field `values` in an unknown shape is refused

`cama_permitted_field_options` keeps the `values` of a field in two shapes: a hash keyed by index
(`values[0]=a`) and a list of scalars (`values[]=a`). It does not keep a list that holds a
hash (`values[][attr]=a`) or a list (`values[][]=a`), or a non-empty scalar (`values=a`). It also
cannot read the entry of a field that is a non-empty scalar or a list (`field_options[0][colors]=a`).

Before, a save with such `values`, or with such an entry beside a valid entry, removed the stored
values of that field. The save reported success.

Now the helper raises `CamaleonCms::Admin::CustomFieldsConcern::UnusableFieldValues`. Each admin
controller answers that error as a refused save, with a message that names the field
([the answers](#an-xhr-admin-save-that-is-refused-gets-a-422)). The stored custom-field values of the
record stay. A post save, a draft save and the site settings save store nothing. Each other save
keeps the attributes, metas and options that it stored before the custom-field values.

An entry with no `values`, or with an empty `values`, still removes the stored values of its field.
The form sends such an entry for a checkboxes field with no option checked. A field entry that is
`nil` or `''`, beside a valid entry, also removes the stored values of its field. A host app that sets
`action_on_unpermitted_parameters` to `:raise` still gets `ActionController::UnpermittedParameters`
for each `values` that the helper does not keep, `nil` and `''` included. That error comes in place
of the refusal, and in place of the removal for a `values` of `nil` or `''`. The save removes no
stored value.

No form of Camaleon sends `values` in an unknown shape: the admin JavaScript renames `values[][attr]`
to `values[<index>][attr]`.

**Who must act:** a plugin form, a script or a client that posts such `values` or such an entry.
Send `field_options[<group index>][<slug>][values]` as a hash keyed by index or as a list of
scalars. A plugin controller that calls the helper and does not inherit
`CamaleonCms::AdminController` must rescue the error.

### `update_field_value` stores a value as `set_field_value` stores one value

`update_field_value` now stores a value in the form that `set_field_value` and `set_field_values`
give one value. It stores one row: an Array is one JSON value, where `set_field_value` stores one
row per item of an Array.

| Value | Stored before | Stored now |
| --- | --- | --- |
| A Hash, for example `{ a: 1 }` | Its Ruby inspect String, `{a: 1}` (`{:a=>1}` before Ruby 3.4) | JSON, `{"a":1}` |
| An Array, for example `[1, "x"]` | `[1, "x"]` | JSON, `[1,"x"]` |
| `ActionController::Parameters` | The inspect String of its Hash | JSON |
| `true` or `false` | `"t"` or `"f"` | `"true"` or `"false"` |
| A String or an Integer | The value | The value, as before |

Before, `the_json_field` raised `JSON::ParserError` for a Hash that `update_field_value` stored.
A custom-field read returns the String that the column holds, so a boolean now reads as `"true"`
or `"false"`.

A record whose custom-field values are loaded now reads the new value after `update_field_value`.
Before, it read the old value until a reload.

**Who must act:** plugin or theme code that passes one of these values to `update_field_value` and
reads the stored String:

- A boolean, with a read that the code compares to `"t"` or `"f"`. Compare the read to `"true"` or
  `"false"`, as for a value that `set_field_value` stored.
- A Hash, an Array or `ActionController::Parameters`, with a read that the code parses as a Ruby
  inspect String. Parse the read with `JSON.parse`.

Values stored before the upgrade do not change. Code that reads such a value must also read the old
form.

### `set_field_value` stores the items of an Array in order

`set_field_value` and `save_field_value` now give each item of an Array its own order, from the
order of the call upward: `order`, `order + 1`, and so on. The reads then give the items in the
order of the Array, as for a list that an admin form saves. Before, each item got the same order,
and PostgreSQL and MySQL could read the items in any order. One value keeps the order of the call.

**Who must act:** plugin or theme code that does one of these:

- It appends an Array with `clear: false`. To read the new items after the stored items, give an
  order after the last stored order.
- It reads a list that it stored before the upgrade. Such a list keeps the orders that it has. Save
  the list again from its source to store it in order. Do not save the values that a read of the
  stored list gives: that read can give the items in any order.

### Parameters in a Hash or an Array are stored as JSON objects

A Hash or an Array that holds `ActionController::Parameters`, at any depth, now stores each
Parameters object as a JSON object. Before, the JSON held the inspect String of the Hash of the
object, for example `{"shirt":"{\"color\" => \"red\"}"}` in place of `{"shirt":{"color":"red"}}`.
This applies to every meta, option and custom-field writer, for example `set_meta`, `set_metas`,
`set_options`, `save_field_value` and `update_field_value`. A read that parses such a value now finds a Hash where it found a String.

Values stored before the upgrade do not change.

### A GET request shows the values of the record in the custom-field form

Before, the custom-fields partial of an admin form showed the `field_options` values of a GET request
too. So a link could put values into the form of the admin who opened it. Now a GET request shows the
values of the record. A request that is not a GET, for example a failed save, shows the submitted
values as before. The `cama_form_field_values` helper gives these values to the partial.

The image preview now sets its URL as the `href` of its link and the `src` of its image. A stored URL
gives the same preview as before, unless the old preview read it as HTML and changed it. For
example, the old preview could change a URL with a double quote, `/>` or a character reference such
as `&amp;`. A new URL now replaces the preview of the old one. Before, each new URL added one more
preview.

**Who must act:** plugin or theme code that links to an admin form with `field_options` values in the
query, to fill the form. Store the values on the record first, then link to its form. For the form of
a new record, create the record with the values first, for example as a draft post. Then link to its
edit form.

### A repeatable field group keeps its group numbers in the editor

An admin can add a repeatable field group to a record several times. Each copy is an instance, and
its values have the group number of the instance. Before, the custom-field editor gave each instance
the number of its position. A checkbox, a checkboxes field or a radio field with no choice stores no
value. So an instance with only such fields left a gap, and the next save moved the values of the
later instances to lower group numbers.

Now the editor keeps the group number of each instance. A new instance gets the highest number of
the group plus 1. A delete of an instance keeps the numbers of the other instances. Only a drag
changes the numbers, in the new order of the instances. The upgrade changes no stored value.

A group that stores a group number below 0, from an earlier release, is the exception. The save
refuses such a number, so the editor numbers the instances of that group from 0 by their position.
The next save stores these numbers.

**Who must act:** nobody, in most cases. Check these cases:

- A theme reads one instance with `get_field_values(key, number)` and expects the later instances to
  move to lower numbers after a delete. Read all instances with `get_fields_grouped` or
  `the_fields_grouped` instead. These give all instances, in ascending order of the group number.
- A plugin renders its own copy of the custom-fields partial. Pass the numbers of
  `cama_form_field_group_numbers` as the sixth argument of `build_custom_field_group`. Without them,
  the editor numbers the instances by their position when the form renders, as before. So a save
  can still move the values of an instance to a lower group number.
- Code stores values with `set_field_value` and an `order`, and reads them with `get_fields_grouped`
  or `the_fields_grouped`. These now give the groups in ascending order of the group number. Before,
  a group whose values had a higher order could come after a group with a higher group number.

### The admin JavaScript shows a value as text

The tag editor of the post form now shows a tag name as text. Before, it read the name as HTML, so a
name with markup added an element to the form. The permalink line of the post form now shows the slug
as text too. The media manager shows the `folder` param and the `dimension` param of its page as text.
The media manager also shows the name and the URL of a file as text. The Featured Image panel of the
post form shows the name of a picked file as text.

The Preview link and the View link of the permalink line now hold the slug in its percent-encoded
form. A slug with `?` or `#` no longer ends the path of such a link.

The CORS message of the image editor (`msg.cors_error`) now gets an empty element for its
`%{url_img}` placeholder. The media manager then sets the URL of the image as the text of that
element. A translation of this message must keep the placeholder in the text of the message, not in
an attribute such as `href`.

The Upload Image link of the Featured Image panel now holds the image options of the post type as
`data-` attributes. Its handler reads them from there. Copy the new link into a view that overrides
`camaleon_cms/admin/posts/_sidebar.html.erb`.

The form of a custom field group now shows the help of a placement as text. The `data-help`
attribute of a placement option now holds the name of a post type or of a post with one escape.

The list of the media manager now writes the JSON data of each file with the HTML escape. Copy the
new line into a view that overrides `camaleon_cms/admin/media/_render_file_item.html.erb`.

The `I18n` function of the admin JavaScript now puts each value of its third argument into the
translation as text. A pattern such as `$&` in a value stays as it is. The function now replaces
each occurrence of a placeholder. Before, it replaced only the first.

**Who must act:** plugin or theme code that calls `tagEditor`. Give each tag name to the editor as
text, and compare a name from the editor as text.

- The editor reads each name that it gets as text, not as HTML. Examples are its input,
  `initialTags`, `addTag` and the return value of `beforeTagSave`.
- The `beforeTagDelete` callback, the `old_tag` argument of `beforeTagSave` and the `removeTag`
  method use the text of a name, not its HTML form. For the tag `a&b`, the text is `a&b` and the
  HTML form is `a&amp;b`.

### The custom field group pages check the `custom_fields` permission

Before, the custom fields controller checked the `custom_fields` permission only for the create,
the update and the delete of a field group. A signed-in user with no such permission could change
the order of the field groups. That user could also read each group in the list and in the form.
Now each action of the controller checks the permission, except the `list` action. The `list`
action gives the fields of a post, or of a new post of a post type. It checks the right of the user
on that post or post type.

The Settings menu now shows its Custom Fields item only to a role with the `custom_fields`
permission. Before, each role with the `settings` permission got the item.

**Who must act:** a site whose role opens the custom field group pages with no `custom_fields`
permission. Give that role the permission. Without it, each of these pages redirects to the
dashboard.

### A short owner name resolves to the Camaleon class

A meta row, a field group and a custom-field value store the short name of their owner class in
`object_class`, such as `Post`. Before, Rails read this name as a top-level class
first. In a host app with its own `Post` model, the `owner` of a meta of a Camaleon post was then
a record of the host. Now `owner` tries the Camaleon class first: the configured user class for
`User`, the `CamaleonCms::Widget` classes for `Main`, `Sidebar` and `Assigned`, else the
`CamaleonCms` model of that name. Before, the `owner` of a widget meta raised `NameError`. A
name with `::`, and a short name with no `CamaleonCms` model, such as `Ability`, resolve as
before. A field group can also store a placement name, such as `PostType_Post`. This name also
resolves as before.

The save of a custom-field value now touches the record that `owner` gives, and runs its
`after_touch` callbacks. Before, the save touched only a record of the `CamaleonCms` model of that
name. The save of a value of a widget, of a plugin model or of a host model touched no record of
that model.

**Who must act:** a host app with a model that is not a Camaleon model, has the short name of a
Camaleon model, and stores Camaleon metas or custom fields under that name. The `owner` of these
rows is now the Camaleon record of the same id. Read the rows of that model through its own
association, not through `owner`.

Also check each `after_touch` callback of a plugin or host model with custom-field values. The
callback now runs after each save of a value whose `owner` is a record of that model.

Each subclass of `CamaleonRecord` gets this lookup, also a plugin model. In a plugin model, a
polymorphic association to a top-level host model with the short name of a Camaleon model now
gives the Camaleon record. An example is a host `User` that is not the configured user class. To
keep the host record, define this method in the plugin model:

```ruby
def self.polymorphic_class_for(name)
  name.safe_constantize || super
end
```

The method tries the top-level class first, so a name with a top-level class, such as `User`,
gives the host record. A name with no top-level class, such as `Main`, resolves through the
Camaleon lookup.

### A shortcode output shows as written

`do_shortcode` and `render_shortcode` now replace each shortcode at its place, from left to right.
Before, they gave each output to `String#sub` as the replacement text, and `sub` read a backslash
sequence in it. `\\` showed one backslash, `\'` the text after the shortcode and `\0` the shortcode
itself. A group name, as in `\k<x>`, raised an `IndexError`. Now each output shows as written.

The search for the next shortcode now starts after the last output. Before, the text of a later
shortcode in an earlier output was replaced there, and the later shortcode stayed as text. So two
custom field values could join into one tag through the `data` shortcode. A closing tag, such as
`[/title]`, before its shortcode or in an earlier output is now text. Before, it raised
`NoMethodError`, and the page gave a server error.

A shortcode inside an enclosing shortcode now has a closing tag only before the closing tag of that
shortcode. A later closing tag does not close the inner shortcode. Before, the inner shortcode took in
the text up to that tag.

A shortcode with no closing tag now gets no inner text: `args[:shortcode_content]` is `nil` for it.
Before, it read the inner text of an earlier enclosing shortcode of the same `do_shortcode` call.

These do not change:

- An enclosing shortcode gets its inner text as written in `args[:shortcode_content]`. The
  shortcodes of that text are then replaced in its output.
- A callback that returns a Hash shows the value of the shortcode text in it, or nothing. The
  `grid_editor` shortcode of `camaleon_editor` returns such a Hash.
- A callback that returns something other than a String or a Hash raises a `TypeError`.

**Action:** a shortcode that writes two backslashes to show one must now write one.

### `cama_replace_codes` shows each value as written

`String#cama_replace_codes` now replaces all codes in one pass, and it shows each value as written.
Before, it gave each value to `String#gsub` as the replacement text. So `\\` in a value showed one
backslash, and `\'` the text after the code. A value that held a later code, such as `[c2]`, got
the value of that code. The `cama_contact_form` plugin gives the method the values that a visitor
sends.

A text with invalid bytes still gets its codes replaced. The method matches such a text by its
bytes. So in an encoding such as Shift_JIS, it also replaces a code whose `[` is the second byte of a
character.

**Action:** code that puts a code into a value, to have it replaced, must replace it in a second
call.

### A menu item name shows as written

`draw_menu` now puts the rendered menu items into the menu container with no replacement. Before,
`String#sub` read a backslash sequence of an item name: `\0` showed the placeholder `{__}`, and `\k`
with a group name raised an `IndexError`. A `{__}` in the `container_prepend` or `container_append`
option is now text.

### A theme is the current theme in its `on_active` hook

The install of a theme runs the `on_active` hook of that theme. While that hook runs,
`current_theme` is now the theme that is installed. Before, an install in the admin panel left the
old theme as the current theme. So a hook that the handler fired went to the old theme. An example
is `plugin_ecommerce_after_install`, which `plugin_install('ecommerce')` fires. `theme_asset_path`,
`theme_view` and `theme_layout` with no theme name gave the paths of the old theme.

Check these points in a theme:

- A handler of the theme now runs for a hook that its `on_active` handler fires. If the `on_active`
  handler also calls that handler directly, the handler runs two times. Remove the direct call, or
  make the handler safe for a second run.
- Code in the `on_active` handler that read the old theme from `current_theme` now reads the new
  theme. Read the old theme in its `on_inactive` handler.
- A handler that uses the theme record of its argument needs no change.

In a request with a theme preview (`ccc_theme_preview`), each of the two hooks also gets its own
theme. The preview theme is the current theme again after each hook.

### A site create gives its hooks to the theme of the site

The create of a site installs the default plugins and then the theme of the site. This holds for
the installer, for a site create in the admin panel and for a call of `site_after_install`. Four
things change:

- **The theme of the site gets the hooks of the plugin installs**, such as `plugin_after_install`.
  The site now has its theme before the plugins are installed. Before, the installer sent those
  hooks to the default theme (`default_template`) when the operator selected another theme. A
  handler of your theme for such a hook runs before its `on_active` handler. An error in it stops
  the install, and the request fails. The site is saved before its install, so it stays, but the
  rest of its install does not run.
- **The create runs no `on_inactive` hook.** Before, it ran the `on_inactive` hook of the theme of
  the site, or of the default theme, before `on_active`. If your `on_active` handler needs a reset,
  do the reset in that handler. A theme switch in the admin panel still runs `on_inactive`, and so
  does an install of the current theme.
- **The site gets one theme record.** Before, the installer also made a record for the default
  theme. The record now has the name of the theme config, not the slug of the theme.
- **The request gets its site back after an error.** Code that rescues an error of the create now
  has the site of the request as the current site. Before, the new site stayed the current site.

In a request with a theme preview (`ccc_theme_preview`), these hooks also go to the theme of the
new site. The preview theme is the current theme again after the create.

`site_after_install` no longer calls `site_install_theme`. Code that replaces `site_install_theme`
does not run for a site create.

### An install refuses a theme that is not installed

`site_install_theme` and `site_after_install` now raise `ArgumentError` for a theme key that no
installed theme has. They raise before their first write, so the site keeps its theme. Before, the
install stored the key, and the frontend of the site failed. When the site had no theme record for
the key, the install also raised `NoMethodError`.

The theme page of the admin panel shows an error for such a key. The installer shows its form again
with an error, and it creates no site. If your code passes a key from a request, check the key with
`PluginRoutes.theme_info`, or rescue `ArgumentError`.

A site create in the admin panel installs the default theme of `config/system.json`
(`default_template`), and so does an installer request with no theme. When that theme is not
installed, the form now shows again with an error, and the create makes no site. Before, the create made
a site with a theme that had no config. If your code saves a site and then calls
`site_after_install`, check the theme before the save.

### A theme switch that fails rolls back

`site_install_theme` now runs the uninstall of the old theme and the install of the new theme in
one transaction. When a step raises, the site keeps its old theme, and no row that the hooks wrote
stays. An example is an `on_active` handler that adds a `select_eval` field for a role without the
`select_eval` permission. Before, the site kept the key of the new theme, and the new theme stayed
half installed. The front page then could fail.

The caller still gets the error, and the request keeps its old current theme. A hook that raises
`ActiveRecord::Rollback` outside a `transaction` block of its own also rolls the switch back. The
caller then gets `ActiveRecord::ActiveRecordError`. A `before_commit` callback that raises
`ActiveRecord::Rollback` at the commit of the switch gives the same error. A theme switch that fails
the route trial now rolls back too. Its flash says that Camaleon did not save the change.

The draw after the commit of the switch runs a trial again, and that trial can fail too.
The theme then stays switched ([details](#a-reload-of-the-routes-draws-them-on-trial-first)).

A commit callback that raises after the commit of the switch also leaves the theme switched. The
caller gets the error, and the request keeps the new current theme.

A theme switch holds the lock of the route reload for its whole time. First it waits until the
requests that run are done, for 10 seconds at most. When requests still run after that time, it
starts, and it writes a warning to the log:
`Camaleon CMS: a theme switch starts while N requests still run`. A request of the same process
that starts during the switch waits until the switch is done, with no time limit. So a hook of the
switch must not wait for a request to the same process. A reload of the routes by another request
waits for the switch for 10 seconds at most.

A request for a second theme switch can start in the same process during the first switch. That
request waits until the first switch is done, and then it runs its own switch.

Code of the same process can also call `site_install_theme` while another switch holds the lock.
The request of that code started before the first switch asked for the lock, or the code runs
outside a request. Such a second switch never runs with no lock. It waits for the first switch, for
30 seconds at most. Then `site_install_theme` raises `CamaleonCms::RouteReloadLock::WaitTimeout`
before its first write, and the admin panel shows an error. Code that calls `site_install_theme`
can rescue that error and try again.

After its wait, the second switch reads the theme of the site again. So it runs the `on_inactive`
hook of the theme that the first switch stored.

The wait for the requests and the wait for a thread that holds the lock have a time each. So a
reload of the routes can wait for 20 seconds, and a second theme switch for 40 seconds. With
`config.active_support.isolation_level = :fiber`, the lock counts each fiber, not each thread.

Check these points in a theme or a plugin:

- The rollback undoes only rows of the database. A file that a hook writes or a mail that it sends
  stays.
- The commit callbacks of the rows that a hook writes now run after the last hook, at the commit of
  the switch. In a transaction of your code, they run at the commit of that transaction. A job that
  a hook starts can run before that commit, and it then does not find the rows.
- A hook that undoes its own work with `ActiveRecord::Rollback` now runs in the transaction of the
  switch. Open its `transaction` block with `requires_new: true`, or the rollback undoes nothing.
- On MySQL, a DDL statement in a hook, such as `create_table`, commits the transaction at once. A
  switch that fails after that statement keeps every row that it wrote, also the rows after the
  statement. The statement also commits a transaction of your code, so a later rollback undoes none
  of the writes of that transaction. In a transaction of your code, the savepoint of the switch is
  then gone. So the end of the switch raises an error of the database, also when no hook raises. A
  switch whose hook raises then gives that error, not the error of the hook.
- On PostgreSQL, a statement that fails stops the transaction of the switch. A hook that rescues the
  error of a statement, for example `ActiveRecord::RecordNotUnique`, and raises no other error, now
  fails the switch with `ActiveRecord::StatementInvalid`. Open a `transaction` block with
  `requires_new: true` around the statement that can fail, and rescue the error outside that block.
  Or check the row before the write.
- Rails 8.1 permits no savepoint while the connection pool has a transaction isolation level
  (`with_transaction_isolation_level`). A switch inside a transaction of your code then raises
  `ActiveRecord::TransactionIsolationError`, and so does a `requires_new` block of a hook.
- The transaction of the switch is on the connection pool of `ActiveRecord::Base`. It does not cover
  a host that puts the Camaleon models on another pool.
- After the rollback, a record that a hook created through an association, such as
  `current_site.post_types`, stays in that association. The database has no row for it, and a later
  save of the site can store it again. Camaleon resets the `themes` and the `plugins` of the current
  site. If your code rescues the error and saves a record with another such association, reset that
  association first.
- On PostgreSQL, a transaction of your code under REPEATABLE READ can hold rows from before a switch
  of another request. A switch in that transaction then raises `ActiveRecord::SerializationFailure`
  at its first write to a row that the other switch changed, and it rolls back. The `on_inactive`
  hook of the old theme ran before that write. Run your transaction again.

### The text editors keep the content of a media element

`cama_get_tinymce_settings` now sets `media_filter_html: false`. The media plugin of TinyMCE thus no
longer changes the content of a `video`, `audio`, `iframe` or `object` element. Before, it removed
the `script`, `noscript` and `svg` tags and the `on*` attributes there, and wrote `style` values and
tag names again. A resize of the element, or an OK in the media dialog, still writes the content
again, as before.

The editor shows a placeholder for a media element and runs no script of its content in its
document. The Preview command of the editor now runs these scripts and `on*` attributes, in a
frame with `sandbox="allow-scripts"`. On Internet Explorer and the legacy Edge, that frame has no
sandbox. The plugin shows no placeholder, and runs no filter, for a media element inside
an element with a `data-ephox-embed-iri` attribute. The setting thus does not change such an element.

A page that wants the old behavior gives `media_filter_html: true` to `cama_get_tinymce_settings`.
The function merges the settings of a page over its defaults, so the page keeps its value.

The post editor and the custom field editors call `cama_get_tinymce_settings` in the JavaScript of
Camaleon. To turn the filter on for them, a theme or a plugin adds a handler that changes the
defaults:

```js
tinymce_global_settings["settings"].push(function (settings, def) {
  def.media_filter_html = true;
});
```

### A paste loses its event handlers and scripts

The text editors give all attributes to some elements, such as `div`, `p`, `span` and `a`. Before,
a paste thus kept their `on*` attributes. A page can put any markup on the clipboard, and a browser
copies the `on*` attributes of a selection. A pasted handler then ran in the editor, with the rights
of the user, when the mouse moved over the pasted text. An admin save also stored it.

Now each paste loses each `on*` attribute, each `script` element, each comment, CDATA section and
processing instruction, and each attribute whose name starts with `data-mce-`. It also loses each
`srcdoc` attribute. It loses each URL attribute, such as `href`, `src` or `action`, that holds a
`javascript:`, `vbscript:` or `mhtml:` URL. It also loses each `to`, `from`, `by` or `values`
attribute with such a URL, because an SVG animation puts that URL into a link. An SVG `use`
element loses a `data:` URL in its `href`, and an SVG animation loses one in these four
attributes.

A paste also loses an `iframe`, a `style` or another raw text element whose text holds `<`. A
browser can read that text as markup. A paste also loses each `base` element, and each `meta`
element with a refresh. A `base` element changes the host of the relative URLs of the page, and a
refresh sends the visitor to another page. Content that an author writes in the editor or in its
source view does not change.

These rules also apply to the content of a `video`, `audio` or `object` element in the paste, and
to a paste from the same editor. A drop of dragged markup is a paste too.

The filter is in the `setup` of `cama_get_tinymce_settings`. A page that gives its own `setup`
replaces it, and its editor does not get the filter. A page that sets `paste_filter_drop` to `false`
gets no filter for a drop.

The `paste_preprocess` setting of a page runs before the filter. A `PastePreProcess` listener that
a page adds after the start of the editor runs after the filter. The filter writes a paste again
when it removes something, or when the paste has a `video`, `audio` or `object` element. Such a
listener then gets the markup as the TinyMCE serializer writes it, for example with quotes around
each attribute value.

### A text editor asks before a paste with code

The section above lists what a paste loses. Before the editor removes an item that can run code or
hide markup, it now asks the author. These are items:

- An `on*` attribute, a script URL and a `srcdoc` attribute.
- A `script` element, a `base` element and a `meta` refresh.
- A comment, a CDATA section and a processing instruction.
- A raw text element whose text holds `<`.
- A `data:` URL of an SVG `use` element or of an SVG animation attribute.
- A helper element of an editor, with a `data-mce-bogus` attribute, that holds one of these items.

The editor then inserts nothing and opens a dialog box. The dialog box shows each item as text, for
example `<div onclick="track()">`. A comment and a `script` element show their whole text. The
dialog box has these buttons:

- **Paste without them** pastes without the items, as the section above says. It is the default
  button, and the Enter key chooses it. When nothing stays of the paste, the editor inserts nothing,
  and a selected text stays.
- **Keep them** inserts the markup of the paste event. The paste filter of Camaleon and the later
  paste filters of TinyMCE do not change it. Only a trusted role gets this button, and the editor
  of that role keeps the markup
  ([next section](#the-text-editor-of-a-trusted-role-keeps-all-markup)). That editor reads the
  markup as a browser reads it
  ([below](#the-text-editor-of-a-trusted-role-reads-markup-as-a-browser)).
- **Cancel** pastes nothing. The Escape key and the close button do the same.

A paste with no item opens no dialog box. For a role with no keep button, a paste opens no dialog
box either when the filter changes nothing that the editor inserts. For example, the editor removes
the `onerror` attribute of a pasted `img` element itself. With an attribute of an editor in the
paste, such as `data-mce-selected`, that role can still get the dialog box. The filter removes an
attribute with a `data-mce-` name, and the editor keeps it at the insert.

After **Keep them**, Camaleon does not judge the paste. The list tells the author what the filter
found, and it is no guarantee of what runs. For example, the document of a `data:` URL can hold
handlers, and the dialog box shows only the URL. Before you keep a paste from a page that you do not
trust, read the list.

Two steps run before the dialog box, so they also apply to a kept paste:

- The editor keeps only the first of two attributes with one name
  ([below](#a-text-editor-keeps-the-first-of-two-attributes-with-one-name)).
- TinyMCE filters a paste that it reads as content of Microsoft Word, for example a paste with a
  `class` attribute that starts with `Mso`. That filter removes each item, so such a paste opens
  no dialog box.

The dialog box shows each value as a browser reads it, also for a character reference with no
`;`, such as `&#97lert(1)`. A kept paste holds the same value
([below](#a-text-editor-reads-a-character-reference-as-a-browser-reads-it)).

A kept paste holds each `style` attribute of the copied markup. Chrome adds such attributes to
copied markup. In Chrome, TinyMCE removes them from each other paste of markup from another page.
A kept paste from Chrome also holds the `meta` element with the charset that Chrome puts before
copied markup.

**Who gets the keep button.** The button follows the save scan
([permissions](security/permissions.md#the-remedy-rule-reject-dont-transform)):

- An administrator gets it in each text editor.
- A role with `post_content_unfiltered_html` for the post type gets it in the content of a post,
  and in the `editor` custom fields of that post.
- A role with `settings` or `custom_fields` gets it in the `editor` custom fields of each other
  record, such as a category. A role with `theme_settings` gets it in those of the theme.

**For plugin and theme developers.**

- An editor with the settings of `cama_get_tinymce_settings` gets the dialog box. On your page, only
  an administrator gets the keep button.
- If your plugin stores markup that can run from a role that is no administrator, you can give that
  role the keep button. For that, add `data-cama-paste-keep="true"` to the field or to an element
  around it. Add it only when your save stores such markup from that role.
- In an admin view of a record, `<%= cama_paste_keep_attribute(record) %>` in a start tag writes
  that attribute. It does so only when the save scan trusts the user for the markup of that
  record.
- If your host app has its own copy of the admin layout, add `paste_keep` to
  `tinymce_global_settings` in it. Copy the value from the layout of Camaleon. Without it, an
  administrator gets no keep button in a field that the page does not mark.
- `mceInsertClipboardContent` returns before the insert when the dialog box opens. A script that
  reads the content directly after the command then reads the content before the paste.
- `mceInsertClipboardContent` can take a `content` and a `text` value in one call. When the dialog
  box opens for the `content` value, the editor does not insert the `text` value.
- After the default choice, Camaleon pastes the filtered markup with that command. A
  `paste_preprocess` filter thus runs two times for such a paste, and Camaleon does not use its
  second result. A `PastePreProcess` listener that you add after the start of the editor reads
  the filtered markup. It also reads the first paste event, which waits for the dialog box. So it
  runs also for a paste that the author then cancels or keeps, and two times for a paste of the
  default choice.
- After **Keep them**, Camaleon inserts the markup of the paste event with `insertContent`. A
  change that a `paste_preprocess` filter, a `PastePreProcess` listener or a `paste_postprocess`
  filter makes does not reach a kept paste. A plugin that removes something from each paste does
  not remove it from a kept paste.
- While the dialog box is open, the editor inserts no other paste.
- A paste filter that runs before the listener of Camaleon, such as a `paste_preprocess` filter,
  can cancel a paste with `preventDefault`. The editor then inserts nothing and opens no dialog box.

### The text editor of a trusted role keeps all markup

TinyMCE removes from the content what its rules do not permit, and it does so at each save. So the
editor removed markup that an administrator wrote in the source view, or kept in a paste. Examples
are the `onerror` attribute of an `img` element and a `script` element outside a media element.
Other examples are a `javascript:` URL in a link, a `style` element and an `svg` element.

The editor of a trusted role now keeps each element, each attribute and each script URL. A trusted
role is a role that gets the keep button of the section above, in the same fields. The editor of
another role keeps the rules of TinyMCE. For example, it removes the `onerror` attribute and the
`script` element when such a role saves content, as before. A `javascript:` URL stays in each
editor ([below](#the-text-editors-remove-no-url-value)), and the save scan refuses it from such
a role.

What you must know:

- A handler that needs no action of the user now runs in the editor of a trusted role. An example
  is `onerror` of an image that does not load. It runs each time such a role opens the content,
  with the session of that role.
- The other rules of TinyMCE stay. For example, a `b` element becomes a `strong` element, and
  the editor writes each attribute name in lower case.
- A page can give the `valid_elements`, `invalid_elements` or `valid_children` setting. The
  editor of a trusted role keeps each element in its place, so those settings remove or move
  no element there. The editor of another role applies those settings as before. In the editor
  of a trusted role, TinyMCE still applies these rules:
  - A rule of the page with a required attribute, such as `img[!src]`, removes an element that
    does not have that attribute.
  - A rule of the page such as `strong![class]` removes an element that has no attribute.
  - TinyMCE gives the `span` element a rule that needs a `data-mce-type` attribute, when the
    settings of the page have no rule for it. That applies to `span` in `invalid_elements`. It
    also applies to a `valid_elements` list with no `span` rule, when the page gives an
    `extended_valid_elements` value with no `span` rule too.
- TinyMCE removes an element of some kinds when it has no content, for example a `strong`, `sub`
  or `table` element. The editor of a trusted role keeps such an element when it has an
  attribute, for example `<strong class="caret"></strong>`. It still removes such an element
  with no attribute. An attribute that the editor does not write at a save does not count, for
  example a `data-mce-kept-tag` attribute. For this rule, Camaleon wraps
  `tinymce.html.Node.prototype.isEmpty` on a page with such an editor. The wrapper changes the
  result only for the editor of a trusted role.
- TinyMCE fills a block of some kinds with a space when it has no content, for example a `td`
  or `h2` element. It then removes what the block holds. The editor of a trusted role keeps
  such a block as it is when it holds an element with an attribute, for example
  `<td><i class="icon"></i></td>`.
- TinyMCE removes an element that holds a block where its rules permit none, with the
  attributes of the element. An example is `<a class="card" href="/x"><div>text</div></a>`. The
  editor of a trusted role now keeps such an element when it reads content, writes content,
  pastes and inserts at the caret.
- TinyMCE also removes or moves an element that its rules do not permit in its parent. Examples
  are a `dt` element in a `div` element and a `span` element directly in a `ul` element. The
  editor of a trusted role now keeps such an element in its place. The rules of TinyMCE stay
  for a pair of names that the HTML parser of a browser can move or ignore. An example is an
  `li` element in an `li` element.
- With the `fix_list_elements` setting of Camaleon, TinyMCE moves a list that is directly in a
  list into the `li` element before it. The editor of a trusted role now keeps such a list in
  its place, and Camaleon turns that setting off for it. A page that gives `fix_list_elements`
  keeps its value. A paste into a list item still gets that repair when TinyMCE joins the pasted
  list with the list of the caret. With content after the pasted list, TinyMCE does not join them.
- A browser moves a block out of a `p` element and out of a `table` element. The editor of a
  trusted role reads such content as a browser reads it
  ([below](#the-text-editor-of-a-trusted-role-reads-markup-as-a-browser)). A script can insert an
  inline element that holds a block into the text of a paragraph. The editor then writes that
  paragraph as a `div` element.
- A browser ends an open heading at a heading end tag of each level, such as `</h4>` after
  `<h3>`. The editor of a trusted role now ends the heading there too. Before, TinyMCE ignored
  such an end tag, and the text after it stayed in that heading.
- A browser ends the name of an element only at a white-space character of HTML. TinyMCE also
  ended it at a character such as U+00A0, and made attributes of the rest of the name. The
  editor of a trusted role now keeps such an element with its whole name.
- In its document, the editor puts a `div` element with a `data-cama-block` attribute around a
  top-level inline element that holds a block. A save removes that mark of the editor. It removes the
  `div` element too when the next read gives the same document without it. Else it stores the `div`
  element, for example when text stands beside the inline element. After an insert of such an element
  into the text of a paragraph, that paragraph is a `div` element.
- In its document, the editor puts a `p` element with a `data-cama-root` attribute around a
  top-level `script`, `style`, `title`, `meta` or `param` element. A save stores no such `p`
  element.
- The editor marks elements of its document with attributes such as `data-cama-block` and
  `data-cama-root`. The value of such a mark starts with `cama-mark-` and lower-case letters and digits.
  A save removes only the marks. An attribute of the author with another value stays, for example
  `data-cama-block="hero"`.
- After an insert, TinyMCE empties the last block of the insert when it holds only elements with
  no content. The editor of a trusted role keeps that block when it holds an element with an
  attribute, for example `<p><i class="icon"></i></p>`.
- TinyMCE splits a `p` element at a block that it holds, and moves the block out. It then
  removes a part of the `p` element that has no content. The editor of a trusted role now keeps
  a part that holds an element with an attribute, for example `<div class="clearfix"></div>`
  after a block. A part of the `p` element that holds only a `br` element with an attribute
  stays too, for example `<br style="clear: both">`. A later paste listener, and a filter of
  `editor.parser`, read a comment that starts with `cama-br-` after a `br` element with an
  attribute.
- TinyMCE still removes a part of a `p` element that holds only a `br` element with no attribute.
  It does so at the end of an insert, for example. In content, a browser ends the `p` element at
  the block first ([below](#the-text-editor-of-a-trusted-role-reads-markup-as-a-browser)).
  TinyMCE then finds no such part, and the `br` element stays.
- The parser of TinyMCE reads only letters, digits, `_`, `:` and `-` in an attribute name. It
  made `click` of `@click`, and two attributes of `x-on:click.prevent`. The editor of a trusted
  role now keeps such a name, in content, in an insert and in a paste. The editor of another
  role still changes it.
- For that rule, the editor of a trusted role gives the parser of TinyMCE a name that starts with
  `data-cama-name-`. A paste listener that runs after the listener of Camaleon reads that name
  in the markup of the paste. The stored content holds the name of the author.
- The `PreProcess` and `PostProcess` events of that editor, and the filters of `editor.parser`
  and `editor.serializer`, give that name too. An attribute filter that a plugin adds for a name
  such as `@click` runs for that attribute. It gets the `data-cama-name-` name as its name
  argument.
- TinyMCE can cut a start tag at the first `>` of a quoted value. It does so when only one
  white-space character stands between that value and the end of the tag. An example is a
  closing `>` on its own line after `@click="items.filter(i => i.on)"`. It also does so when
  another character directly follows that value. The editor of a trusted role now reads such a
  tag to its end, and the editor of another role still cuts it.
- A quote in an attribute name, or in a value with no quotes, also makes TinyMCE read a start
  tag with another end. An example is `<div a"b title="x>y" >`. The editor of a trusted role
  now reads such a tag as a browser reads it.
- A browser reads a `/` directly after the name of an element as white space, for example in
  `<div/class="k">`. TinyMCE reads such a tag as text. Each editor now reads it as a browser
  reads it, for each role.
- TinyMCE reads a `/` directly before the end of a start tag as the end of an element with no
  content. A browser ignores that `/` and keeps the element open, unless the element is void
  or is an SVG or a MathML element. Each editor now reads that `/` as a browser reads it, for
  each role. So `<i class="fa fa-check" /> Done` becomes `<i class="fa fa-check"> Done</i>`, as
  the page shows it.
- A part of an `svg` or `math` element can hold HTML, such as a `foreignObject` element. The
  editor of a trusted role reads a `/` in a start tag there as a browser reads it. So
  `<div class="a" />text</div>` in a `foreignObject` element stays one `div` element with its
  text.
- At a save, TinyMCE wrote a line feed before and after a `title` or `style` element in an `svg`
  element. A second save added a space. The editor of a trusted role now adds no white space
  in an `svg` or `math` element.
- TinyMCE read no end of an SVG element when a value of its start tag holds a `/`. So after
  `<use xlink:href="/icons.svg#a"/>`, the next elements went into that `use` element at a
  save, and the page did not show them. The editor of a trusted role now ends such an element
  as a browser ends it.
- TinyMCE reads the content of a `title` or `style` element as raw text, to the end tag of that
  name. So `<title/>` in an `svg` element took the rest of the content as its text. The editor
  of another role then showed no content, and a save stored nothing. Each editor now
  ends such an element as a browser ends it.
- TinyMCE removes the last `br` element of a block at each save. Each editor now keeps such a
  `br` element when a save writes one of its attributes, for each role
  ([below](#a-text-editor-keeps-a-last-br-element-that-has-an-attribute)).
- TinyMCE removes an `href` or `src` attribute with an empty value at each save, for example
  from `<a href="" onclick="go()">go</a>`. The editor of a trusted role now keeps such an
  attribute. It still removes a `style` attribute that holds no declaration, because TinyMCE
  writes each `style` value again. A `PostProcess` listener reads a value that starts with
  `data-cama-empty-` in the place of such an empty value.
- An empty `class` attribute stays. In its document, TinyMCE keeps a class of its own on a
  `table` element and on an `a` element with no `href` value. TinyMCE thus removes an empty
  `class` attribute from those two elements. Each editor now keeps that attribute on those two
  elements too, for each role. For this, a `table` or `a` element with an empty `class`
  attribute has a `data-cama-class` attribute in the document of the editor. A save removes that
  mark.
- The parser of TinyMCE removes the `href`, `src` and `on*` attributes of an element whose start
  tag holds the text `data-mce-type`, also in a value. An example is
  `title="the data-mce-type attribute"`. The editor of a trusted role now keeps those attributes.
  A later paste listener, and a filter of `editor.parser` or `editor.serializer`, read a text
  that starts with `data-cama-type-` in the place of the text `data-mce-type`.
- TinyMCE gives its own elements a `data-mce-type` attribute with the value `bookmark` or
  `format-caret`. TinyMCE reads each element with a `data-mce-type` attribute as its own, and
  removes that attribute at each save. The editor of a trusted role now removes a
  `data-mce-type` attribute with another value before TinyMCE reads the markup. The element
  then keeps its `href`, `src` and `on*` attributes.
- TinyMCE moves the content out of an `a` element that has an `id` or a `name` attribute and no
  `href` value. An example is `<a id="open" class="btn">Open</a>`. The editor of a trusted role
  now keeps the content in that element, and the author can edit it there. For this, Camaleon
  gives that editor `allow_html_in_named_anchor: true`, unless the page gives that setting. A
  paste listener after the listener of Camaleon reads a `data-cama-name-` name in the place of
  the `id` and `name` attributes of such an element.
- At each save, TinyMCE writes a line feed before and after a block. It reads each line feed
  in a `pre` or `code` element as content. So each save added line feeds to a `pre` or `code`
  element that holds a block. The editor of a trusted role now adds no line feed there. A
  `PostProcess` listener, and a filter of `editor.serializer`, find a `wbr` element with a
  `data-cama-indent` attribute beside a block in a `pre` or `code` element. They also find it
  beside an element such as `title` or `style` in an `svg` or `math` element.
- TinyMCE reads some elements with no visible content as blocks, such as `script` and `meta`.
  So it removed the white space beside such an element between two words. The serializer wrote
  a line feed before and after a `script`, `style` or `title` element, which a page shows as a
  space.
- The editor of a trusted role now keeps that white space as one space, and adds no line feed
  there. Two such elements side by side keep it too. Between such an element and a block, the
  line feed stays. A filter of `editor.parser`
  or `editor.serializer` finds the `cama-space-` comment and the `data-cama-indent` mark there.
- TinyMCE removes the white space directly before a block, also in a `pre` or `code` element,
  where a browser shows it. The editor of a trusted role now keeps the white space before a
  block in a `pre` or `code` element. This applies to content, to an insert and to a paste. For
  this, the editor puts a comment that starts with `cama-space-` between the white space and
  the block. A later paste listener, and a filter of `editor.parser` or `editor.serializer`,
  read that comment. The stored content does not hold that comment.
- In a `pre` element, the parser of TinyMCE keeps the white space only to the end tag of an inner
  `code`, `pre` or `script` element. After that end tag, each line feed and each indent became
  one space. The editor of a trusted role now keeps the white space of a `pre` element that
  holds a `code` element, also in a paste. For this, the parser gets a text that starts with
  `_cama-ws-` in the place of each group of white space in that `pre` element. A later paste
  listener, and a filter of `editor.parser` or `editor.serializer`, read that text. The stored
  content does not hold that text.
- The media plugin shows a media element as a placeholder, and a browser moves that placeholder
  out of an `svg` or `math` element. The editor of a trusted role now keeps a `video`, `audio`,
  `iframe` or `object` element in such an element in its place, with no placeholder. A browser
  reads it there as an SVG or a MathML element. A node filter that a plugin adds to
  `editor.parser` for one of those four names does not get such an element.
- For these rules, Camaleon wraps `editor.parser.parse`, `editor.serializer.serialize` and
  `editor.dom.isEmpty` of the editor of a trusted role. It also wraps the `addAttributeFilter`
  method of `editor.parser` and of `editor.serializer`, and the `addNodeFilter` method of
  `editor.parser`. It wraps `editor.schema.addValidElements` and `editor.schema.getElementRule`
  too. So a list of attributes in a rule of a plugin limits no attribute in that editor.
- Camaleon also wraps `editor.schema.addValidChildren` and `editor.schema.addCustomElements` there,
  so a child rule that a plugin adds in a listener stays. After a call of the wrapped
  `editor.schema.setValidElements`, that editor still keeps each element and each attribute.
- TinyMCE cannot take a format off a format element that holds a block, when the selection ends
  at the end of that block. An example is the Bold command in `<strong><p>text</p></strong>`.
  Such a command now changes nothing. The author gets a message, and the console shows the
  error. For this, Camaleon wraps `editor.formatter.remove` and `editor.formatter.toggle` of the
  editor of a trusted role. The string of the message is `editor.format_failed` in the
  JavaScript locale files.
- A key that joins two blocks can still change an element that holds a block, because the
  browser does that join. An example is the Delete key at the end of a paragraph before such an
  element.
- The editor of a trusted role keeps each URL of a `style` attribute, for example a background
  with an SVG `data:` URL. Before, TinyMCE removed a script URL and an SVG `data:` URL there. It
  also cut a URL with no quotes at `;`, for example `url(data:image/png;base64,AAAA)`. The
  editor of another role still does both.
- The editor writes such a URL in single quotes. In a URL with no quotes, a bracket with no
  backslash before it is not valid CSS, and the editor still cuts such a URL.
- After the Enter key, TinyMCE copies a format element with its attributes into the new
  paragraph. The editor of a trusted role does not store that copy when the author types
  nothing in it. A save then stores the new paragraph as an empty line. For another role,
  TinyMCE does so only for a kind that it removes when empty, such as `strong`.
- The editor also keeps a `base` element and a `meta` element with a refresh, and they act in the
  editor. A `base` element changes the URLs of the document of the editor. A refresh loads another
  page into the editor, and the author cannot change the content there. A save still stores the
  content. To remove the element, open the source view before the time of the refresh.
- A page that gives `media_filter_html: true` keeps the filter of the media plugin
  ([above](#the-text-editors-keep-the-content-of-a-media-element)). That filter still removes
  the `script` tags and the `on*` attributes of media content, also for a trusted role and from
  a kept paste.
- A page that gives `allow_script_urls: false` gets the URL filter of TinyMCE
  ([below](#the-text-editors-remove-no-url-value)). That filter then removes a script URL also
  for a trusted role, and from a kept paste.
- The editor of a plugin or a theme with the settings of `cama_get_tinymce_settings` gets these
  rules for an administrator. For another role, it gets them only with
  `data-cama-paste-keep="true"` on the field or on an element around it.

### The text editor of a trusted role reads markup as a browser

TinyMCE reads markup with missing or wrong end tags in another way than a browser. For
`<p>one <i>two</p><p>three</p>`, a page shows "three" in italics. The text editor showed and stored
"three" as normal text, so the next save changed the page.

The editor of a trusted role now reads content, an insert and a paste as a browser reads them. A save
then stores what the page showed. Markup that TinyMCE and a browser read with the same elements,
and with text in the same places, stays as written. The editor of another role does not change.

What you can see after a save of such content:

- An empty line can come after a block in a paragraph. For `<p>a<div>b</div></p>`, a browser ends the
  `p` element before the `div` element, and the end tag `</p>` then makes an empty paragraph. Camaleon
  stores an empty paragraph as `<br />`, which a page shows as an empty line. Remove the `</p>` to
  remove the line.
- A link around a block in a paragraph is now two links, as a browser shows it. An example is
  `<p><a href="/x"><div>Card</div></a></p>`. Before, the editor wrote the `p` element as a `div`
  element and kept one link. Write the link around the block with no `p` element to keep one link.
- A browser moves text that is directly in a `table` element to the place before the table. For
  `<b>s<table><tbody><tr><td>x</td></tr></tbody></b>tail`, the table has no end tag, so `tail` is in
  it. A page shows `tail` in bold before the table, and a save now stores it there.
- When one end tag is wrong, a browser also changes other parts of the content:
  - It ends a CDATA section and a processing instruction at their first `>`. The text after that
    `>` is content. With no wrong end tag, a save now does the same when no other text stands
    beside that section or instruction. An example is `<p><?x a > b ?></p>`.
  - It drops the text of a tag with no end at the end of the content.
- After **Keep them**, a paste gets the elements that a browser makes of it. The dialog box lists
  those elements. For example, it lists the `div` element after `<!--->`, where it listed a comment.
- A browser ends a `p` element before a block in a `video` or `audio` element. So such an element
  gets no `p` element around it.
- Content in which a browser keeps more than 10,000 elements open at one place is read as before.
  The parser of Chrome takes seconds for such content. In nested tables or lists, each level keeps
  several elements open, and each of them counts. Before, TinyMCE stopped with an error for 9,000
  nested elements. The editor now opens content with fewer open elements, such as 9,000 `i` elements
  with no end tag.
- Content in which a browser opens many `b` or `i` elements again in each later paragraph is read as
  before too. An example is 400 paragraphs that each leave a `b` element of another class open.
- Content with many tags after thousands of open elements is read as before too. An example is 6,000
  empty paragraphs after 9,000 `div` elements with no end tag.
- A `template` element can start with a table part, such as `tr`. When about 6,000 or more start
  tags with their end tags are in that element, the content is read as before too. The same
  applies to an insert or a paste that starts with a table part. In two cases, the start tags
  after that element count too. The first is a cell that is open at the end tag of the element,
  or of a `template` element in it. The second is a `table`, `caption`, `col`, `colgroup`, `svg`,
  `math`, `applet`, `object` or `marquee` tag in the element.

For plugin developers: in the editor of a trusted role, `editor.parser.parse` reads the markup as a
browser reads it. This applies to a call with the `insert` argument and no `selection` argument. A
plugin that inserts or writes markup with wrong end tags thus gets the elements that a browser makes
of it.

### A text editor ends a script where a browser ends it

A browser does not always end a `script` element at the first `</script>`. After `<!--` and then
`<script` in the text of the element, the next `</script>` is a part of that text. A `-->` after that
`<!--` ends this rule. An example is an old script that hides itself in a comment and writes a second
script:

```html
<script><!--
document.write('<script src="/a.js"></script>');
--></script>
```

TinyMCE ended the element at the first `</script>`, and read the rest, `'); -->`, as a paragraph. With
the default settings of 2.9.4, a save removed the script and stored that paragraph. An editor that
keeps a `script` element stored the script cut at the first `</script>`. On the page, the cut script
had no end, so a browser read the content after it as script text and did not show it.

Each text editor now ends the element where a browser ends it. The editor of a trusted role keeps the
whole script at a save. For a role that is not trusted, the editor removes the whole script. No part of
its text stays in the content.

This rule has two limits for a script in an `svg` or `math` element. The search of the editor reads 512
open elements at most, in such an element and around it. It also stops when stray end tags make it read
more than 1,000,000 open elements. Past a limit, the editor reads a script of that element as a script of
HTML, as before. A part of the text of such a script can then stay in the content of a role that is not
trusted.

TinyMCE also ended a script at a tag whose name only starts with `script`, such as `</scripts>` in the
text of the script. A browser ends no script at such a tag. Each text editor now reads
`<script>a("</scripts>")</script>` as one script.

**Correct each script that an earlier save cut.** Only an editor that keeps a `script` element stored
such a script. The text editor now reads such content as the page does.

A script that a save cut after `<!--` and `<script` has no end. The content after it is a part of the
script, and does not show on the page or in the editor.

1. Find a page that shows no content after such a script.
2. Open that content as an administrator, and open **Tools > Source code**.
3. Write the whole script again, and put the content of the page after the end tag of the script.

Do this before a user with a role that is not trusted saves that content. The editor of that user
removes the script, and with it the content that it holds.

A script that a save cut at a tag such as `</scripts>` has its end tag. The page shows the rest of the
script as text after it, such as `")`. Open the source code as in step 2, remove that text, and write the
whole script again.

For content such as `<script>var s = "<!--<script>";</script><p>text</p>`, a browser reads the paragraph
as a part of the script. The editor now does the same, and the paragraph does not show in the editor.
To keep the paragraph out of the script, write `"<\!--<script>"` in the script.

In an `svg` or `math` element, a browser reads the text of a script as markup, with comments, CDATA
sections and tags. An end tag in a comment or in a CDATA section does not end the script. In such an
element, the editor now reads the text of a script as markup too. For example, the editor of a trusted
role keeps the script of `<svg><script><!-- </script> --></script></svg>` whole. Before, each editor cut
that script at the first `</script>`.

A script of a page can insert markup that ends in an open script, as `<svg><script>a` does. The editor
adds the missing end to such an insert. Before, such an insert could stop with an error for a script of
an `svg` or `math` element. It could also stop for a script of HTML that needs two end tags, after
`<!--` and `<script` in its text.

Content can end in an open comment or CDATA section of an `svg` or `math` element, as `<svg><!--x` does.
A browser reads that comment up to the end of the content. The editor of a trusted role stores the
comment with its end, as `<svg><!--x--></svg>`. The same applies in an element of HTML in such an
element, as in `<svg><foreignObject><b><!--x`. Before, that editor stored the comment start of this
example as text. A browser also reads `<!x` as a comment, and the editor stores it as `<!--x-->`.

Content can also end in a tag with no end in an `svg` or `math` element, as `<svg><g><a b="` does. A
browser drops that tag, and the editor of a trusted role now drops it too. Before, that editor stored
such a tag as text.

A script or a paste can also insert markup that ends in a tag with no end outside such an element, as
`<a b="` does. Each text editor now stores that tag as text, as it does for content. Before, the editor
stored the character U+200B there. The editor of a role that is not trusted could also stop with an
error.

One such tag is different: the end tag of an element whose content TinyMCE reads as text, as in
`<textarea>x</textarea `. A browser drops that tag and ends the element there, and the editor now does
the same. Such an end tag with no `>` at the end of the markup, as in `<textarea>x</textarea`, ends the
element too.

Such content can also end in `</` or `<?`. The editor of a trusted role now stores `</` as text, and
drops `<?`. Before, that editor stored a comment start with no end in their place in some elements of
`svg`. These are the elements whose content TinyMCE reads as text, such as `title` or `style`.

A script, a paste or a plugin can put markup into the editor at the caret. That caret can be in an
element of `svg` or MathML, such as a `g` element. A browser reads that markup with the rules of that
element. The editor of a trusted role now reads it in the same way, so the rules above apply there too.
Before, an insert such as `<style>x<!--y</style>z` at such a caret stopped with a `TypeError`. The content
then kept markers of TinyMCE.

The editor of a trusted role reads a paste at such a caret in the same way. One limit at such a caret is
older, and it stays: the paste filter reads a paste with the rules of HTML. For that filter, the first end
tag ends a `style`, `title` or `script` element of `svg`, also in a comment. The **Paste without them**
button then stores the content after that tag as text. The place of an element that goes in at such a
caret has a section of its own
([below](#the-text-editor-of-a-trusted-role-keeps-an-element-that-goes-in-at-a-caret-in-an-svg-element)).

An insert can end in an open `template` element, as `<template><b>x` does. For a trusted role, such an
insert now gets the end tag of that element. Before, that editor stored the character U+200B in the
element. An insert whose open `template` element is in a part of a table stays as it is. At a caret in a
table cell, such an insert stored U+200B too, and it now stores none.

TinyMCE reads the content of some elements as text, up to the first end tag with the name of the element.
These are `title`, `style`, `textarea`, `noscript`, `xmp`, `noembed`, `noframes`, `iframe`, `video`,
`audio` and `object`. In an `svg` or `math` element, a browser reads the content of such an element as
markup. There, an end tag in a comment, in a CDATA section or in a value ends no element. Each text editor
now ends such an element of `svg` or MathML where a browser ends it.

For example, a browser reads `y</title` in `<svg><title>x<!y</title></svg>` as a comment. The editor of a
trusted role now stores `<svg><title>x<!--y</title--></title></svg>`. Before, it stored a comment start
with no end. A page then hid the content after it, and each later save added a paragraph with `-->`. A
save of `<svg><style>x<!-- y</style>z` had the same result. If an earlier save stored such a comment
start, end the comment in the source code.

At a save, TinyMCE writes each character reference in the text of a `noscript` element as its character.
In an `svg` or `math` element, a browser reads markup in a `noscript` element. A save then made a tag of
text such as `&lt;img&gt;` in a comment, in text or in an attribute value there. Each text editor now keeps the text
of such a `noscript` element as written. Check content with such an element that an earlier save changed.

Outside an `svg` or `math` element, such an element still ends at the first end tag with its name. So
does an element of HTML in an element of `svg` that holds HTML, such as a `textarea` element in a
`foreignObject` element.

For a role that is not trusted, TinyMCE removes an `svg` element, and a `style` or `title` element with
its text. The text after an end tag in a comment or in a value no longer stays in the content, such as
`-->`. An open comment in such an element hides the content after it on a page. The editor of that role
now removes that content with the element. The paste dialog box now lists an element with an `on*`
attribute that a browser reads after a start tag such as `<svg><style>`. Before, it listed the `style`
element as one item.

For that role, TinyMCE keeps some of these elements as elements of HTML, with no `svg` element around
them. These are `video`, `audio`, `object`, `iframe`, `textarea`, `noscript` and `noframes`. Such an
element still ends at the first end tag with its name, because the next load ends it there.

A page can give its own `setup` to `cama_get_tinymce_settings`, or start TinyMCE without that function.
The editor of such a page still ends a script at the first `</script>`, unless a plugin gives that editor
its own rule.

On a page that loads the grid editor of the plugin `camaleon_editor`, each text editor uses the rule of
that plugin. That rule reads a script in an `svg` or `math` element as a script of HTML. So such an
editor can still cut that script at a `</script>` in a comment or in a CDATA section.

An editor whose TinyMCE setting `special` leaves `script` out also ends a script where a browser ends it.
Before, TinyMCE read the text of a script in such an editor as markup, and stored `a<b` as the start of a
tag. Such an editor now keeps the text of a script as written.

For plugin developers: `editor.schema.getSpecialElements().script` is now an object with a `lastIndex`
property and an `exec` method, and no `RegExp`. TinyMCE sets `lastIndex` to the start of the script text,
and calls `exec` with the markup. `exec` returns `null` when the script has no end. Else it returns a
result with the place of the end tag in `index` and that tag in `[0]`. The tag is an empty `String` when
another tag ends the script, as `<p>` does in `<svg><script>a<p>b</p>`.

To use your own rule, set an object of that form in a `PreInit` listener. Add that listener at the
`AddEditor` event of TinyMCE. TinyMCE then uses your object to read content, and so do some steps of the
editor script of Camaleon. Other steps keep the rule of Camaleon, such as the parser of the paste filter.

Make your object end a script where a browser ends it. TinyMCE and each step then read the same script.

`editor.schema.getSpecialElements()` now also gives an object with a `lastIndex` property and an `exec`
method for each other element with raw text, and no `RegExp`. `getSpecialElements` puts that object in the
place of each `RegExp` that it finds. So a `RegExp` that your plugin sets for such an element still gives
the end of that element outside an `svg` or `math` element.
In such an element, the rule of Camaleon applies. The media plugin of TinyMCE sets such a `RegExp` for
`iframe`, `video`, `audio` and `object`. To use your own rule in each place, set an object with an `exec`
method.

For a role that is not trusted, TinyMCE keeps some of these elements as elements of HTML, such as
`video`. The `RegExp` of such an element stays in the schema. It gives the end of that element also in an
`svg` or `math` element.

### The text editor of a trusted role keeps an element that goes in at a caret in an `svg` element

A script, a paste or a plugin can put markup into the editor at the caret. That caret can be in an
element of `svg` or MathML, such as a `g` element. Before, an element that went in there could break the
`svg` element. For `<circle r="1"/>` at a caret in `<svg><g>ab</g></svg>`, the editor stored the `g`
element in two parts, and the `svg` tags were lost.

Now an element of `svg` or MathML stays in that element, at the place of the caret. A `/` at the end of
a start tag ends such an element in that markup, as in content.

A page moves some elements of HTML out of an `svg` or `math` element, such as `p`, `b` and `img`. It
moves all the content after such an element out too. Before, the editor stored such an element at the
caret, so the next load changed the content. Now such an element goes after the outer `svg` or `math`
element, and the caret goes with it. The content after the caret stays in the `svg` element.

The markup can hold more content after such an element. The text and the elements of HTML of that
content go with it. An element of `svg` or MathML of that content stays at the caret. A page reads a
`script`, `style` or `textarea` element of that content as HTML, and its content as text. When the rules
of `svg` give another text, as for a tag in it, all the markup from that element on goes too. Before, the
editor cut such a text at the tag.

At a caret in an element that holds HTML, such as `foreignObject`, an element of HTML stays at the
caret. A caret in an element of HTML gets no new result. The editor of a role that is not trusted gets
none either, because TinyMCE removes an `svg` element for that role.

A `text`, `tspan` or `textPath` element of `svg` is different. A page draws no element of HTML there,
but a `tspan` element can draw the same result. So in such an element, the editor of a trusted role now
stores these forms. An `a` element of `svg` in such an element is a part of its text, so its content gets
the same forms:

- `b` and `strong` as `<tspan font-weight="bold">`
- `i` and `em` as `<tspan font-style="italic">`
- `u` as `<tspan text-decoration="underline">`
- `s` and `strike` as `<tspan text-decoration="line-through">`
- `span` as `<tspan>`
- `br` as a line: the content after it goes into a `tspan` element with `x` and `dy="1.2em"` attributes
- `p` and `div` as a line for their content, and a line for the content after them

Each `tspan` element keeps the attributes of its element, such as `class` and `style`. The rules of a
line are these:

- The `x` value comes from the nearest `text`, `tspan` or `textPath` element around the line that has an
  `x` attribute, else it is `0`. The line height is always `1.2em`. Change the `x` and `dy` attributes in
  the source code for another position.
- A line holds the content from its `br` element to the next `br` element, or to the end of the element
  that holds them. A `br` element at the end of a formatting element starts its line after that element.
- The editor removes a `br` element with no content after it, because an empty `tspan` element moves no
  text.
- The content of a `p` or `div` element gets no new line when no text is before it in the `text`
  element.
- The text of a CDATA section is text for these rules, and a comment is not.

The Bold, Italic, Underline and Strikethrough buttons give a `tspan` element on a selection in such an
element too. A second press takes the format away, also for a `tspan` element of stored content. The
Underline and Strikethrough buttons write the format into the `style` attribute. The Clear formatting
command takes these formats away too.

One limit stays at a caret with no selection. There, TinyMCE holds the format of a button in an element
of HTML until the author types. A browser draws no element of HTML in such an element, so the typed text
gets no format. Paragraphs that go in at that caret after the button go after the `svg` element. Select
the text first, and then use the button.

`svg` draws the fill of text, and not its CSS colour. So on a selection in such an element, the Text color
button stores its colour in the `fill` property of a `tspan` element. Markup that goes in at the caret
after that button gets the same fill. The Background color button shows no colour there: `svg` draws no
background for text.

The link button puts an `a` element of HTML into such an element, and a browser draws no such element
there. The editor of a trusted role now puts an `a` element of `svg` in its place, with the same
attributes. So the editor shows the linked words, and a colour or a format on them gets its form.

A format command can also cover an element of `svg` that is no text element. Select all and Bold does
that for an icon with a `title` element. Before, the command put its formatting element of HTML into the
`svg` element, and the next load emptied that element. Now the editor of a trusted role takes such a
formatting element away, so the `svg` element keeps its content and gets no format.

A format command can split a `tspan` element that has an `x`, `y`, `dx` or `dy` attribute. Only the first
part then keeps those attributes, so the other parts stay on the same line. Each part loses a
`textLength` attribute, because no part holds the whole text.

Some elements of HTML have no such form, such as `img`, `sub` and a table:

- One that holds no text, such as `img`, goes after the `svg` element. The text around it stays in the
  `text` element, also bold text that held it.
- One that holds text, such as `sub`, goes after the `svg` element with the formatting element that
  holds it. So `<b>H<sub>2</sub>O</b>` goes after the `svg` element whole. The content after it in the
  markup goes with it.

A second limit stays for markup that goes in at the caret. There, the start tag of a formatting element
of HTML ends an `a` or `tspan` element of that markup, as a browser reads it. So
`<a href="/x"><b>bold</b></a>` stores an empty link, and the bold text stands after it. Markup with
`<tspan font-weight="bold">` in place of the `b` element keeps the text in the link.

A script or a plugin can also put an element of HTML into such an element in the document of the editor.
The Shift and Enter keys put a `br` element there. A save now gives each such element its form. At a
save, an element with no form goes after the `svg` element, and the content after it stays.

Text in a `g` element gets no form, because a page draws no text there.

Stored content needs no change. If a script of your site inserts formatting into a `text` element of
`svg`, the stored content now has `tspan` elements there.

### A text editor stores the text of a `plaintext` element in a `pre` element

A browser reads each character after a `<plaintext>` tag as text, up to the end of the page. No tag ends
that element. TinyMCE read that text as markup, and wrote a `</plaintext>` tag after it.

- The text editor of a trusted role changed the tags in that text, such as `<b>` to `<strong>`, and
  put its lines on one line. A page then showed the changed tags and `</plaintext>` as text.
- The text editor of a role that is not trusted removed the `plaintext` tag. The text after it became
  markup.

Each text editor now stores that text in a `pre` element, with the attributes of the `plaintext` tag.
For example, `<plaintext>y<b>z` becomes `<pre>y&lt;b&gt;z</pre>`. A browser gives a `pre` element and a
`plaintext` element the same default style. A CSS rule of a theme for `pre` now applies to that text, and
a rule for `plaintext` no longer does. A `plaintext` tag with no text after it leaves the content.

A paste gets the same `pre` element. A browser writes a `</plaintext>` tag for a `plaintext` element that
it copies. For a paste, the text of the element ends before that tag.

Some content keeps its markup:

- For a role that is not trusted, a `plaintext` tag in a `noscript` element of `svg` or MathML.
- A `plaintext` tag after markup that passes a limit of the editor. TinyMCE then reads the text after the
  tag as markup, as before. For a trusted role, the editor stores a `pre` element in the place of that
  `plaintext` element. In an `svg` or `math` element, that element stays a `plaintext` element.

The limits are:

- more than 100 formatting tags with no end tag before the `plaintext` tag, such as `<b>`
- more than 10,000 start tags with no end tag before it, or fewer in markup with very many tags
- more than 512 open elements in or around an `svg` or `math` element before it

A browser needs a long time to read markup past the first two limits, so the editor does not read it.

TinyMCE permits no `pre` element directly in a `table`, `tbody` or `tr` element. There, the editor of a
role that is not trusted stores that text in a `p` element, on one line. The tags in that text still show
as text.

The stored content changes at the next save of that content in a text editor. A `plaintext` element
also makes text of the rest of the page, after the content: the tags of the theme show as text. After
that save, the rest of the page shows as it does on other pages.

A `plaintext` element can be an element of SVG or MathML, as in `<svg><plaintext>`. An end tag ends such
an element, and it does not change. In an element that holds HTML, such as `foreignObject`, a `plaintext`
element is an element of HTML, and its text goes into a `pre` element.

### The text editor of a trusted role keeps a comment that starts with `[CDATA[` hidden

A browser reads `<![CDATA[x]]>` as a comment in an element of HTML, and a page does not show it. In an
element of SVG or MathML, a browser reads the same markup as a CDATA section, and a page shows its text.
TinyMCE wrote each comment that starts with `[CDATA[` as a CDATA section. So a save of a trusted role
could show hidden text on the page:

- A `b`, `strong`, `em`, `sub`, `sup` or `font` element that held only such a section lost its tags. In a
  `foreignObject`, `desc`, `mi` or `annotation-xml` element, the page then showed the text of the section.
- A comment such as `<!--[CDATA[x]]-->` in an `svg` or `math` element became a section, and the page
  showed `x`.
- A comment such as `<!--[CDATA[a>b]]-->` in an element of HTML became a section. A browser ends that
  section at the first `>`, so the page showed `b]]>`.

The text editor of a trusted role now stores such a comment as a CDATA section only in an element of
HTML. It does so only when the text of the comment ends with `]]` and holds no `>`. A browser then reads
that section as the same comment. In each other case, the editor stores a comment, such as
`<!--[CDATA[x]]-->` or `<!--[CDATA[x-->`. An insert and a paste follow the same rule.

A browser ends a CDATA section in an element of HTML at the first `>`. So it reads `<![CDATA[<p></p>]]>`
as the comment `[CDATA[<p` and then markup. The editor stores that comment as `<!--[CDATA[<p-->`.

These parts do not change:

- `<p><![CDATA[x]]></p>` stays as written.
- A CDATA section in an element of SVG or MathML stays a section where TinyMCE reads markup, such as in a
  `text` element. TinyMCE reads the content of some elements as text, such as `style`, `title` and
  `script`. There, the editor stores the text of the section with no section, as before. A browser reads
  the same text.
- The text editor of a role that is not trusted keeps the rules of TinyMCE.

A formatting element that holds only such a comment now keeps its tags. For example,
`<p><b><![CDATA[x]]></b></p>` becomes `<p><strong><![CDATA[x]]></strong></p>`. Before, the editor stored
`<p><![CDATA[x]]></p>`.

A save before this release can have stored hidden text as a section in an `svg` or `math` element. The
editor cannot tell that section from a section that the author wrote, so the section stays. Search the
content of your site for `<![CDATA[` in an `svg` or `math` element. Where the text must not show, write
the section as a comment, such as `<!--[CDATA[x]]-->`.

For plugin developers: in the document of the editor, such a comment holds a mark at the start of its
text. The mark is `cama-comment-`, a random text and `:`. A CDATA section of an `svg` or `math` element
is a comment in that document too, with the mark `cama-section-`. The editor removes each mark at a save.
A script that reads that document with the `raw` format gets the marks. Read the content with
`getContent()` and no `format` option.

### A text editor keeps a line feed at the start of a `pre` element

A browser ignores one line feed directly after the `<pre>` tag. TinyMCE wrote the text of a `pre`
element back as its document holds it, without that line feed. So a save in a text editor removed
an empty first line of a `pre` element from the page.

Now a save in a text editor keeps an empty first line of a `pre` element, for each role. A paste
keeps that line too when a page has a `PastePostProcess` listener. The same applies to a
`textarea` element.

A browser also ignores one line feed directly after the start tag of a `pre` element. Each editor
now writes that line feed again at a save, for each role. A paste keeps that line feed too when a
page has a `PastePostProcess` listener. For this, a `pre` element with that line feed in its
markup has a `data-cama-lf` attribute in the document of the editor. TinyMCE removes an element
with no content of some kinds, such as a `b` element. A line feed after such an element at the
start of a `pre` element now stays too.

The paste filter can also remove a part there, such as a comment. In a paste, a text that starts with
`_cama-in-` stands for such a line feed. A later paste listener and a `PastePostProcess` listener read
that text. The stored content holds the line feed.

### A text editor keeps a last `br` element that has an attribute

TinyMCE removes the last `br` element of a block at each save, and does not read its attributes.
So a save in a text editor removed `<br style="clear: both">` at the end of a `div` element. The
content after a floated image then moved up on the page.

Now a text editor keeps the last `br` element of a block when that element has an attribute, for
each role. A last `br` element with no attribute still goes at a save. The editor of a role that
is not trusted removes an attribute such as `onclick`. So a last `br` element with only that
attribute goes too.

- A `PreProcess` or `PostProcess` listener, and a filter of `editor.serializer`, find a `wbr`
  element with a `data-cama-br` attribute after such a `br` element.
- For a role that is not trusted, a filter of `editor.parser` finds a comment that starts with
  `cama-br-` after such a `br` element. The content of the editor holds neither of the two.
- As TinyMCE does, the editor of a role that is not trusted stores a comment start with no end
  (`<!--`) as text. The markup after it is content. When a tag follows that start, the editor of a
  trusted role reads the content as a browser does
  ([above](#the-text-editor-of-a-trusted-role-reads-markup-as-a-browser)). The comment then goes to
  the end of the content.

### A text editor keeps an element open after a slash in its start tag

TinyMCE read a `/` directly before the end of a start tag as the end of an element with no
content. A browser ignores that `/` for an HTML element that can have content, and keeps the
element open. So a page showed `<i class="fa fa-check" /> Done` as one `i` element with the text
in it. A save in a text editor then moved the text out of that element.

Now a text editor reads that `/` as a browser reads it, for each role. A save stores
`<i class="fa fa-check"> Done</i>`, which a page shows as it showed the content before the save.
An element that can have no content still ends at that `/`, such as a `br` or an `img` element.
A text editor now also reads a `/` directly after the name of an element as a browser reads it.
So `<br/ >` is a `br` element, and no text.

Chrome keeps 512 open elements at most. Past that number of open elements, such a `/` ends the
element in the editor of a role that is not trusted, as before. The editor of a trusted role reads
such content as a browser reads it, up to 10,000 open elements
([above](#the-text-editor-of-a-trusted-role-reads-markup-as-a-browser)). A browser puts each later
element into the element at that limit of 512 open elements, so there the `/` ends no element.

What you must do: write `<i class="fa fa-check"></i>` for an element with no content. A `/`
before the end of the start tag does not end such an element on a page.

### A text editor stores no empty line after an inserted block

An insert can put a block with no text at the end of the content, such as a horizontal line. TinyMCE
then keeps an empty paragraph for the caret. A save stored that paragraph as a `<br />` element.

Now a save does not store that paragraph while it is empty, for each role. The author can still type
in it. An empty line that the author makes with the Enter key stays. After an insert at the end of a
heading, a save still stores an empty heading after the block. An insert can itself end with an empty
`p` element. Camaleon does not remove that paragraph.

An insert or a paste after the text of a block with an `id` attribute now leaves that attribute on the
block. TinyMCE gave it to the empty part after the inserted block, or removed it. A link to the block then
had another target, or none. In a block with no text, an insert of another block can still replace that
block, with its attribute.

The paragraph is not in the stored content. So it goes when the author opens the content again, and
also after a save of the Source code dialog box. To type after the block then, the author selects
**Insert > New line at the end**.

In the document of the editor, that paragraph has a `data-cama-rest` attribute. A save removes it.

### A text editor keeps the space beside a `script` or `style` element

The text editor of a role that is not trusted removes a `script` or a `style` element. TinyMCE also
removed the white space beside that element, and two words then stood together. Now one space stays,
so `a<script>x()</script> b` becomes `a b`. That editor keeps a `noscript` element, and now it also
keeps the space beside it.

For this, a text that starts with `_cama-gap-` takes the place of that space. A filter of
`editor.parser` and a later paste listener read that text. The document of the editor can still hold
such an element, for example a `noscript` element. Beside it, the `PreProcess` and `PostProcess`
events give the text too. The stored content does not hold it.

### A list command keeps a child of a list that is no list item

The list plugin of TinyMCE reads each child of a `ul` or `ol` element as a list item. So a list
command gave the name `li` to a child with another name. In the editor of a trusted role,
`<ul class="nav"><a href="/x">one</a></ul>` then lost its link. A text or a comment directly in
a list stopped most list commands with an error, for each role.

Now a text editor puts each such child into an `li` element before a list command, for each
role. It does the same before the Tab, Enter, Backspace and Delete keys in such a list.

- A block gets an `li` element of its own. Inline nodes that follow one another share one.
- A comment, white space, or a `script`, `style` or `template` element alone goes into the
  nearest `li` element of the list. A list with no other `li` element keeps it in an `li`
  element of its own.
- A `template` element between two list items stays in its place at the Enter, Backspace and
  Delete keys. The Tab key and a list command still move it into the `li` element before it. So does
  the Backspace key at the start of a list, which makes a paragraph of the first item. Without that
  move, the list plugin deletes its content at most of these places.
- A list that the selection does not touch stays as written, and so does a `dl` element.

### A paste of a list into a list item keeps its content

At a paste of one list into a list item, TinyMCE puts the `li` elements of the pasted list beside that
item. TinyMCE lost a text directly in the pasted list, and a text or an `img` element directly after
the list. Now a text editor keeps this content, for each role:

- A text or an element such as `img` after the pasted list stays after it. Both then go into the list
  item that holds the caret.
- White space is no content. A `br` element or an empty block with no attribute is no content too,
  but an `hr` element is content. With nothing after the pasted list, or only one such node, TinyMCE
  puts its `li` elements beside the item, as before. A text directly in the pasted list then gets an
  `li` element of its own.
- In that case, the editor of a trusted role puts each other child of the pasted list, such as `a`,
  into an `li` element too. A `style` or `template` element goes into the `li` element beside it.

As before, the paste plugin of TinyMCE removes each `meta` element of a paste.

### A text editor wraps three more methods

Notes for plugin developers:

- Each text editor wraps `editor.parser.parse`. At a paste of a list into a list item, the wrapper
  changes the tree that the parse returns. The node filters run before that change, so they do not
  see it.
- Each text editor wraps the `add` method of `editor.undoManager`. At a delete of the empty first line
  of a `pre` element, the last undo level holds an extra comment, `<!-- -->`. The `AddUndo` listener
  of Camaleon removes it.
- The editor of a trusted role wraps the `execCommand` method of its document. For an inline editor,
  that document is the page. Before a delete, the editor adds an empty text node at the end of its
  body. It does so only when the content holds two or more `style` or `link` elements. Without that
  node, the delete can run without end in Chrome.

### A paste of plain text into a `pre` element keeps its lines

TinyMCE wrote a paste of plain text as markup, with a `br` element for each line feed. In a `pre`
element, each line then lost its indent, and an empty line of the text split the `pre` element.

Now a paste of plain text with the caret in a `pre` element goes in as text, for each role. The
text keeps each line feed, each indent and each empty line. A character such as `<` stays text.

Markup that goes into a `pre` element now keeps its white space too, when it holds no block
element. An example is a `span` element with lines of code from a web page, which became one line
before. A paste and an insert by a command both keep that white space, for each role.

TinyMCE cannot put a block element into a `pre` element. TinyMCE split the `pre` element and put
the blocks between the two parts. Code that is copied from an editor has a `div` element for each
line, and a code block of a page is a `pre` element. So such a paste left the code block. Now a
paste with a block element goes into the `pre` element as lines, for each role. Each other
element of the paste stays, such as a `span` or a `b` element.

- The `smart_paste` setting of the paste plugin does not apply to a paste of plain text into a
  `pre` element. A URL in the pasted text stays text.
- A paste listener after the listener of Camaleon gets a paste of plain text into a `pre`
  element as a cancelled `PastePreProcess` event. The paste plugin sends no `PastePostProcess`
  event for that paste.
- The lines do not hold the tags of the blocks, so each attribute of such a tag goes. The
  dialog box still shows an item of such a tag. The keep button inserts the paste as it came,
  with the rules of TinyMCE.
- The cells of a table row are one line, with a tab character between two cells. A list item
  is one line, with no list mark. A `code` element in a pasted `pre` element loses its tags.
- A `p` element gets an empty line before it and after it. A `br` element is a line feed. White
  space between the tags of two blocks goes. A paste listener after the listener of Camaleon
  reads such a paste as lines.
- Markup that goes into a `pre` element holds a text that starts with `_cama-in-` in the place
  of each group of white space. A paste listener after the listener of Camaleon reads that
  text, and so does a filter of `editor.parser`. The content of the editor does not hold that
  text.

### A text editor keeps the lines after a `code` element in a `pre` element

TinyMCE made one space of each group of white space after a `code` element in a `pre` element. It
did so at each read and at each save, so lines of code became one line. Each text editor now keeps
that white space, for each role.

For this, the parser and the serializer get a text in the place of each group of white space. That
text starts with `_cama-ws-` in the editor of a trusted role, and with `_cama-in-` in each other
editor. A filter of `editor.parser` or `editor.serializer` reads it. So does a `PreProcess` or
`PostProcess` listener, in `e.node` and in `e.content`. The stored content does not hold that text.

### A `data-mce-` attribute, a name with a dot or a value that the editor splits is refused at save

The save scan admits each `data-*` attribute by the form of its name. TinyMCE keeps its own state in
`data-mce-` attributes, and a save in a text editor writes some of them back as markup. The media
plugin makes an element from `data-mce-object`, its attributes from the `data-mce-p-` attributes,
and its content from `data-mce-html`. The serializer writes `data-mce-href`, `data-mce-src` and
`data-mce-style` as `href`, `src` and `style`. Before, a role without the unfiltered-content
permission could thus store such attributes. A later save of that content by an administrator in a
text editor then stored a script, an event handler or a `javascript:` link.

Now the scan refuses each attribute whose name starts with `data-mce-`, in any case. It also
refuses a `data-*` or `aria-*` name with a dot, such as `data-a.data-mce-href` or `data-a.onclick`.
TinyMCE splits such a name at the dot and reads the part after it as an attribute of its own.

The scan also refuses a start tag with an attribute value with no quotes that holds a quote. It
refuses such a value with a no-break space too, or with another white space character of
JavaScript that is no HTML white space. TinyMCE ends a value with no quotes at such a character,
and reads a quote in it as the start of a quoted value. So TinyMCE read `title=a`, a no-break
space and `onclick=x()` as a `title` attribute and an `onclick` attribute. A value in quotes can
hold these characters, and a value such as `href=/page?id=5` still saves.

The scan now also refuses a tag that the scanned value ends inside of in two more cases. The cases
are such a tag after an end tag of the same name, and such a tag with a line separator after its
name.

The scan now also refuses each tag that TinyMCE reads in another way than the HTML parser. Examples
are an end tag with attributes and a DOCTYPE that is not in capitals. Another example is
`<p title="x"id=" onclick=x() >">`, which TinyMCE read as a tag with an `onclick` attribute. A tag
such as `<p title="a > b" id="c">` still saves.

The scan now also refuses an attribute value with a numeric character reference that TinyMCE reads
in another way than the HTML parser. TinyMCE reads all ASCII letters and digits after `&#` as one
reference, and takes the number at their start. So TinyMCE read `&#106q;avascript:` as
`javascript:`, and a browser reads `jq;avascript:`. The scan also refuses a reference to a number
that is no character: 0, a surrogate or a number above U+10FFFF. A reference such as `&#106;` or
`&#x6a;` still saves, and the text of an element can hold each reference.

The scan now also refuses an attribute value that holds the character U+FEFF, also as a reference
such as `&#65279;`. TinyMCE removes each U+FEFF at a save in a text editor. So TinyMCE stored
`java&#65279;script:` as `javascript:`. The text of an element can still hold U+FEFF.

The scan now also refuses an attribute value with a named character reference that TinyMCE reads
in another way than the HTML parser. The HTML standard has names that need no `;`, such as `lt`,
`amp` and `copy`. A browser keeps `&ltp;` in an attribute value as written, and TinyMCE read it as
`<p;`. So the scan refuses `&`, such a name, more letters or digits, and `;`. A reference such as
`&lt;` or `&notin;` still saves, and so does a query string such as `?a=1&copy=2`. The text of an
element can hold each reference.

The rules apply to each value that the scan reads: post content, a summary, a custom field value
and contact form markup. The scan reads only the values of a role that it does not trust, as before.
An administrator, and a role with `post_content_unfiltered_html` for post content, can still store
such attributes.

A save in a text editor removes only some of these names, so content that an author saves there can
hold one too. Examples are a name typed in the source view, `data-mce-fragment` on a pasted media
element, and the `data-mce-border` names of the table plugin with `table_style_by_css: true`. The
scan refuses such a value for a role that it does not trust.

**Action:** run `bundle exec rake camaleon_cms:security:scan_content` (read-only). It now also
lists stored values with a `data-mce-` attribute, or with a `data-*` or `aria-*` name with a dot.
It also lists stored values with an attribute value with no quotes that TinyMCE splits. It also
lists each stored value that ends inside of a tag, or that holds a tag that TinyMCE reads in
another way. It also lists each stored value with such a numeric or named character reference,
or with U+FEFF, in an attribute value.
Stored values do not change.

### A text editor keeps the first of two attributes with one name

An element can have two attributes with one name, such as two `style` attributes. A browser shows
the first one, and the save scan reads only the first one. Before, a save in a text editor stored
the second `style`, `href` or `src` value. So a save by an administrator stored a `style` value
that the scan refuses, such as `position: fixed`.

Now the text editors keep the first attribute of each name and remove each later one. A paste keeps
the first one too. This applies to each TinyMCE editor with the settings of
`cama_get_tinymce_settings`. An editor of a page that gives its own `setup` to that function, or
that starts TinyMCE without it, does not change.

With the paste plugin, a `paste` listener that `editor.on` adds now gets a wrapper as the
`clipboardData` of the event. A listener that `editor.on` adds with its prepend argument runs
before the listener of Camaleon, and gets the clipboard of the browser. A listener that a page
adds with `addEventListener`, to the document of the editor or to its body, gets the clipboard of
the browser too. A listener that `editor.dom.bind` or `tinymce.DOM.bind` adds to the body of the
editor gets the wrapper when it runs after the listener of Camaleon.

The wrapper has the `types`, `items`, `files` and `getData` of the clipboard of the browser. Its
`getData('text/html')` gives the markup without the later attributes, or the markup as it was
when the editor cannot remove them. A paste that the paste plugin reads as Word content can keep a
later attribute in some cases.

### The text editors remove no URL value

By default, TinyMCE removes an `href` or `src` value that it reads as a script URL. Such a value
holds the text `javascript:`, `vbscript:` or `mhtml:` at any place, or is a `data:` URL that is no
image. So a save in a text editor removed the address of a link such as
`/page?next=javascript%3Avoid(0)`. When the element had a second `href`, that one took its place,
and the save scan did not read it.

Now `cama_get_tinymce_settings` sets the TinyMCE setting `allow_script_urls` to true in its `setup`.
The text editors thus remove no URL value, and they keep the first of two attributes with one
name. The save scan still refuses a script URL of a role that it does not trust. A paste still
loses such a value, because the paste plugin of TinyMCE removes it. A paste that a trusted role
keeps holds the value.

For a trusted role, such as an administrator, two things change:

- A script URL that the role writes in a text editor stays in the stored content. An example is
  `href="javascript:..."`. Before, the editor removed it at the save.
- An `iframe` with a `javascript:` `src` runs its script in the editor, as it does on the page. The
  editor shows a live preview of an `iframe`.

A page that wants the old behavior gives `allow_script_urls: false` to `cama_get_tinymce_settings`.
TinyMCE then removes such a value again, and a later attribute of that name can take its place. To
turn the URL filter on for the editors of Camaleon, a theme or a plugin adds a handler:

```js
tinymce_global_settings["settings"].push(function (settings, def) {
  def.allow_script_urls = false;
});
```

An editor of a page that gives its own `setup` to `cama_get_tinymce_settings`, or that starts
TinyMCE without that function, does not change. A plugin that makes a parser with
`editor.settings` gets each URL value in an editor of Camaleon.

### A text editor reads a character reference as a browser reads it

TinyMCE read some character references in another way than a browser. It read a name with no `;`,
such as `&amp` before a space, as text. So a save in a text editor stored `title="Tom &amp Jerry"`
as `title="Tom &amp;amp Jerry"`, and the page then showed `&amp`. TinyMCE also read all letters
and digits after `&#` as one number, so `it&#8217s` lost its `s`.

Now the text editors read each character reference as a browser reads it. A save keeps the value
and the text that the page shows. For example, the editor stores `Tom &amp Jerry` as
`Tom &amp; Jerry`, and `?a=1&reg#top` as `?a=1&reg;#top`. Content with no such reference does not
change. A paste reads each reference in the same way, except in the content of a `video`, `audio` or
`object` element.

These limits stay:

- An editor of a page that gives its own `setup` to `cama_get_tinymce_settings`, or that starts
  TinyMCE without that function, reads a reference as TinyMCE does.
- The content of a `video`, `audio` or `object` element stays as written. In a paste, that content
  keeps the reading of TinyMCE.
- TinyMCE still removes each U+FEFF at a save.
- A save stores the carriage return of a reference such as `&#13;` as a line feed, in an attribute
  value and in a `pre` element.
- The editor leaves the whole content as written when its change makes TinyMCE read other tags or
  attribute names.

A plugin that calls `editor.parser.parse` of such an editor, or adds a node filter to it, gets the
value that a browser reads.

---

## Recommended rollout

1. `bundle update camaleon_cms` and deploy.
2. Immediately run `bundle exec rake camaleon_cms:repair_media_visibility` (safe to re-run).
3. If you maintain a theme or plugin reading the media associations or flag directly, drop any
   compensating inversion.
4. Run `bundle exec rake camaleon_cms:security:scan_content` (read-only); it now also lists post
   types whose stored decorator class option is ignored, so you can clear or correct them.
