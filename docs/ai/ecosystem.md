# Ecosystem Inventory

What external plugins, themes and host applications bind to in this engine. The contracts these
bindings imply are specified in `openspec/specs/ecosystem-plugin-bindings/spec.md`; this file is the
evidence behind them.

**Surveyed 2026-08-05** against master `73141b88`: the sixteen plugins and four themes listed in
`README.md` that have public repositories, plus two production host applications. Read-only survey —
grep, file reads and `git log`, no execution of ecosystem code.

**Staleness is the point.** Most of these repositories have not been touched in years and will not
be updated to accommodate a breaking change. Two are unloadable as published. Treat the table as the
*visible* surface: `AGENTS.md` notes that more consumers exist than this repo can enumerate.

## How to use this

Before removing, renaming or hardening a public API, search this file for it. Three outcomes:

- **No consumer listed** — proceed on the engine's merits, cite this file in the proposal.
- **A consumer listed** — name it and the disposition in the proposal (spec requirement
  "Removed or renamed public APIs are recorded against their consumers").
- **Hardening rather than removal** — check the "hardening hazards" section below first. The survey's
  clearest lesson is that removals are cheap here and hardening is not.

## Continuous cross-testing

Five members carry an RSpec suite of their own, and `.github/workflows/ecosystem.yml` runs each one
against the core commit under test, on every pull request and every push to `master`: the plugins
`cama_contact_form`, `camaleon-cms-seo`, `camaleon_editor` and `camaleon-post-clone`, and the host
application `florsan`.
Each shows on the core PR as its own check, `<member> / RSpec`, with the member's log. The contract is
`openspec/specs/ecosystem-cross-testing/spec.md`; reproducing a red check locally is in
`docs/ai/testing.md`.

- **Advisory.** Nothing requires these checks to merge and the Release workflow does not read them. A
  red one means the member breaks against this commit: fix core, or, when the break is intended,
  record the consumer and its disposition as "How to use this" says and fix the member afterwards. If
  `master` ever gets required status checks, these stay out of the set.
- **How it works.** Each job calls `.github/workflows/core_compat.yml` in the member's repository. A
  called workflow runs inside core's run, which is what puts the result on the core PR, and no token or
  secret is involved, so it behaves the same for pull requests from forks.
- **No manual trigger.** The member workflows declare `workflow_call` only. A dispatched run would
  execute in the member's default-branch context with a free-form ref, where a fork's code could write
  the Actions caches later runs restore. To try a member against a core branch by hand, open a draft
  pull request for that branch.
- **Enrolling another member** needs a public repository whose RSpec suite runs in CI, plus:
  1. a `CAMALEON_CMS_PATH` switch in its Gemfile (set: `gem 'camaleon_cms', path:`; unset or empty:
     the line it has today, so its committed lock stays valid);
  2. a `core_compat.yml` taking `camaleon_cms_repository`, `camaleon_cms_ref` and `member_ref`, copied
     from `cama_contact_form` (plugin with a `spec/dummy`) or `florsan` (host app with its own database
     service and copied migrations). What must survive the copy: both checkouts name their repository
     explicitly, because inside a called workflow `github.*` and a bare checkout mean core; the bundle
     is re-resolved with `bundle lock` rather than installed frozen, so only `camaleon_cms` and what it
     newly requires move; and core migrations newer than the member's schema are applied before the
     suite;
  3. one more literal job in `ecosystem.yml` (`uses:` takes neither an expression nor a matrix value)
     and its name in the spec's enrolled-member list;
  4. a `camaleon_master.yml` for the member's own check against Camaleon `master` (below), copied
     from `camaleon_editor` (plugin) or `florsan` (host app, whose CI runs on pushes only). Its
     `if:` guard names the member's repository.
- **The member's own check.** Each member also runs its suite against Camaleon `master`, on its own
  pull requests and pushes. `.github/workflows/camaleon_master.yml` in the member calls the member's
  `core_compat.yml` with the member commit under test. The check is
  `Camaleon master / Suite / RSpec`.
  - The check is advisory. It is a workflow of its own, and the member's Release workflow reads
    only `ci.yml`.
  - A first job, `Is master ahead of the release?`, reads the `camaleon_cms` version of the
    member's `Gemfile.lock` and counts the `master` commits after the tag of that version. The
    suite is skipped when the count is 0, because the member's `ci.yml` tests that same code then.
    The tag of a release is its version, on a `master` commit, so the count is exact.
  - After a new Camaleon release, the suite runs until the member's `Gemfile.lock` pins that
    release.
  - A pull request from a fork runs the same jobs with a token that can only read. The run writes
    only the caches of its own pull request.
  - A run on a push to the member's default branch writes the caches of that branch. The code that
    it runs is the pushed commit and Camaleon `master`, never a free-form ref.
- **Not enrolled.** `camaleon_website` is private and under a different owner than core, so calling it
  needs a stored credential, which fork PRs never receive; it stays on local verification. Every other
  repository below has no suite to run.

## Plugins

| Repository | Declares `camaleon_cms` | Last activity | Binds to |
|---|---|---|---|
| `cama_contact_form` | Gemfile, unpinned | 2026-08 | `admin_menu_append_menu_item` with a pre-rendered `datas` string; `cama_tmp_upload` into `public/contact_form/<site_id>` with no `formats`, from an unauthenticated endpoint; `cama_send_email` with `attachments`/`extra_data`; own copies of the content-safety patterns |
| `camaleon-cms-seo` (`cama_meta_tag`) | no | 2026-09 | `seo` hook reading `@cama_visited_post` and `is_page?`/`is_category?`/`is_post_type?`; `set_multiple_options` with only its six String SEO options from the four post type and category save hooks (1.7.3; 1.7.2 saved all of `params[:options]` from six save hooks and probed for Camaleon ≤ 2.3.6); `plugin_view` at both arities |
| `camaleon-ecommerce` | `>= 2.4` | 2024-08 | **Two-arg `post_type_list_taxonomy`** (live-broken on master); **HTML in an admin menu title** (`span`/`small` + order count); unvalidated `params[:return_to]` and `request.referer` into `login_user`; `email_late` writing a PDF to disk inline; `I18n.locale` mutated mid-request without `ensure`; meta scopes `currencies` and `_setting_ecommerce`; `set_meta('_default', params[:options])` on coupons, tax rates, shipping and payment methods, read back with `get_option`; raw `object_class` string on `CamaleonCms::Meta`; **`CamaleonCms::Metas` on `ActiveRecord::Base` models** (`Cart`, `Order`, `ProductItem`: their `get_meta`/`set_meta` raise `NoMethodError` since 2.7.0 moved the memo helpers to `CamaleonRecord`, live-broken on master) |
| `camaleon_editor` | no | 2024-08 | **Unloadable as published** — includes `PluginCamaleonEditorPrivateHelper`, defined nowhere; all six declared hooks have no handler |
| `cama_subscriber` | no | 2024-06 | `admin_menu_insert_menu_before` with nested `items`; three `cama_send_email` calls with `from`/`cc_to` (array)/`template`/`layout_name`; `CamaleonCms::Site.class_eval`; `CamaleonCms::Metas` on its own model; `all_locales` in a route constraint. Also calls `Rails.application.secrets`, removed in Rails 7.2 |
| `camaleon_sitemap_customizer` | `~> 2.0` | 2022-01 | `on_render_sitemap` accumulating into all four skip lists and overriding `args[:render]` — matches the contract #1223 restored; six post/plugin hooks; ActiveJob ping |
| `camaleon_image_optimizer` | `~> 2.0` | **2025-07** | `before_upload` only — rewrites the file in place and rebinds `settings[:uploaded_io]`, **after** the content scan; re-fires on the crop path's re-entry into `upload_file` |
| `camaleon_lazy_loader` | `~> 2.0` | 2022-01 | Writes `response.body`; shares `@skip_lazy_loader` across hooks; reads `front_cache`'s private `@_plugin_do_cache`; binds `on_render_sitemap` with an arity-1 handler that ignores the payload |
| `camaleon_export_import` | no gemspec (drop-in folder) | 2016-09 | Heaviest consumer found: seven `class_eval` patches from `app_before_load`; writes `content`, `content_filtered`, `user_id`, `post_class` from uploaded JSON; `cama_tmp_upload(params[:url])` with no options, path round-tripped to the client; hard-codes the `object_class` string grammar in five places; `posts.destroy_all`/`nav_menus.destroy_all` on client flags |
| `camaleon-post-clone` | Gemfile, `>= 2.9.4` | 2026-09 | `deep_clone` + `save!` of a Camaleon Post, copying `content` verbatim, with `term_relationships` and `metas`, plus **`field_values` when its custom-fields option is on** (an association that Camaleon 2.8.0 renamed to `custom_field_values`: release 0.0.1 of the plugin raises when that option is on, and its master branch copies `custom_field_values`); `set_field_values(params[:field_options])` unfiltered; `add_custom_field_group`/`add_manual_field`; renders the Camaleon partial `camaleon_cms/admin/settings/custom_fields/render`; `get_valid_post_slug`, `String#translations`, `Hash#to_translate`, `PostDecorator#the_edit_url`; the `edit_post` hook appends raw HTML to `args[:extra_settings]` and the `plugin_options` hook a link to `args[:links]` |
| `camaleon_post_created_at` | **`>= 2.3.5`** (only explicit constraint) | 2016-11 | Reads the controller ivar `@post` inside `new_post`/`edit_post`; appends raw HTML to `args[:extra_settings]`; injects `post[created_at]` into core strong params |
| `camaleon-post-order-plugin` | no | 2019-12 | `list_post` hook calling `append_asset_libraries` + `cama_content_append`; `update_column('post_order')` direct on core posts; JS hard-coupled to the admin post-list DOM (`#posts-table-list`, `tr[data-id]`) |
| `cama_external_menu` | no | 2018-10 | `on_external_menu` sets `args[:parsed_menu] = false` — the entire access check, and it **fails open**; calls bare `current_user` and `.role` |
| `camaleon_oauth` | no | 2016-09 | Includes `SessionHelper`/`SiteHelper`/`HooksHelper` into `Object`; signs in via Doorkeeper `resource_owner_from_credentials` → `login_user_with_password` return value; identity read back through core's own `doorkeeper_token` branch. **Never assigns `@cama_current_user`** |
| `camaleon-spree` | commented out in gemspec | 2017-10 | Reopens `CamaleonCms::SessionHelper` to replace `cama_current_user` and the login/register/logout path helpers; `class_eval` on `FrontendController`, `AdminController`, `User`; redefines `CamaleonCms::PostDecorator`; injects its admin menu via `cama_content_prepend` + DOM selectors; `add_after_reload_routes`; needs `user_model: Spree::User` |
| `camaleon_admin_ajax` / `admin-ajax` | no | 2022-08 | **Unloadable as published** — `PluginCamaleonAdminAjaxPrivate` absent. Globally patches `ActionController::Redirecting#redirect_to`. Deep JS contract: `#admin_content[data-url]`, `#sidebar-menu`, `showLoading`/`hideLoading`, `I18n()`, and "response must not start with `<!DOCTYPE html>`". Calls `PluginRoutes.system_info_set`, absent from core |
| `cama_tinymce_template` | no | 2017-03 | No Ruby coupling at all; one `admin_before_load` → `append_asset_libraries`. Entire contract is the JS globals `tinymce_global_settings["settings"]`/`["setups"]` and `open_modal(...)` — documented in its README as the extension point for theme authors |
| `camaleon_cms_rating` | no | 2017-08 | `class_eval` `has_many :ratings` onto `CamaleonCms::Post`; own table, not metas; reads `static_system_info['user_model']` at load time. Ajax payload carries no `user_id` — rater derived server-side |
| `camaleon-download` | no | 2019-01 | `admin_menu_insert_menu_after`; `shortcode_add` with unescaped attribute interpolation; calls `CamaleonCmsLocalUploader.private_file_path`, **absent from core**; `return_to` on the login path; PostgreSQL-only (`jsonb`) |
| `cama_image_lightbox` | no | 2016-12 | `shortcode_add` from `app_before_load`; `append_asset_libraries` with `plugin_asset`; `String#cama_parse_image_version` |
| `cama-stripe-donation` | no | 2024-08 | `CamaleonCmsLocalUploader.private_file_path` with a Base64-decoded request parameter, then `send_file`; `current_plugin.get_option` from a view; `@plugin.get_option` from controllers; reopens `CamaleonCms::Site` |
| `camaleon-cms-language-editor` | no | 2020-09 | `plugin_asset_path` single-arg; reaches into `I18n.backend`'s private `translations` hash; writes to `params` from a view |

## Themes

| Repository | Last activity | Binds to |
|---|---|---|
| `cama-ecommerce-theme` (E Shop) | 2016-12 | `cama_menu_parse_items(nav_menu.children)` with implicit ordering; 48 `append_menu_item` calls on activation; `cama_current_user` decorated and undecorated; absolute `site_current_url` as `return_to`; JS globals `load_upload_image_field`, `cama_get_tinymce_settings` |
| `camaleon-cms-efashion` | 2016-09 | Live `select_eval` field created on activation (**now raises under the permission gate**); unguarded `nav_menus.find_by_slug('main_menu').children`; same JS globals |
| `camaleon-cms-shoppy` | 2016-07 | Live `select_eval`; `set_field_values(params[:field_options])` with no guard; 23 `current_theme.the_field` reads; assigns an ivar inside a view |

## Host applications

| Application | Camaleon | Shape | Notes |
|---|---|---|---|
| `camaleon_website` (camaleon.website) | 2.9.2 | **Wildcard-subdomain multisite**, 10 plugin gems pinned to git SHAs, 3 vendored plugins, 8 vendored themes | Runs `raise_on_open_redirects = false` with a comment waiting on a core `cama_site_check_existence` fix; `manifest.js` hard-codes gem asset logical paths, so asset renames break its build; four `class_eval` patches on `CamaleonCms::Site`/`User`; four `cama_send_email` call sites; a theme shortcode emitting a raw `<script>` |
| `florsan` (florsan.md) | 2.9.2 | Single site, **three locales (en/md/ru)**, one vendored theme, no plugin gems | Zero `CamaleonCms::` references and zero monkey patches — the cleanest consumer surveyed. System-level `on_uploader`/`uploader_aws_before_upload` hooks that share `@suppress_content_type` across the pair; `on_render_sitemap` mutating `lookup_context.formats`; no YAML locale files, all translations in the database |

## Hardening hazards

Changes that look free from inside this repository and are not:

- **Escaping admin menu titles** breaks `camaleon-ecommerce`'s Orders entry.
- **Filtering the menu `datas` value** must tolerate a pre-rendered single-quoted attribute string —
  the current filter truncates values at an embedded quote, which already breaks the engine's own
  Menus tooltip.
- **Requiring `cama_permitted_field_options`** breaks four plugins that pass raw params to
  `set_field_values`.
- **Restricting upload `formats` by default** breaks `cama_contact_form`'s file fields.
- **Validating `cama_tmp_upload` paths against `public/`** breaks `cama_contact_form`'s redisplay URL.
- **Making `hooks_run` dispatch off the controller** breaks seven plugins, one of them silently and
  one of them open (`cama_external_menu`).
- **Moving mail to a background job** breaks `camaleon-ecommerce`'s `email_late` PDF path and drops
  its mid-request locale.
- **Raising for a hook handler nothing defines** on the controller path (#1296), as views always have
  and controllers did through 2.9.2, breaks `camaleon-ecommerce`'s plugin **Upgrade** action: its
  manifest maps `on_upgrade` to `ecommerce_on_upgrade`, which no file defines, and 2.9.3 and 2.9.4
  skipped that silently. The plugin keeps working; only the upgrade action raises.
- **Renaming gem-side assets** breaks `camaleon_website`'s production precompile.
- **Host-checking `login_user`'s `redirect_url` and the session flows' `return_to`** (#1258) drops an
  off-site post-login/registration redirect. Surveyed consumers that feed these: `camaleon-ecommerce`
  (unvalidated `params[:return_to]`/`request.referer` into `login_user`) and `camaleon-download` (`return_to`
  on the login path); a same-site value like `cama-ecommerce-theme`'s `site_current_url` is unaffected, and
  `camaleon_website` (which runs `raise_on_open_redirects = false`) had a live off-site leak here, now closed.
  An intentional off-site destination is restored via the `redirect_allowed_hosts` option /
  `safe_redirect_hosts` hook, or a hook's `allow_external_redirect` — see `docs/security/permissions.md`.

- **Converting admin GET routes to PATCH/POST** (M6) is invisible to every surveyed consumer except
  **logout**, which five theme layouts (`cama-ecommerce-theme`, `efashion`, `shoppy`, and the two
  bundled themes), both host apps, and `camaleon_website`'s store plugin (`redirect_to
  cama_admin_logout_path`) reach over GET — two of them with `return_to:`. That is why
  `GET /admin/logout` stays routable and renders a POST confirmation instead of 404ing like the
  other converted paths; the confirmation carries `full`, `return_to` and `locale` through as
  scalars (a malformed hash-shaped parameter is dropped, not a 500), answers any requested format
  with HTML, and a stale-token POST re-renders it — so an odd ecosystem link degrades to an extra
  click, never an error page. `camaleon-spree` replaces the logout path helpers and is unaffected;
  `plugins/toggle` appears only in two plugins' localhost integration tests; the review round's
  `load_data` narrowing (theme sample-data import, GET dropped) has **no caller in core or any
  surveyed repository**. The theme generator now scaffolds the logout `button_to`, so newly
  generated themes start on the POST pattern. Follow-up 2's JS-coupled trio is equally invisible:
  nav-menu `item_delete` (now DELETE) is called only by core's own `nav_menu.js`; the legacy
  `widgets`/`widget_delete` routes (GET dropped, non-GET verbs and helpers kept) point at a
  controller deleted in 2015, and no surveyed repository references them or supplies the missing
  controller; `media/crop` (now POST-only) has **no caller anywhere** — the admin cropper POSTs
  `crop_url` to `media#actions`, and the only crop-adjacent ecosystem file is `camaleon_website`'s
  vendored `croppic.js`, never instantiated (and it would POST).

- **Correcting the media `is_public` semantics** (#1286) is invisible to every surveyed consumer:
  none reads `media.is_public` or `Site#public_media`/`#private_media` directly (the two plugins
  touching private media go through `CamaleonCmsLocalUploader.private_file_path`, and access
  control keys off the uploader mode, not the flag). An *unsurveyed* consumer reading them
  directly was getting inverted answers on every install since 2018 — after the
  `camaleon_cms:repair_media_visibility` run it gets correct ones, and a compensating inversion
  must be dropped (called out in `docs/upgrading-to-2.9.5.md`). The same change's hardening is
  behavior downstream can observe: `add_file` without `same_name: true` now renames on a
  storage-level collision even when no cache row exists; `objects(prefix)` returns an empty
  relation instead of `nil` for an unknown folder; `clear_cache` purges both visibility
  collections.

- **Requiring a CSRF token on `media#upload`** (M7) is invisible to every surveyed consumer: no
  repository POSTs to core's `media#upload` with its own transport. `camaleon_editor` reaches uploads
  through core's own `input_upload_field` → `upload_filemanager` → the same `uploadFile` instance, so
  the token fix (an `authenticity_token` form field on the multipart POST, since that transport
  bypasses jquery_ujs' ajax prefilter) covers it; the `file_upload` matches in `camaleon_website`'s
  store plugin and `florsan` are their own upload flows, not core's endpoint. Any external script
  that posted there without a token must now send one.

- **`set_field_values` deriving `custom_field_id` from the slug** (review follow-up) touches a public
  model API plugins may call directly. Each value row's `custom_field_id` now comes from the field
  the submitted slug names, not the caller-supplied `id`. A plugin passing the browser payload shape
  (`{group => {slug => {id:, values:}}}`) is unaffected — its `id` already matches the slug; only a
  caller that deliberately paired a slug with a *different* field's id sees a change (it gets the
  slug's field id). The plugin generator template now routes `field_options` through the same
  `cama_permitted_field_options` allow-list core uses, so freshly generated plugins no longer ship
  the pre-M8 unfiltered save.

- **Holding a post save's `meta[...]`/`options[...]` to the editor's choices** does not affect any
  surveyed consumer. The check covers only template and layout values (non-admins) and the keys the
  engine maintains (`_`-prefixed metas, `visits`, `comments_count`, `status_default`, `draft_status`);
  it also refuses a `meta`/`options` param that is not a set of fields (an array of pairs), which no
  editor form or surveyed consumer submits. Every other key is still stored as submitted, so these are
  unaffected:
  - `camaleon-cms-seo`'s `options[seo_*]` and `camaleon_sitemap_customizer`'s `options[hide_in_sitemap]`;
  - the `meta[product_specifications]` field in `cama-ecommerce-theme`, `camaleon-cms-efashion` and
    `camaleon_website`'s `e_shop`;
  - `camaleon_website`'s `sky`, `cv` and `camaleon_cms` themes, which write `default_template` on
    install — a server-side write, unaffected by a check on request params.

  A plugin that submits a post template or layout of its own must offer it through
  `post_get_list_templates`/`post_get_list_layouts` (a handler may add a plain name, a `[label, value]`
  pair, a pair followed by HTML attributes or a grouped list, exactly the shapes Rails' `select`
  renders; the check accepts the value the select would submit); no surveyed repository submits one.
  On post type create the hooks receive the post type under creation, never nil. The same offered-list
  check applies to a non-admin's post type `default_template`/`default_layout` in
  `PostTypesController`. `restore` now acts only on trashed posts and returns a non-publisher's
  `published` post as `pending` (a `draft_child` buffer comes back as a buffer); no surveyed
  repository calls it.

  Three further rules on the same save, none of which a surveyed consumer trips: a `meta`/`options`
  key must be an ASCII word (every surveyed field is one); a submitted `post[status]` must be one the
  editor offers (`published`, `pending`, `draft`); and `meta[summary]` is scanned like `content` for a
  user without `post_content_unfiltered_html` (a theme partial rendering `the_excerpt` through `raw`
  stays safe because what is stored passed the scan). The check now runs before the
  `create_post`/`update_post` hooks, so a hook that writes to the post runs only for an accepted save.

- **`set_metas`/`set_options` refuse a container that is not a set of fields** (a Hash or request
  parameters), raising `CamaleonCms::Metas::InvalidContainer`; `nil` and blank stay no-ops. Every
  surveyed caller (the bundled plugins, the generated plugin template, the themes' install hooks)
  passes a Hash or `params[...]`. A plugin controller under `AdminController` gets the flash-and-back
  handling for free.

- **`cama_t`'s English fallback** is looked up with the caller's `scope`, `separator`, `raise` and
  `throw` (as before 2.9.5) and without the interpolation values, so it is interpolated once; the
  options hash a caller passes is not modified.

- **Clearing `data_options`/`data_metas` once a save has written them** (#1299) is invisible to every
  surveyed consumer: none reads the accessors back after a save (`cama_subscriber` includes
  `CamaleonCms::Metas` on its own model and reads `get_option`; `camaleon-cms-seo`'s post type save
  handlers write with `set_multiple_options`). The same change removed the concern's
  `save_metas_options_skip` and `fix_save_metas_options_no_changed` hooks, which no surveyed
  repository overrides or calls.

- **Applying `get_meta`'s default per call, and memoizing in `set_meta` what a reload reads** (#1303)
  changes no surveyed code path that runs today. A read of a meta with no value (no row, or a stored null or
  `''`) used to return the default the instance's first read passed, with any in-place changes a caller made
  to it, and a value written with `set_meta` was handed back as the caller's object; each read now gets its
  own default and every read returns what a freshly loaded record reads. The path it would change is
  `camaleon-ecommerce`'s order-shipped email: `Admin::OrdersController#mark_shipped` calls
  `OrderDecorator#shipped!`, which writes `set_meta('consignment_number', code)`, and the email it sends
  right after takes `tracking_url` from `the_url_tracking`, which passes
  `object.get_meta("consignment_number")` to `String#gsub` behind a `rescue ''`, so an all-digit consignment
  number (USPS, FedEx) read back as an Integer on that instance would leave the tracking URL empty. The
  plugin's `Cart`, `Order` and `ProductItem` inherit `ActiveRecord::Base` and include `CamaleonCms::Metas`,
  whose memo helpers (`cama_fetch_cache` and the rest) only `CamaleonRecord` has had since 2.7.0, so their
  `get_meta` and `set_meta` raise `NoMethodError`, before this change and after it, and marking an order
  shipped fails before any email; once those models inherit `CamaleonRecord`, `.to_s` on that read keeps the
  tracking URL. The consumers that change a returned default in place keep it in a variable and write it
  back with `set_meta`: `camaleon_website`'s store plugin (`scores`, `downloads`) and notification plugin
  (`sites`), and `camaleon-ecommerce`'s shipping prices (`@prices`); none compares a read to the object it
  passed or reads its Symbol keys back on the writing instance, and every hash read from `get_meta` and
  changed is passed to `set_meta` again (the survey recorded for #1302). The one read that relied on an
  earlier read's default is `camaleon-ecommerce`'s deprecated `LegacyOrder`: `#payment_method` and
  `#payment` read `get_meta("payment")` with no default and raised on an order without that meta unless
  `shipping_method` had memoized `{}` first; they now raise either way, and `shipping_method` no longer
  raises after them. Nothing in the plugin calls these methods (its only reference to the class is the 2016
  order-data migration, which reads columns and `metas`), so those reads change no code path.
  `PostType#set_settings` and `Post#set_settings` now write every setting in one `set_options` call, which
  takes a Hash or request parameters, where they wrote one option per key of anything `each` yields pairs
  from; the one surveyed caller, `camaleon_website`'s CV theme, passes Hashes.
  `set_meta` raises when a validation or a callback of `CamaleonCms::Meta` refuses the row it updates or
  creates, where it returned as if the value were stored; no surveyed plugin, theme or host adds either to that model, which
  `camaleon-ecommerce` and `camaleon_website`'s store plugin name only as an association's `class_name`.
- **Confining the admin custom-field saves to the record's own field groups** (the `field_groups:`
  keyword of `cama_permitted_field_options` and `cama_custom_field_allowed_slugs`) changes no surveyed
  consumer. The only callers of the permit outside core are `camaleon-post-clone` PR #3 and plugins
  generated from the 2.9.3 or 2.9.4 template, both with the class alone (the template now passes the
  plugin's groups), and a class-only call keeps its 2.9.4 slug set: every group placed with that class,
  on any record and any site. Every caller's permitted payload now carries each slug's own field id in
  place of an id naming another field, and drops groups and entries sent as lists; a form's payload
  already names that id and sends hashes, so no surveyed caller sees it. The four plugins
  and themes that pass raw params to `set_field_values` never went through it. What changed is the core
  saves: a value a theme or plugin submitted through a core form for a record other than the one its group
  is placed on (a group on post type A, submitted with a post of post type B) was stored under the
  client-supplied field id and is dropped now. No surveyed repository does that; each registers its
  groups on the record whose form renders them (`theme.add_field`, `plugin.add_custom_field_group`,
  `post_type.add_field`). The nav menu item save moved from the `NavMenuItem` placement, which nothing
  writes, to the menu's `NavMenu` groups, so values placed through the settings form are stored again; no
  surveyed repository places nav menu groups in code. `set_field_values` gained an optional second
  positional argument, the groups to resolve slugs in; a keyword would have broken callers passing the
  payload as a braceless hash. Without it the lookup still goes through `get_field_groups`, which
  `camaleon-spree` overrides on `Spree::Product`, and `get_field_object` still returns a post type's
  posts' field, which `camaleon-ecommerce`, `camaleon-cms-efashion` and the e_shop theme read. That
  lookup now skips field groups: one sharing the slug, of a site whose id equals a searched group's id,
  was returned in place of the field, which no caller can have wanted.
- **Keeping a list of scalars under `values`** in `cama_permitted_field_options` (#1315) breaks no
  surveyed consumer. The helper dropped the list on 2.9.2 to 2.9.4, so a plugin from the 2.9.3 or 2.9.4
  generator template stores its checkboxes settings again. `camaleon-post-clone` PR #3 re-keys the list
  by index before the call, and that step still works. The plugin can remove the step when it requires
  `camaleon_cms` 2.9.5 or later. The plugins and themes that pass raw params to `set_field_values` always
  stored the list.
- **No filter for a list of hashes under `values`** in `cama_permitted_field_options` breaks no
  surveyed consumer, because no form sends that list. The item below gives the refusal of that list. The `my_slider` field of `cama-ecommerce-theme`,
  `camaleon-cms-efashion` and the `e_shop` theme of `camaleon_website` names its inputs
  `values[][title]`, `values[][descr]` and `values[][image]`. The admin JavaScript renames them to
  `values[<index>][title]` and the like, a hash that the helper keeps. A change of the `values` filter
  must keep a hash with any key there.
- **The refusal of a save with `values` that `cama_permitted_field_options` does not keep** breaks
  no surveyed consumer. The helper now raises `UnusableFieldValues` for a list that holds a hash or a
  list, or a non-empty scalar, under `values`, where it dropped them. It raises the same error for the entry
  of an allowed slug that is a non-empty scalar or a list. Before, it left that entry out of its
  result. `CamaleonCms::AdminController` answers the error with a flash and a redirect back, or a 422
  for an XHR without the `cama_ajax_request` param.
  - No surveyed form sends such `values` (the item above) or such an entry.
  - `camaleon-post-clone` PR #3 re-keys each list of `values` by index before the call. So only a
    non-empty scalar under `values`, and a non-empty scalar or a list as an entry, raise there. Its controller inherits
    `AdminController`.
  - A plugin from the 2.9.3 or 2.9.4 generator template calls the helper in a controller that
    inherits `AdminController`.
  - The plugins and themes that pass raw params to `set_field_values` do not call the helper.
- **Dropping a field-options entry under a key that names no allowed slug** (#1315) changes no surveyed
  consumer. On 2.9.2 to 2.9.4, Rails passed such an entry through the permit when a group held a
  numeric key. No form of a surveyed consumer sends that shape.
- **Permitting each field entry on its own** in `cama_permitted_field_options` (#1354) changes no
  surveyed consumer. For each payload that a form sends, the result is the same as before.
  - The helper no longer reports a group or a slug that it drops as an unpermitted parameter. No
    surveyed host sets `action_on_unpermitted_parameters` to `:raise`. `camaleon-cms-seo` sets it only
    in a spec of the category save, which posts no field options.
  - `camaleon-post-clone` PR #3 re-keys a list of values in the request parameters before the call,
    and keeps only the hashes of the result. Both steps still work.
- **The validation of the group number of a custom-field value** (#1318) changes no surveyed
  consumer for a group number that Camaleon stores. A valid group number is nil, or an integer from
  0 to 2147483647 (an Integer, or a String of 1 to 16 digits). Any other number raises
  `ActiveRecord::RecordInvalid`, also in a call with no values.
  - `camaleon_export_import` is the only consumer that passes a group number to `set_field_value`.
    It passes the stored number of an exported value, with no rescue. So the import of a value with a
    stored negative group number raises `ActiveRecord::RecordInvalid`. Only custom code stored such a
    number. The import of `cama_contact_form` calls the same helper.
  - Each consumer page that posts raw params to `set_field_values` renders the Camaleon form or
    holds no custom field. The form sends the index of the group.
  - The master branch of `camaleon-post-clone` copies the custom-field values of a post. A copy is
    validated as a new value. So the clone of a post with a stored negative group number raises
    `ActiveRecord::RecordInvalid`. Only custom code stored such a number.
- **`set_field_value` and `set_field_values` after #1318** change no surveyed consumer.
  - After an error, the record reads its stored values again. No consumer rescues an error of the
    two methods.
  - After `set_field_value`, a loaded `custom_field_values` association no longer holds the values
    that the call deleted.
  - Both methods need `custom_field_values` to be a `has_many` association. No consumer defines it
    as a plain relation.
- **`update_field_value` with an invalid group number** (#1337) changes no surveyed consumer. The
  method now raises `ActiveRecord::RecordInvalid` for such a number, as `set_field_value` does,
  except for a negative Integer. `camaleon-ecommerce` is the only consumer that calls it, with the
  default group number 0.
- **`get_field_value` and `get_field_values` with an invalid group number** (#1337) change no
  surveyed consumer. The two readers now read no value for an invalid group number, with two
  exceptions. A negative Integer down to -2147483648 still reads its group. A list of valid numbers
  and such negative Integers reads each group in the list. Each surveyed call reads the default
  group number 0.
- **`get_field_value` and `get_field_values` with a loaded `custom_field_values` association**
  (#1337) change no surveyed consumer. They now read a Symbol key (`:note`), a String of digits
  (`'1'`) and a list (`[0, 1]`). Before, they read no value there, where the database read the
  values. `camaleon-ecommerce` is the only consumer that passes a Symbol key:
  `ProductDecorator#price` and `#tax` read `:ecommerce_price` and `:ecommerce_tax`. No surveyed
  code reads them from a product with a loaded association. `camaleon-cms-shoppy` loads it with
  `get_field_values_hash`, after the price read of that page.
- **`get_field_value` and `get_field_values` with a key that is not a String or a Symbol** (#1337)
  change no surveyed consumer. With a loaded `custom_field_values` association, they now read an
  Integer key as its String (`5` as `'5'`), and each slug in a Range key. A Date key reads the slug
  that the connection quotes for it (`'2020-01-01'`). They also read the values
  of each key of a list there. Before, they read no value there, where the database read the
  values. Each surveyed call passes one String or one Symbol as the key.
- **`get_fields_grouped` with a Symbol key, an Integer key or a Range key** (#1337) changes no
  surveyed consumer. The method now gives the values of such a key under that key, where no group
  held them before. No surveyed consumer calls it. None calls the decorator methods
  `the_fields_grouped` and `the_field_grouped`, which read through it.
- **`set_field_values` with a plain Hash with String keys** changes no surveyed consumer. Each
  surveyed caller passes request parameters or the result of `cama_permitted_field_options`, which
  has indifferent access. `camaleon-cms-shoppy` and the `new` theme of `camaleon_website` pass the
  parameters. `camaleon-post-clone`, the generator template and each admin controller of Camaleon
  pass the result. No consumer passes a plain Hash with String keys. Neither payload can hold a String
  key and its Symbol twin, which the method now refuses.
- **Writing a TinyMCE editor's content back into its textarea outside a save** breaks `camaleon_editor`'s
  specs: the grid editor writes its export into the editor's textarea as raw HTML and its specs read it
  back as written, while TinyMCE hands content back in its own serialization (`rgb(255, 204, 0)` read back
  as `#ffcc00`). A saved post holds that serialization either way (TinyMCE writes it into the textarea on
  submit, and a draft save writes it first), so only the specs see the difference. Until #1310 the post
  editor's form comparison made that write every minute and whenever the leave prompt ran; it now only
  reads the editors. The TinyMCE blur handler in `admin/_data.js` still makes it: `tinymce.triggerSave()`
  writes every editor's textarea, the grid's included, whenever any editor loses focus. The plugin can
  remove the hazard by writing TinyMCE's serialization into the textarea itself.
- **Turning off the media filter of the text editors** (#1375) changes no surveyed consumer on its
  default branch. `cama_get_tinymce_settings` now sets `media_filter_html: false`, and no surveyed
  repository gives its own value. The editors of `cama_subscriber`, `camaleon-ecommerce`,
  `cama-ecommerce-theme`, `camaleon-cms-efashion`, the `sky` and `e_shop` themes of
  `camaleon_website` and the grid editor of `camaleon_editor` get the new default. The settings
  handler of `cama_tinymce_template` changes only `templates` and `content_style`. The merged
  `camaleon_editor` PR #30 (not yet released) puts back a protected part in the `data-mce-html`
  attribute of a media placeholder. With the filter off, that part comes back as it was written,
  also in an attribute value of the media content.
- **Removing event handlers and scripts from pasted markup** changes no surveyed consumer on its
  default branch. The filter is in the `setup` of `cama_get_tinymce_settings`, and no surveyed caller
  gives its own `setup`. `camaleon_editor` removes pasted scripts in its own `PastePreProcess`
  listener, which runs after the filter of Camaleon. Each adds its paste listener at `PreInit`, and
  the `setup` adds its `PreInit` listener first: TinyMCE runs the `setup` before the `AddEditor`
  listener of `camaleon_editor`. The filter of Camaleon removes each pasted `script` element, also
  in the content of a `video`, `audio` or `object` element. The listener of `camaleon_editor` then
  finds no `script` element.
- **The first-attribute filter of the text editors and the `data-mce-` refusal of the save scan**
  (#1386) change no surveyed consumer on its default branch. The `setup` of
  `cama_get_tinymce_settings` now wraps `clipboard.pasteHtml` of the paste plugin and
  `editor.parser.parse`. With the paste plugin, each `paste` listener that `editor.on` adds, and
  that runs after the one of the `setup`, gets a wrapper as `clipboardData`. A `paste` listener
  that `editor.dom.bind` adds to the body of the editor gets the wrapper too, when it runs after
  the listener of the `setup`. No surveyed repository adds a `paste` listener to a text editor,
  reads `clipboardData`, or calls `clipboard.pasteHtml`.

  `camaleon_editor` calls `editor.parser.parse` only for its page break, and that markup has no
  two attributes with one name. `camaleon_editor` writes `data-mce-style` and `data-mce-html` only
  as state of the editor, which a save does not store.

  TinyMCE reads some character references in another way than a browser, such as `&amp` with no
  `;`. The parse function writes such a reference again in a form that both read in the same way.
  A caller of `editor.parser.parse`, and a node filter, then get the value that a browser reads.
  A paste listener after the listener of Camaleon reads a paste with each such reference in
  that form.
  The page break of `camaleon_editor` holds no character reference.

  The filter of Camaleon is the first node filter of each element name. A node filter that a
  plugin adds with `editor.parser.addNodeFilter` runs after it. No surveyed repository adds such a
  filter on its default branch. The parser of an old TinyMCE 4, such as 4.7.4, cannot give its
  lists of node filters. The filter of Camaleon then runs after the node filters that TinyMCE
  added before it. A filter that a plugin adds at `PreInit` for an element name that the schema
  does not hold then runs before the filter of Camaleon.

  The `setup` also sets `allow_script_urls` to true, unless the settings of the page hold that
  name. The parser and the serializer of the editor then keep each URL value. The paste filter of
  `camaleon_editor` makes a parser with `editor.settings` for a paste that spells a script. That
  parser now keeps a script URL of such a paste. The paste filter of Camaleon and the paste
  plugin still remove it, unless a trusted role keeps the paste. No surveyed repository sets or reads `allow_script_urls` on its default
  branch.
- **Asking the author before a paste loses an item that can run code** breaks three examples of
  the suite of `camaleon_editor`. A grep of the local checkouts of plugins, themes and host apps
  ran on 2026-12-06. The suite of `camaleon_editor` ran against the branch on that date.
  - These editors get the dialog box. Their pages do not mark the field, so only an administrator
    gets the keep button there:
    - the editors of `cama_subscriber` and `camaleon-ecommerce`
    - the editors of `cama-ecommerce-theme` and `camaleon-cms-efashion`
    - the editors of the `sky` and `e_shop` themes of `camaleon_website`
    - the grid editor of `camaleon_editor`
  - `data-cama-paste-keep="true"` on a field, or on an element around it, is a contract. It gives
    each user of that page the keep button, which pastes the markup with no filter, and the
    editor rules of the next item. A plugin sets it only when its save stores markup that can run
    from that user. `tinymce_global_settings.paste_keep` is the value for an administrator.
  - The view helper `cama_paste_keep_attribute(record)` is a contract too. It writes
    `data-cama-paste-keep="true"` when the save scan trusts the user of the request for the markup
    of the record, else nothing.
  - No surveyed repository calls `mceInsertClipboardContent`, which now returns before the insert
    when the dialog box opens. None sets `paste_preprocess` or `paste_postprocess`.
  - A paste of plain text with the caret in a `pre` element goes in as text. The listener of
    Camaleon cancels that `PastePreProcess` event and inserts the text. A later paste listener
    gets the cancelled event, and the paste plugin sends no `PastePostProcess` event for that
    paste.
  - A paste with a block element goes into a `pre` element as lines. A paste listener after the
    listener of Camaleon reads those lines, with no tag of a block.
  - On a page with a `PastePostProcess` listener, a pasted `p` element can hold an inline element
    around a block. A paste listener after the listener of Camaleon reads that `p` element split at
    the block. For a trusted role, the block keeps a copy of the inline element, as a browser does.
    For a role that is not trusted, the block loses the inline element:
    `<p><a href="/x"><div>card</div></a></p>` gives `<div>card</div>`.
  - Each editor keeps an element open after a `/` directly before the end of its start tag, as
    a browser does. For a role that is not trusted, a paste listener after the listener of
    Camaleon reads a space after that `/`.
  - Markup that goes into a `pre` element keeps its white space when it holds no block element.
    A paste listener after the listener of Camaleon then reads a text that starts with
    `_cama-in-` in the place of each group of white space. A filter of `editor.parser` reads
    that text too. The content of the editor does not hold that text.
  - In a pasted `pre` element, such a text also stands for a line feed after a tag at the start of the
    element. A later paste listener and a `PastePostProcess` listener read that text. The insert of the
    paste holds the line feed.
  - For a role that is not trusted, a `pre` element that holds a `code` element has those texts
    too. A filter of `editor.parser` or `editor.serializer` reads them there. So does a
    `PreProcess` or `PostProcess` listener, in `e.node` and in `e.content`. The `GetContent`
    event and the result of `getContent` hold none.
  - `camaleon_editor` removes pasted scripts in a `PastePreProcess` listener after the listener of
    Camaleon. After the default choice, that listener reads the filtered markup, as before. After
    the keep choice, Camaleon inserts the paste as content, and that listener does not read it.
  - Three examples of `text_editor_scripts_spec.rb` of `camaleon_editor` paste a script as an
    administrator and read the content in the same call. The paste now waits for the dialog box, so
    they fail. The plugin must choose the default button in its paste helper. The examples are:
    - "takes the scripts out of pasted markup"
    - "takes out a pasted script that carries the id of a text editor, and leaves that editor in
      place"
    - "runs no handler of pasted markup"
- **Wider rules for the text editor of a trusted role** break five examples of `camaleon_editor`. One
  is on its `master` branch, and four are only on the branch of its open PR #32. The editor of an
  administrator, and of a role in a marked field, keeps each element, each attribute and each script
  URL (`text-editor-trusted-markup`).
  - The editors of the consumers of the item above get these rules for an administrator.
  - The four examples of PR #32 are in `text_editor_protect_spec.rb`. They give the editor of an
    administrator a tag that TinyMCE does not know, such as `<my-tag>` or `<x-y>`. They expect that
    the editor drops the tag. The editor now keeps it as an element and writes its end tag.
  - The example of `master` is in `text_editor_scripts_spec.rb`. It gives a page its own rule for the
    `script` element. Its name starts with "leaves a rule that a page's own lists hold for the script".
    The editor of an administrator now also keeps an attribute that the rule does not name.
  - The plugin must run these examples as a role with no trust, or expect the new content. The
    open PR #32 of `camaleon_editor` takes that change of its specs, and the change of its paste
    helper, after this change is on `master`.
  - The editor of a trusted role keeps an element with no content that has an attribute. An
    attribute that the editor does not write at a save does not count. An example is an attribute
    with a `data-mce-` name other than `data-mce-tabindex`. `camaleon_editor` tests
    with a `data-mce-kept-tag` attribute if the editor removes an element.
  - The editor of a trusted role keeps an attribute name with a character outside letters,
    digits, `_`, `:` and `-`, such as `@click`. A paste listener after the listener of Camaleon
    reads such an attribute under a name that starts with `data-cama-name-`. The paste listener
    of `camaleon_editor` reads no attribute name, and keeps those names.
  - The `PreProcess` and `PostProcess` events of that editor give those names too, in `e.node` and
    in `e.content`. So do the filters of `editor.parser` and `editor.serializer`. The `GetContent`
    event and the result of `getContent` hold the names of the author. So do the `BeforeSetContent`
    and `SetContent` events of the insert of a paste. They keep the `data-cama-name-` names only when
    the parser of TinyMCE reads the markup in another way with the names of the author.
  - An attribute filter that a plugin adds for such a name runs under the `data-cama-name-` name,
    and gets that name as its name argument. `camaleon_editor` adds a serializer filter for the
    name of each attribute that holds a protected part. Without this rule, it stored that part
    as an escaped comment.
  - In the editor of each role, a `wbr` element with a `data-cama-br` attribute follows a `br`
    element that has an attribute. The `PreProcess` and `PostProcess` events and the filters of
    `editor.serializer` give that `wbr` element. The result of `getContent` does not hold it.
    For a role that is not trusted, a filter of `editor.parser` also gets a comment that starts
    with `cama-br-` after such a `br` element.
  - The editor of a trusted role also puts other marks of its own into the markup that TinyMCE
    reads. Each mark holds a random value. The text `data-cama-type-` stands for the text
    `data-mce-type` in a start tag. The text `data-cama-empty-` is the value of an empty `href`
    or `src` attribute at a save. A text that starts with `_cama-ws-` stands for a group of white
    space in a `pre` element that holds a `code` element.
  - An element name can hold a character such as U+00A0. The parser and the serializer of that
    editor then get a name that starts with `cama-tag-`. The `PreProcess` and `PostProcess`
    events give that name, and so do the filters of `editor.parser` and `editor.serializer`. The
    document and the result of `getContent` hold the name of the author.
  - A `wbr` element with a `data-cama-indent` attribute stands beside a block in a `pre` or `code`
    element at a save. It also stands beside an element such as `title` or `style` in an `svg`
    or `math` element.
    Between two words, it stands beside a `script`, `style` or `title` element too.
  - Two more marks are comments. A comment that starts with `cama-space-` stands between
    white space and a block in a `pre` or `code` element. Between two words, it also stands
    between white space and an element that shows nothing, such as `script` or `meta`. A comment that
    starts with `cama-br-` stands after a `br` element with an attribute, before an end tag or a
    block.
  - The editor of a trusted role has two more comment marks. A comment whose text starts with `[CDATA[`
    has the mark `cama-comment-` before that text. A CDATA section in an element of HTML, which a browser
    reads as a comment, has that mark and then `of-section:`. A CDATA section of an `svg` or `math` element is a comment with the mark
    `cama-section-`. A `#comment` filter of `editor.parser` gets the first mark. The `PreProcess` event and
    a read with the `raw` format give both, and the stored content holds neither.
  - For a role that is not trusted, a text stands for the white space beside a `script`, `style` or
    similar element. That text starts with `_cama-gap-`. A paste listener after the listener of
    Camaleon reads it, and so does a filter of `editor.parser`. The document of that editor can still
    hold such an element, for example a `noscript` element. Beside it, the `PreProcess` and
    `PostProcess` events of each read give the text too. The stored content does not hold it.
  - In the document of the editor of each role, a `table` or `a` element with an empty
    `class` attribute has a `data-cama-class` attribute. A `pre` or `textarea` element whose
    markup has a line feed directly after its start tag has a `data-cama-lf` attribute. In the
    editor of a trusted role, a `div` element around a top-level inline element that holds a
    block has a `data-cama-block` attribute. There, a `p` element around a top-level `script`,
    `style`, `title`, `meta` or `param` element has a `data-cama-root` attribute.
  - The value of a mark of the editor is `cama-mark-` and then lower-case letters and digits. Each
    editor removes the marks at a save. An attribute of the author with another value stays, for
    example `data-cama-block="hero"`. When the editor must mark an element with such an attribute,
    the mark holds the value of the author after a colon.
  - An insert can leave an empty paragraph at the end of the content. In the document of the editor of
    each role, that paragraph has a mark in a `data-cama-rest` attribute. A save removes the mark. It
    also removes the paragraph while that is empty.
  - In the document of the editor of each role, a `template` element in a list has a mark in a
    `data-mce-bookmark` attribute. TinyMCE then reads the list as a list with content.
  - The marks of the editor are thus in six attributes: `data-cama-class`, `data-cama-lf`,
    `data-cama-block`, `data-cama-root`, `data-cama-rest` and `data-mce-bookmark`. The `PreProcess`
    event and the `raw` format of `getContent` hold the six marks. The `PostProcess` event and the
    default format hold none.
  - Into a paste, Camaleon writes only the `data-cama-block` mark. A paste listener after its listener
    reads that mark, and each `data-cama-` mark that the pasted markup already holds. A node filter of
    `editor.parser` reads the `data-cama-class`, `data-cama-lf` and `data-cama-block` marks. The editor
    writes the other three marks into the document after the parse.
  - A node filter of `editor.serializer` reads each of the six marks but `data-cama-lf`. The node
    filter of Camaleon for the `pre` and `textarea` elements runs first and removes that one.
  - TinyMCE runs the attribute filters of the serializer after its node filters. An attribute filter
    for the name of a mark reads no mark, because the filter of Camaleon for that name runs first. An
    attribute filter for another name, such as `class`, can read a mark of the same element.
  - Before each parse, Camaleon writes an attribute whose name starts with `data-cama-first-` into a
    `pre` start tag that another tag follows directly. Its own node filter removes the attribute in
    the same parse. That filter runs before a filter that a plugin adds in its `PreInit` listener,
    which thus reads no such attribute. A `PreInit` listener with the `prepend` argument runs earlier.
  - An insert and a paste run the `mceInsertContent` command of TinyMCE. During that command, Camaleon gives
    some elements around the caret an attribute whose name starts with `data-cama-insert-`. A
    `SetContent` listener can read it in the document. No save and no undo level holds it. Camaleon wraps
    the `execCommand` method of the editor, and removes the attribute there when the command fails.
  - Camaleon gives `editor.schema.getSpecialElements().script` an object with an `exec` method, in a
    `PreInit` listener of its `setup` function. TinyMCE and Camaleon call that method to find the end of
    the text of a script. In a later `PreInit` listener, `camaleon_editor` sets an object of its own. That
    object takes the place of the object of Camaleon. The object of `camaleon_editor`
    also reads a `</script>` after `<!--` and `<script` as text of the script. The object of
    `camaleon_editor` reads a script in an `svg` or `math` element as a script of HTML, and not as markup.
  - Camaleon also gives `editor.schema.getSpecialElements()` an object with an `exec` method for each other
    element with raw text, such as `title`, `style` and `textarea`. In an `svg` or `math` element, the object
    ends such an element where a browser ends it. `getSpecialElements` puts that object in the place of each
    `RegExp` that it finds, also one that a plugin sets later. The media plugin of TinyMCE sets one for `iframe`, `video`, `audio` and
    `object`. An object that a plugin sets stays as it is. For a role that is not trusted, the `RegExp` of an
    element that TinyMCE keeps as an element of HTML stays too, such as the one for `video`.
  - For a paste that holds the text `<script`, the paste listener of `camaleon_editor` writes the
    markup again with a parser of TinyMCE. That parser removes a last `br` element, also when it
    has an attribute.
  - Camaleon wraps the `undo`, `redo` and `extra` methods of `editor.undoManager` in each editor. While
    such a method writes an undo level, a `BeforeSetContent` listener of Camaleon can add a line feed at
    the start of a `pre` element. The `BeforeSetContent` listener of `camaleon_editor` runs before it,
    and reads the level as TinyMCE keeps it.
  - Camaleon also wraps the `add` method of `editor.undoManager`. When the author deletes the empty
    first line of a `pre` element, the last undo level holds an extra comment, `<!-- -->`, during that
    call. The `AddUndo` listener of Camaleon removes that comment. Thus a `BeforeAddUndo` listener after
    the listener of Camaleon can read the comment in `e.lastLevel.content`, and so can an `AddUndo`
    listener before it.
  - In the editor of a trusted role, Camaleon wraps the `execCommand` method of the document of the
    editor. Before a delete in content with two or more `style` or `link` elements, Camaleon adds an
    empty text node at the end of the body. Without that node, the delete can run without end in Chrome,
    and the tab does not respond.
  - Camaleon wraps the `normalize` method of `editor.selection` in each editor. TinyMCE calls that method
    after a key, a mouse click and a change of the focus. TinyMCE can put the caret into a node that shows nothing, such as a
    comment or a `style` element. In place of that, the caret now stays where it was.
  - Camaleon adds the rule `*[*]` to the schema of the editor, and not to the
    `extended_valid_elements` setting. `camaleon_editor` reads that setting, and one of its
    examples compares it.
  - No surveyed repository calls `editor.schema.addValidElements` (2026-12-14). Camaleon wraps
    that method and `editor.schema.getElementRule` in the editor of a trusted role. So each
    element keeps each attribute after such a call.
  - No surveyed repository calls `editor.schema.addValidChildren`,
    `editor.schema.addCustomElements` or `editor.schema.setValidElements` (2026-12-15). Camaleon
    wraps those three methods in the editor of a trusted role. So a call in a paste listener or in
    a node filter keeps its rules.
  - After a call of `setValidElements`, the editor of a trusted role still keeps each element and
    each attribute.
- **The text editor of a trusted role reads markup as a browser** breaks no surveyed example. The suite of
  `camaleon_editor` at `6a16e31` fails against this change only in four known examples (2026-12-17). The
  items "Asking the author before a paste" and "Wider rules for the text editor of a trusted role" name
  them.
  - `camaleon_editor` calls `editor.parser.parse` with the `insert` argument and no `selection` argument.
    In the editor of a trusted role, such a call now reads the markup as a browser reads it. This applies
    when TinyMCE and a browser read different elements in the markup, or text in different places. Before
    that call, the plugin puts each part that it protects from the editor into a comment.
  - A plugin that inserts or writes markup with wrong end tags gets the elements that a browser makes of
    it. An example is `<p>a <i>b</p><p>c</p>`, which now gives `c` in an `i` element.
- **The `CamaleonCms::MultipartEncodingGuard` middleware** (#1319) changes no surveyed consumer. It
  goes directly after `ActionDispatch::Executor` in the stack of each host. It answers a multipart
  request with a 400 when the param parser of Rack raises an encoding error. No surveyed consumer
  changes the middleware stack, is an API-only app, or sets a charset for a multipart part.
- **Answering a refused admin save with a 422 to an XHR** (#1335) changes no surveyed consumer. An XHR without
  the `cama_ajax_request` param gets the message as text and a 422 where it got a redirect and a flash.
  The XHR callers of an admin save that can be refused are both in Camaleon: the nav menu item
  settings modal and the draft save of the post editor. `camaleon_admin_ajax` sends `cama_ajax_request`
  with each form that it submits, so it keeps the redirect and shows the flash on the redirected page.
  `camaleon_editor` posts its grid templates by XHR, but that save renders its errors in the form and
  raises no refusal. The settings forms of `camaleon_cms_rating`, `camaleon_image_optimizer`,
  `camaleon_sitemap_customizer`, `camaleon-download`, `camaleon-spree` and `camaleon-post-clone`
  pass custom-field values through a submitted form.
- **Replacing each shortcode at its place** (#1345) changes no surveyed consumer. `do_shortcode` shows
  each output as written, and it does not search an output for a later shortcode.
  - `cama_contact_form`, `camaleon_editor`, `camaleon-download`, `cama_image_lightbox`,
    `cama-stripe-donation` and three themes of `camaleon_website` register shortcodes. No callback or
    shortcode template of them writes a backslash sequence or the text of another shortcode in its
    own code.
  - The `lightbox` callback of `cama_image_lightbox` reads `args[:shortcode_content]`. An enclosing
    shortcode still gets its inner text there, as written. No other callback or shortcode template
    of them reads it.
  - None of them calls the private `_cama_replace_shortcode`, which is gone.
  - The `grid_editor` callback of `camaleon_editor` returns the Hash of `append_asset_libraries`. Its
    marker still shows nothing, because a Hash output goes in as `String#sub` put it.
- **A shortcode with no closing tag gets no inner text** (#1345). This changes one surveyed consumer.
  The `lightbox` shortcode of `cama_image_lightbox` shows `args[:shortcode_content]`, or its `title`
  when that is `nil`. With no closing tag, it now shows its `title`, also after an enclosing
  shortcode. Before, it showed the inner text of that shortcode.
- **`cama_replace_codes` in one pass** (#1345) changes no surveyed consumer. It shows each value as
  written, and a value that holds another code keeps that code as text.
  - `cama_contact_form` gives it the values that a visitor sends, for the subject and the body of
    its e-mails. Such a value now shows as the visitor sent it.
  - `camaleon-ecommerce` gives it the data of an order with the `{` format. No partial that it
    renders into a value holds one of its codes.
- **`update_field_value` stores a value in the form that `set_field_value` gives one value**
  changes no surveyed consumer. A Hash, an Array or `ActionController::Parameters` is stored as
  one JSON value, and `true` or `false` as `"true"` or `"false"`. Before, a Hash or an Array was
  stored as its Ruby inspect String, and Parameters as the inspect String of its Hash. `true` or
  `false` was stored as `"t"` or `"f"`. The only surveyed
  caller is the `product_item_decorator.rb` of `camaleon-ecommerce`, which passes an Integer.
- **`set_field_value` gives each item of an Array its own order** breaks no surveyed consumer. The
  items get the order of the call and the next ones, so the reads give them in the order of the
  Array. One value keeps the order of the call.
  - `camaleon-cms-efashion`, `cama-ecommerce-theme` and the `e_shop` and `sky` themes of
    `camaleon_website` pass an Array to `save_field_value` with `clear` true. Their lists are now
    read in order.
  - `camaleon_export_import` is the only consumer that passes `clear: false`. It passes one stored
    value in each call, with the stored order of that value, so its orders do not change.

- **Drawing the routes on trial, and keeping the data of a transaction with its thread** (#1364)
  changes no surveyed code path that runs today. A grep of the 28 local checkouts of plugins, themes
  and host apps ran on 2026-11-22. It found no call of `PluginRoutes.reload`, `request_reload`,
  `reload_once`, `cache_variable` or `get_sites` outside specs. It found these bindings:
  - The suites of `cama_contact_form`, `camaleon-cms-seo`, `camaleon_editor` and
    `camaleon-post-clone` reset `PluginRoutes.@all_sites`, `PluginRoutes.@cache` and
    `CamaleonCms::Site.@main_site` before each example. The three names stay, and they stay the data
    that all threads share.
  - `camaleon_website` redefines `CamaleonCms::Site.main_site` in an initializer, to pin the site
    with the id 132, with the same memo, `@main_site`. `Site.forget_main_site` clears that memo, so
    the host method reads its site again too. A change of `main_site` that drops the memo breaks
    that host.
  - `camaleon-spree` reads `Cama::Site.main_site.get_languages` in a route initializer.
  - The route file of a plugin gem calls `Rails.application.routes.draw`. The trial does not load
    it: the trial loads only the three route files of Camaleon, which draw into
    `PluginRoutes.route_set`. A route file of a host app can mount an engine, and a mount changes
    the route set of that engine.
  - No checkout redefines `PluginRoutes.default_url_options`. The main site compares its stored
    slug with the host that the last reload read from that method. A redefinition that gives
    another host reloads the routes at each commit of a main site update.

- **Running a theme switch in one transaction** breaks no surveyed theme. A grep of the local
  checkouts of plugins, themes and host apps ran on 2026-11-23. Only Camaleon calls
  `site_install_theme`. These are the `on_active` and `on_inactive` hooks that a switch runs:
  - `cama-ecommerce-theme` and the `e_shop` theme of `camaleon_website` install `ecommerce`,
    `cama_subscriber` and `cama_contact_form`. `camaleon-cms-efashion` installs `ecommerce` and
    `cama_subscriber`. The `on_active` hook of `ecommerce` creates the post type `commerce`, with
    its options, a category and custom fields. The `on_active` hooks of the other two plugins write
    nothing.
  - The other themes write custom fields, menus, post types, posts and options. No hook writes a
    file, sends a mail or opens a transaction of its own.
  - A new post type draws the routes in the transaction of the switch. The `ecommerce` hook does
    this, and so do the `sky`, the `cv` and the `camaleon_cms` themes of `camaleon_website`.
  - The `store` plugin of `camaleon_website` and `cama_layer_slider` call `create_table` in their
    `on_active` hooks. No surveyed theme installs them. Both host apps run PostgreSQL, which rolls
    back DDL with the transaction.

## APIs with no surveyed consumer

Safe to change on the engine's own merits, citing this file: `update_or_create` / `update_or_create!`
/ `assign_or_new` / `ActiveRecordExtras`; `find_by_key`; `unassign_category` / `assign_tags` /
`unassign_tags`; `update_counters`; `cf_add_model`; `@_admin_menus`; `@cama_current_user` (no external
writer); `on_translation`; `render prefixes:`; `Widget::Assigned` discriminator literals; `user_model`
beyond the two read sites above; `SUSPICIOUS_PATTERNS` / `UNSAFE_EVENT_PATTERNS`; `post_type_list_taxonomy`
at any arity other than two; the post editor's JavaScript: `window.save_draft`, `App_post.save_draft_ajax`,
`App_post.save_draft` and `cama_init_post` (surveyed again for #1310: no repository above calls or wraps
them; three themes add a TinyMCE editor of their own inside `#form-post`, for product specifications,
which the post editor waits for, compares and saves like its own).

## Engine APIs called but missing

Consumers are already broken against master. Restoring any of these is a decision, not a bug fix:

- `CamaleonCmsLocalUploader.private_file_path` — `camaleon-download`, `cama-stripe-donation`. The
  latter passes a request-supplied path, so a naive restoration restores a traversal with it.
- `PluginRoutes.system_info_set` — `camaleon_admin_ajax`.
- `current_site.contact_forms` — `camaleon_oauth`; supplied by the `cama_contact_form` gem, not core.
