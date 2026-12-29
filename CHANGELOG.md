# Change Log

## Unreleased

- **Fix:** An element that went in at a caret in an `svg` or `math` element could break that element. The text editor of a trusted role now keeps an element of `svg` or MathML at the caret. In a `text` element of `svg`, it stores a format, a line break and a paragraph as `tspan` elements. [#1400](https://github.com/owen2345/camaleon-cms/pull/1400). [Upgrade notes](docs/upgrading-to-2.9.5.md#the-text-editor-of-a-trusted-role-keeps-an-element-that-goes-in-at-a-caret-in-an-svg-element).

- **Fix:** A script can insert markup that ends in an open script of an `svg` or `math` element. Such an insert could stop with an error, so the text editor now adds the missing end. For a trusted role, it also ends an open comment or CDATA section of such an element, and drops a tag with no end there. [#1400](https://github.com/owen2345/camaleon-cms/pull/1400). [Upgrade notes](docs/upgrading-to-2.9.5.md#a-text-editor-ends-a-script-where-a-browser-ends-it).

- **Fix:** A script or a paste can put markup in at a caret in an `svg` or `math` element. Such an insert could stop with an error and leave markers of TinyMCE in the content. The text editor of a trusted role now reads that markup as a browser reads it there. [#1400](https://github.com/owen2345/camaleon-cms/pull/1400). [Upgrade notes](docs/upgrading-to-2.9.5.md#a-text-editor-ends-a-script-where-a-browser-ends-it).

- **Fix:** An insert that ends in a tag with no end, such as `<a b="`, stored the character U+200B or stopped with an error. Each text editor now stores that tag as text. [#1400](https://github.com/owen2345/camaleon-cms/pull/1400). [Upgrade notes](docs/upgrading-to-2.9.5.md#a-text-editor-ends-a-script-where-a-browser-ends-it).

- **Fix:** An insert that ends in an open `template` element stored the character U+200B in that element. The text editor of a trusted role now adds the end tag of that element. [#1400](https://github.com/owen2345/camaleon-cms/pull/1400). [Upgrade notes](docs/upgrading-to-2.9.5.md#a-text-editor-ends-a-script-where-a-browser-ends-it).

- **Fix:** A text editor cut a script at the first `</script>` after `<!--` and `<script`, or at a tag such as `</scripts>`. The page then hid or changed the content after it. Each text editor with no rule of a plugin now ends a script where a browser ends it, also in an `svg` or `math` element. Correct a script that an earlier save cut. [#1400](https://github.com/owen2345/camaleon-cms/pull/1400). [Upgrade notes](docs/upgrading-to-2.9.5.md#a-text-editor-ends-a-script-where-a-browser-ends-it).

- **Fix:** In an `svg` or `math` element, a text editor ended a `title`, `style` or `textarea` element at an end tag in a comment. A save could then store a comment start with no end, and a page hid the content after it. Each text editor now ends such an element where a browser ends it. [#1400](https://github.com/owen2345/camaleon-cms/pull/1400). [Upgrade notes](docs/upgrading-to-2.9.5.md#a-text-editor-ends-a-script-where-a-browser-ends-it).

- **Fix:** In a `noscript` element of an `svg` or `math` element, a save wrote text such as `&lt;img&gt;` as a tag. Each text editor now keeps the text of such an element as written. Check content that an earlier save changed. [#1400](https://github.com/owen2345/camaleon-cms/pull/1400). [Upgrade notes](docs/upgrading-to-2.9.5.md#a-text-editor-ends-a-script-where-a-browser-ends-it).

- **Fix:** A browser reads each character after a `<plaintext>` tag as text. A text editor read that text as markup. After a save, a page showed changed tags and `</plaintext>` as text. Each text editor now stores that text in a `pre` element, with the limits of the upgrade notes. [#1400](https://github.com/owen2345/camaleon-cms/pull/1400). [Upgrade notes](docs/upgrading-to-2.9.5.md#a-text-editor-stores-the-text-of-a-plaintext-element-in-a-pre-element).

- **Fix:** After a save of a trusted role, a page could show the text of a hidden comment that starts with `[CDATA[`. That editor now stores such a comment as a CDATA section only where a page does not show it. Check content that an earlier save changed. [#1400](https://github.com/owen2345/camaleon-cms/pull/1400). [Upgrade notes](docs/upgrading-to-2.9.5.md#the-text-editor-of-a-trusted-role-keeps-a-comment-that-starts-with-cdata-hidden).

- **Fix:** A text editor read the tags after `<div><svg></div>` as SVG, although the `</div>` ends the `svg` element. The text after a tag such as `<section/>` then moved out of that element. Each text editor now reads those tags as HTML. [#1400](https://github.com/owen2345/camaleon-cms/pull/1400).

- **Fix:** In an `svg` element, a `foreignObject` element can hold a `p` element and then a block such as `<div>`. After such an element, the text editor of a role that is not trusted kept a part of a script text. That editor now removes the whole script. [#1400](https://github.com/owen2345/camaleon-cms/pull/1400).

- **Fix:** After content such as `<svg><title><title></title>`, the text editor of a trusted role read a `noscript` element as markup. A save could then make the text after the `svg` element bold. [#1400](https://github.com/owen2345/camaleon-cms/pull/1400).

- **Security bumps:** nokogiri 1.19.7 → 1.20.0 (GHSA-6hw9-9f4r-6qjx, GHSA-gqcm-cgjr-rj43, GHSA-m2m9-x8hc-cr69), mini_magick 5.4.1 → 5.4.2, nio4r 2.7.5 → 2.8.1, parallel 2.3.0 → 2.3.1, rbs 4.4.0 → 4.4.1, regexp_parser 2.13.4 → 2.14.0, rexml 3.5.2 → 3.5.3, rspec-rails 8.1.1 → 8.1.2, rubyzip 3.9.0 → 3.10.1, sqlite3 2.11.0 → 2.12.0, zeitwerk 2.8.3 → 2.8.4. Host apps keep the versions in their own lockfiles. Update nokogiri there too. [#1403](https://github.com/owen2345/camaleon-cms/pull/1403).

- **Tooling:** The `review-loop` skill now reads the `AGENTS.md` of a sibling checkout that has one. That file gives the conventions, the commands of the checks and the suite workflows of the checkout. Development-only. [#1402](https://github.com/owen2345/camaleon-cms/pull/1402).

- **Fix:** The text editor of a trusted role now reads markup with missing or wrong end tags as a browser reads it. A save thus stores what a page shows. A block in a paragraph can leave an empty line after a save. [#1394](https://github.com/owen2345/camaleon-cms/pull/1394). [Upgrade notes](docs/upgrading-to-2.9.5.md#the-text-editor-of-a-trusted-role-reads-markup-as-a-browser).

- **Fix:** A script can insert markup that ends in a `textarea`, `noscript`, `script` or `video` element with no end tag. A text editor then stored a `span` element with the ID `mce_marker` in that element. It now stores only the inserted markup. [#1394](https://github.com/owen2345/camaleon-cms/pull/1394).

- **Tests:** The specs of two Rake tasks now load Rake, so each spec file also passes when it runs alone. Development-only. [#1399](https://github.com/owen2345/camaleon-cms/pull/1399).

- **Security fix:** The development lockfile now uses rdoc 8.2.0, which resolves GHSA-f2h7-gh53-jh39 and GHSA-r7hm-9qmr-qfh4. It also uses Puma 8.2.1 and newer versions of the other outdated gems. `tinymce-rails` and `json` keep their versions. Host apps keep the versions in their own lockfiles. [#1398](https://github.com/owen2345/camaleon-cms/pull/1398).

- **Security fix:** The development lockfile now uses rubyzip 3.9.0, which resolves GHSA-fmhr-2h97-2qjq. Host apps keep the versions in their own lockfiles. [#1397](https://github.com/owen2345/camaleon-cms/pull/1397).

- **Tooling:** The review loop now also reports minor findings and bugs that are older than the branch. The loop can fix an older bug in the reviewed PR, and adds a changelog entry when users can see the change. Development-only. [#1396](https://github.com/owen2345/camaleon-cms/pull/1396).

- **Security bumps:** action_text-trix 2.1.19 → 2.1.21 (GHSA-3p5x-v65h-jx8c, GHSA-9hhj-54w9-5589). The same update also changes bigdecimal, crass, drb, erb, io-console, prism, rbs, reline and uri. Only the `Gemfile.lock` of this repository changes; a host app keeps the versions of its own lockfile. [#1395](https://github.com/owen2345/camaleon-cms/pull/1395).

- **Tooling:** The specs now test four behaviours of the text editor that no spec example covered. Some long comments in the JavaScript of the editor are now shorter. Development-only. [#1393](https://github.com/owen2345/camaleon-cms/pull/1393).

- **Fix:** A save of a custom field group no longer loses a new field at random. Before, two fields that an author added in one second sometimes got the same input names, and the server read them as one field. [#1392](https://github.com/owen2345/camaleon-cms/pull/1392).

- **Fix:** A paste of a list into a list item lost some content. A text editor now keeps a text directly in the pasted list, and a text or an image directly after it. [#1391](https://github.com/owen2345/camaleon-cms/pull/1391). [Upgrade notes](docs/upgrading-to-2.9.5.md#a-paste-of-a-list-into-a-list-item-keeps-its-content).

- **Fix:** In a text editor, an undo now brings back a deleted empty first line of a `pre` element. [#1391](https://github.com/owen2345/camaleon-cms/pull/1391). [Upgrade notes](docs/upgrading-to-2.9.5.md#a-text-editor-wraps-three-more-methods).

- **Tooling:** The spec jobs of CI now install ImageMagick without the Microsoft package source, because an error of that source stopped a job. A job now tries the install up to five times. Development-only. [#1390](https://github.com/owen2345/camaleon-cms/pull/1390).

- **Docs:** The agent documents now ask for an OpenSpec change only for a public contract, the security policy or a cross-cutting design. They limit the number of scenarios and the length of a `design.md`, and they say when to delete archived changes. Development-only. [#1389](https://github.com/owen2345/camaleon-cms/pull/1389).

- **Feature:** Before a paste with an event handler, a script or another item that can run code, a text editor now asks the author. A role that the save scan trusts for the field can keep the paste. The editor of such a role now keeps all markup. [#1384](https://github.com/owen2345/camaleon-cms/pull/1384).
  - Upgrade notes: [paste](docs/upgrading-to-2.9.5.md#a-text-editor-asks-before-a-paste-with-code), [editor](docs/upgrading-to-2.9.5.md#the-text-editor-of-a-trusted-role-keeps-all-markup).

- **Fix:** A text editor no longer removes an empty first line of a `pre` or `textarea` element at a save. [#1384](https://github.com/owen2345/camaleon-cms/pull/1384). [Upgrade notes](docs/upgrading-to-2.9.5.md#a-text-editor-keeps-a-line-feed-at-the-start-of-a-pre-element).

- **Fix:** Plain text, and markup with no block element, now keep their lines and indents at a caret in a `pre` element. Pasted markup with a block element, such as a code block of a page, now goes into a `pre` element as lines. [#1384](https://github.com/owen2345/camaleon-cms/pull/1384). [Upgrade notes](docs/upgrading-to-2.9.5.md#a-paste-of-plain-text-into-a-pre-element-keeps-its-lines).

- **Fix:** A text editor now keeps an element open after a `/` before the end of its start tag, as a browser does. So `<i class="fa" /> Done` keeps its text in the `i` element at a save. [#1384](https://github.com/owen2345/camaleon-cms/pull/1384). [Upgrade notes](docs/upgrading-to-2.9.5.md#a-text-editor-keeps-an-element-open-after-a-slash-in-its-start-tag).

- **Fix:** A text editor no longer removes a `br` element with an attribute at the end of a block, such as `<br style="clear: both">`. [#1384](https://github.com/owen2345/camaleon-cms/pull/1384). [Upgrade notes](docs/upgrading-to-2.9.5.md#a-text-editor-keeps-a-last-br-element-that-has-an-attribute).

- **Fix:** A list command now puts a link or a text that stands directly in a list into an `li` element. The Tab, Enter, Backspace and Delete keys do the same. Before, a link lost its tag in the editor of a trusted role. A text or a comment stopped most list commands with an error. [#1384](https://github.com/owen2345/camaleon-cms/pull/1384). [Upgrade notes](docs/upgrading-to-2.9.5.md#a-list-command-keeps-a-child-of-a-list-that-is-no-list-item).

- **Fix:** A text editor now keeps each line feed and indent after a `code` element in a `pre` element, for each role. Before, TinyMCE made one space of each group of white space there, at each read and at each save. [#1384](https://github.com/owen2345/camaleon-cms/pull/1384). [Upgrade notes](docs/upgrading-to-2.9.5.md#a-text-editor-keeps-the-lines-after-a-code-element-in-a-pre-element).

- **Fix:** A text editor no longer stores an empty line after a horizontal line that the author inserts at the end of the last paragraph. The same applies to each other inserted block with no text. After an insert at its end, a paragraph now keeps its `id` attribute. [#1384](https://github.com/owen2345/camaleon-cms/pull/1384). [Upgrade notes](docs/upgrading-to-2.9.5.md#a-text-editor-stores-no-empty-line-after-an-inserted-block).

- **Fix:** A text editor no longer joins the two words beside a `script` or `style` element that it removes. So a paste of `a<script>x()</script> b` gives `a b`, and not `ab`. [#1384](https://github.com/owen2345/camaleon-cms/pull/1384). [Upgrade notes](docs/upgrading-to-2.9.5.md#a-text-editor-keeps-the-space-beside-a-script-or-style-element).

- **Developer tooling:** A commit that changes only the descriptions of specs now runs the lint alone, as a comment-only commit does. `AGENTS.md` "Verify before pushing" says so. [#1384](https://github.com/owen2345/camaleon-cms/pull/1384).

- **Tooling:** A Claude Code hook now asks for the clarity check of `docs/ai/prose.md` at the end of a turn. It asks the first time that a session ends a turn on a branch with Markdown changes. It asks again when the Markdown files of the branch changed since the last run of that session on that branch. The prose standard now asks for British English, and it states four more rules of ASD-STE100. Development-only. [#1387](https://github.com/owen2345/camaleon-cms/pull/1387).

- **Security fix:** The save scan now refuses each `data-mce-` attribute for a role that it does not trust. It refuses a `data-*` or `aria-*` name with a dot, and a tag or a value that TinyMCE reads in another way than a browser. Before, a later save by an administrator in a text editor stored a script, a handler or a `javascript:` link. A text editor now keeps the first of two attributes with one name, and removes no URL value. [#1386](https://github.com/owen2345/camaleon-cms/pull/1386).
  - [Upgrade notes](docs/upgrading-to-2.9.5.md#a-data-mce--attribute-a-name-with-a-dot-or-a-value-that-the-editor-splits-is-refused-at-save).

- **Bug fix:** A text editor now reads each character reference as a browser reads it. Before, a save stored `title="Tom &amp Jerry"` as `title="Tom &amp;amp Jerry"`, and `it&#8217s` lost its `s`. [#1386](https://github.com/owen2345/camaleon-cms/pull/1386).
  - [Upgrade notes](docs/upgrading-to-2.9.5.md#a-text-editor-reads-a-character-reference-as-a-browser-reads-it).

- **Security fix:** A paste into a text editor now loses its `on*` attributes, scripts, comments, script URLs and `srcdoc` and `data-mce-` attributes. It also loses `base` elements, `meta` refreshes, raw text elements that hold `<` and `data:` URLs in `use` elements. Before, a pasted handler ran in the editor. Authored content does not change. [#1381](https://github.com/owen2345/camaleon-cms/pull/1381).
  - [Upgrade notes](docs/upgrading-to-2.9.5.md#a-paste-loses-its-event-handlers-and-scripts).

- **Security fix:** The development lockfile now uses Rack 3.2.9, which fixes three Rack advisories, and current releases of other gems. The CI gemfiles now need cancancan 3.7.1 and Puma 8.1.4 or later. Development-only: a host app keeps the versions of its own lockfile. [#1383](https://github.com/owen2345/camaleon-cms/pull/1383).

- **Docs:** The ecosystem note on the media filter now records the check of `camaleon_editor` PR #30 with the filter off. No behavior change. [#1376](https://github.com/owen2345/camaleon-cms/pull/1376).

- **Bug fix:** The text editors no longer filter the content of a `video`, `audio`, `iframe` or `object` element. Before, the editor removed `script`, `noscript` and `svg` tags and `on*` attributes there, and wrote `style` values and tag names again. [#1375](https://github.com/owen2345/camaleon-cms/pull/1375).
  - [Upgrade notes](docs/upgrading-to-2.9.5.md#the-text-editors-keep-the-content-of-a-media-element).

- **Tests:** The theme settings spec now waits for the new page after a submit, so it no longer reads a stale editor frame. Development-only. [#1374](https://github.com/owen2345/camaleon-cms/pull/1374).

- **Bug fix:** The text editors no longer change `<p></p>` to `<br />` in the text of a script, a comment or a CDATA section. The same applies to the content of a `noscript`, `noframes`, `iframe`, `video`, `audio` or `object` element, and to content that the `protect` setting keeps. An empty paragraph elsewhere still becomes a `<br />`, as before. [#1373](https://github.com/owen2345/camaleon-cms/pull/1373).

- **Docs:** The README now says that the TinyMCE Template Integration plugin parses all editor content with jQuery in the admin page. An event handler in the content then runs there. No behavior change. [#1372](https://github.com/owen2345/camaleon-cms/pull/1372).

- **Bug fix:** A drag of a repeatable field group, or of a field value, now sets up each text editor of the dragged item again. Each one keeps its own settings, and an inline text editor stays. Before, a plugin element between the panel of a text editor and its field left that editor broken. Camaleon also set up text editors on other elements. A new text editor field now always gets its text editor. [#1370](https://github.com/owen2345/camaleon-cms/pull/1370).

- **Security fix:** The upload scan now reads the DTD of an SVG, XHTML, XML or XSL file. It refuses unsafe DTD content, an external entity and an entity bomb. It also refuses a fatal XML error, an `xml-stylesheet` instruction and the XSLT namespace. In a URI scheme, it reads a named reference such as `&colon;`. It reads an HTML file as a browser parses it, and it refuses a `select` element there. [#1369](https://github.com/owen2345/camaleon-cms/pull/1369).
  - [Upgrade notes](docs/upgrading-to-2.9.5.md#the-upload-scan-reads-the-content-of-a-dtd) and the four sections after them.

- **Tooling:** The checked-in OpenSpec agent files are regenerated with OpenSpec 2.2.0, which gives `openspec-*` skills in place of the `/opsx:*` commands. The OpenSpec requirements are shorter, so `openspec validate --strict` passes again. Development-only. [#1368](https://github.com/owen2345/camaleon-cms/pull/1368).

- **Bug fix:** A theme switch whose hook raises now rolls back, and the site keeps its old theme. Before, the site kept the key of the new theme, and the front page could fail. A switch that fails the route trial rolls back too. [#1366](https://github.com/owen2345/camaleon-cms/pull/1366).
  - [Upgrade notes](docs/upgrading-to-2.9.5.md#a-theme-switch-that-fails-rolls-back).

- **Tooling:** The browser specs now pass on Chrome 158, which refuses the call that Capybara 3.40.0 sends to clear the cookies after each example. Development-only. [#1367](https://github.com/owen2345/camaleon-cms/pull/1367).

- **Bug fix:** A refused site settings save now stores nothing, and a route file that raises an error no longer removes the app routes. [#1364](https://github.com/owen2345/camaleon-cms/pull/1364).
  - **Breaking change:** a post type draws the routes for a new slug or a delete after its commit.
  - Upgrade notes: [refused save](docs/upgrading-to-2.9.5.md#a-refused-site-settings-save-stores-nothing), [trial draw](docs/upgrading-to-2.9.5.md#a-reload-of-the-routes-draws-them-on-trial-first).

- **Security fix:** The development lockfile moves puma to 8.1.2, which the Audit job of CI refused at 8.1.1 for two advisories. The gemspec does not change, so a host app updates puma in its own bundle. Development-only. [#1365](https://github.com/owen2345/camaleon-cms/pull/1365).

- **Bug fix:** A draft save of the post editor that Camaleon refuses for a custom-field value now stores nothing. Before, it left a draft row, and each later draft save of a new post stored one more row. [#1363](https://github.com/owen2345/camaleon-cms/pull/1363).
  - [Upgrade notes](docs/upgrading-to-2.9.5.md#a-refused-draft-save-stores-nothing).

- **Bug fix:** Camaleon now refuses an admin save, with a message, when custom-field `values` have a shape that it cannot read. It also refuses a non-empty scalar or a list as a field entry. Before, such `values`, or such an entry beside a valid entry, removed the stored values of that field, and the save reported success. [#1357](https://github.com/owen2345/camaleon-cms/pull/1357).
  - [Upgrade notes](docs/upgrading-to-2.9.5.md#a-save-with-custom-field-values-in-an-unknown-shape-is-refused).

- **Bug fix:** A theme is now the current theme while its `on_active` hook runs. Before, an install in the admin panel left the old theme as the current theme. A hook that the handler fired, such as `plugin_ecommerce_after_install`, went to the old theme. [#1362](https://github.com/owen2345/camaleon-cms/pull/1362).
  - [Upgrade notes](docs/upgrading-to-2.9.5.md#a-theme-is-the-current-theme-in-its-on_active-hook).

- **Bug fix:** On a site create, the theme of the site now gets the hooks of the default plugin installs. Before, the installer sent them to the default theme when the operator selected another theme. [#1362](https://github.com/owen2345/camaleon-cms/pull/1362).
  - **Breaking change:** a site create runs no `on_inactive` hook, and it no longer calls `site_install_theme`.
  - [Upgrade notes](docs/upgrading-to-2.9.5.md#a-site-create-gives-its-hooks-to-the-theme-of-the-site).

- **Bug fix:** An install of a theme that is not installed is now refused before it changes the site. Before, it stored the theme, and the frontend of the site failed. The installer also raised `NoMethodError`, left a half-installed site and did not show the admin password. A site create also refuses such a default theme. [#1362](https://github.com/owen2345/camaleon-cms/pull/1362).
  - [Upgrade notes](docs/upgrading-to-2.9.5.md#an-install-refuses-a-theme-that-is-not-installed).

- **Bug fix:** The theme page of the admin panel now shows its notice after a theme install. [#1362](https://github.com/owen2345/camaleon-cms/pull/1362).

- **Bug fix:** When the installer form shows again, it now keeps the domain that the operator typed and the theme that the operator selected. Before, it showed the domain of the request and the first theme. [#1362](https://github.com/owen2345/camaleon-cms/pull/1362).

- **Developer tooling:** The Markdown gate of the review loop now counts each paragraph that a change touches, with its context lines. Before, it did not report a paragraph that an edit took past six sentences. It also refuses a code fence line that a hunk adds or keeps, when the hunk does not start at line 1. [#1361](https://github.com/owen2345/camaleon-cms/pull/1361).

- **Docs:** The OpenSpec spec `ecosystem-cross-testing` now holds the requirements of the check that each enrolled ecosystem member runs against Camaleon `master`. No behavior change. [#1360](https://github.com/owen2345/camaleon-cms/pull/1360).

- **Security:** The development Ruby moves to 3.4.13 in `.tool-versions`, because Ruby 3.4.12 and earlier has CVE-2026-132825. The development lockfile moves Brakeman to 8.1.1, which adds a check for that advisory, and the CI workflows move `ruby/setup-ruby` to v1.343.0. The gemspec does not change. Development-only. [#1359](https://github.com/owen2345/camaleon-cms/pull/1359).

- **Docs:** The agent documents now describe the check that each enrolled ecosystem member runs against Camaleon `master`, on its own pull requests and pushes. No behavior change. [#1358](https://github.com/owen2345/camaleon-cms/pull/1358).

- **Docs:** A comment and an OpenSpec requirement now say why an admin custom-field save drops a `values` list that holds a hash. No form sends that list. No behavior change. [#1356](https://github.com/owen2345/camaleon-cms/pull/1356).

- **Tooling:** The request spec of an admin form with a malformed `field_options` now sends a list param, a list group and a scalar field entry. The post form and the category form get each shape. Each example of a malformed shape checks that the form rendered its custom fields. Development-only. [#1355](https://github.com/owen2345/camaleon-cms/pull/1355).

- **Bug fix:** An admin save now stores the custom fields that its form posts beside a field with a numeric slug, such as `2020`. Before, the save dropped those fields, and on 2.9.2 to 2.9.4 it removed their stored values. [#1354](https://github.com/owen2345/camaleon-cms/pull/1354).
  - [Upgrade notes](docs/upgrading-to-2.9.5.md#a-field-with-a-numeric-slug-no-longer-removes-the-values-beside-it).

- **Bug fix:** A save in the admin no longer moves the values of a repeatable custom field group to other group numbers. Before, an instance with no stored value, such as an unchecked checkbox, or a deleted instance moved the later instances to lower numbers. [#1353](https://github.com/owen2345/camaleon-cms/pull/1353).
  - [Upgrade notes](docs/upgrading-to-2.9.5.md#a-repeatable-field-group-keeps-its-group-numbers-in-the-editor).

- **Bug fix:** `set_field_value` and `save_field_value` now give each item of an Array its own order, so the items are read in the order of the Array. Before, PostgreSQL and MySQL could read them in any order. [#1352](https://github.com/owen2345/camaleon-cms/pull/1352).
  - [Upgrade notes](docs/upgrading-to-2.9.5.md#set_field_value-stores-the-items-of-an-array-in-order).

- **Security fix:** The save of a custom field value now scans every field kind for an untrusted author. `settings` and `custom_fields` now trust a role for the fields outside posts, and `theme_settings` for theme fields. The `content_shortcodes` gate now also finds a shortcode that a translation or a JSON member of a value shows. A shortcode output, a `cama_replace_codes` value and a menu item name now show as written. [#1345](https://github.com/owen2345/camaleon-cms/pull/1345).
  - **Breaking change:** an untrusted author is refused markup outside the content allowlist in any field. In a URL value, a quote or whitespace before its end is refused too.
  - [Upgrade notes](docs/upgrading-to-2.9.5.md#a-custom-field-value-of-every-kind-is-scanned-at-save).

- **Bug fix:** A role without `content_shortcodes` can save a post or another owner whose field value holds a shortcode of an administrator. This holds while the role leaves that value unchanged. A changed value is still checked. [#1351](https://github.com/owen2345/camaleon-cms/pull/1351).

- **Security fix:** The content scan now also reads each translation of a value. A role without `post_content_unfiltered_html` is refused content when one of its translations fails the scan. `rake camaleon_cms:security:scan_content` lists such stored values. [#1348](https://github.com/owen2345/camaleon-cms/pull/1348).

- **Performance fix:** The markup scan of a saved value with many translated blocks is now fast. Before, a value with 20,000 translation markers took about 27 s to scan. The scan now refuses a value that its parser cannot read, such as one nested deeper than 400 elements. Before, its save gave a server error. [#1350](https://github.com/owen2345/camaleon-cms/pull/1350).
  - [Upgrade notes](docs/upgrading-to-2.9.5.md#content-past-the-limits-of-the-markup-parser-is-refused).

- **Performance fix:** The create of a site in the admin panel now draws the routes 3 times, not 8 times. The delete of a site draws them one time, not 3 times. With the new `PluginRoutes.reload_once` and `PluginRoutes.request_reload`, plugin code can draw the routes one time for the changes of a block. [#1349](https://github.com/owen2345/camaleon-cms/pull/1349).
  - [Upgrade notes](docs/upgrading-to-2.9.5.md#a-site-create-draws-the-routes-less-often).

- **Bug fix:** A host model named like a Camaleon model, such as `Post`, is no longer the `owner` of a Camaleon meta or custom-field row. The `owner` of a widget meta no longer raises `NameError`. The save of a custom-field value now touches the record that `owner` gives, also a widget, a plugin record or a host record. The lookup of a name with `::`, or with no Camaleon model, does not change. [#1346](https://github.com/owen2345/camaleon-cms/pull/1346).
  - [Upgrade notes](docs/upgrading-to-2.9.5.md#a-short-owner-name-resolves-to-the-camaleon-class).

- **Bug fix:** A reload of the routes, for example after the save of a post type, now waits until the requests that run are done. Before, a request on another thread could get a 500. [#1347](https://github.com/owen2345/camaleon-cms/pull/1347).
  - [Upgrade notes](docs/upgrading-to-2.9.5.md#a-reload-of-the-routes-waits-for-the-requests).

- **Tooling:** The browser specs now run on the Chrome of the CI runner, not on Chrome for Testing 125. Development-only. [#1347](https://github.com/owen2345/camaleon-cms/pull/1347).

- **Bug fix:** After a failed save, the admin form shows the custom-field values that the admin submitted. Before, the form of a new record checked each default checkbox option again, also one that the admin unchecked. A repeat group also showed one instance for each instance of another repeat group, and lost the order that the admin gave its instances. The next save stored these values. [#1342](https://github.com/owen2345/camaleon-cms/pull/1342).

- **Security fix:** The development lockfile moves puma to 8.1.1, which the Audit job of CI refused at 8.0.2 for advisories. The gemspec does not change, so a host app updates puma in its own bundle. Development-only. [#1344](https://github.com/owen2345/camaleon-cms/pull/1344).

- **Security fix:** A link can no longer put custom-field values into an admin form. The image field preview no longer runs markup from its URL. [#1343](https://github.com/owen2345/camaleon-cms/pull/1343).
  - **Breaking change:** an admin form that opens through a GET request no longer shows the `field_options` values of its query.
  - [Upgrade notes](docs/upgrading-to-2.9.5.md#a-get-request-shows-the-values-of-the-record-in-the-custom-field-form).

- **Security fix:** A link can no longer run markup in the admin panel through the `tags` param of the post form. The same holds for the `folder` and `dimension` params of the media manager. [#1343](https://github.com/owen2345/camaleon-cms/pull/1343).
  - [Upgrade notes](docs/upgrading-to-2.9.5.md#the-admin-javascript-shows-a-value-as-text).

- **Security fix:** Each page and each write of the custom field groups now checks the `custom_fields` permission, also the `reorder` action. The Settings menu shows its Custom Fields item only to a role with that permission. [#1343](https://github.com/owen2345/camaleon-cms/pull/1343).
  - **Breaking change:** a role with no `custom_fields` permission now gets a redirect to the dashboard from these pages.
  - [Upgrade notes](docs/upgrading-to-2.9.5.md#the-custom-field-group-pages-check-the-custom_fields-permission).

- **Tooling:** A failed spec job of CI now keeps the page captures of the failed examples and the test log as an artifact. `AGENTS.md` now gives the threat model of Camaleon. A change of comments in code files now runs the lint alone. Development-only. [#1343](https://github.com/owen2345/camaleon-cms/pull/1343).

- **Bug fix:** The image editor of the media manager now starts for a `dimension` param with no digit. The Preview and View links of the post form now hold a slug with `?` or `#` in its percent-encoded form. A right click in the tag editor now deletes an open tag with no text. The media list now writes its file data with the HTML escape. The `I18n` function of the admin JavaScript now reads a value as text. [#1343](https://github.com/owen2345/camaleon-cms/pull/1343).
  - [Upgrade notes](docs/upgrading-to-2.9.5.md#the-admin-javascript-shows-a-value-as-text).

- **Bug fix:** The admin panel now shows a tag name, a slug, and the name and the URL of a file as text. The field group form shows a category name as text. The Upload Image link of the post form now works for an image option with a quote. [#1343](https://github.com/owen2345/camaleon-cms/pull/1343).
  - [Upgrade notes](docs/upgrading-to-2.9.5.md#the-admin-javascript-shows-a-value-as-text).

- **Performance:** `set_field_value` and `set_field_values` no longer run `SELECT 1` in a transaction of the caller. [#1341](https://github.com/owen2345/camaleon-cms/pull/1341).

- **Bug fix:** `update_field_value` stores a value as `set_field_value` does, and loaded custom-field values hold it. Custom-field writers work without `Metas`. Parameters in a Hash or an Array become JSON objects. [#1339](https://github.com/owen2345/camaleon-cms/pull/1339).
  - [Upgrade notes](docs/upgrading-to-2.9.5.md#update_field_value-stores-a-value-as-set_field_value-stores-one-value), [Parameters](docs/upgrading-to-2.9.5.md#parameters-in-a-hash-or-an-array-are-stored-as-json-objects).

- **Tooling:** The spec suite now clears the Draper view context before each example. Before, a model spec that ran after a mailer spec failed with `NoMethodError` on a frontend helper. Development-only. [#1338](https://github.com/owen2345/camaleon-cms/pull/1338).

- **Bug fix:** `update_field_value` now raises `ActiveRecord::RecordInvalid` for an invalid group number, as `set_field_value` and `set_field_values` do. A negative Integer raises no error, and it still finds a stored value with that number down to -2147483648. Before, it read `'1abc'`, `true` or `[1]` as group 1 and updated that group. [#1337](https://github.com/owen2345/camaleon-cms/pull/1337).
  - [Upgrade notes](docs/upgrading-to-2.9.5.md#custom-field-group-numbers-are-validated).

- **Bug fix:** `get_field_value` and `get_field_values` now read values only for a valid group number, a negative Integer down to -2147483648, or a list of them. Before, they read `'1abc'` or `true` as group 1 from the database. A loaded association now reads each group of `[0, 1]`, and `'1'` as group 1. [#1337](https://github.com/owen2345/camaleon-cms/pull/1337).
  - [Upgrade notes](docs/upgrading-to-2.9.5.md#custom-field-group-numbers-are-validated).

- **Bug fix:** With a loaded `custom_field_values` association, `get_field_value` and `get_field_values` now read the values of a Symbol key (`:note`), as they do without one. They also read an Integer key, a Range key and each key of a list there. Before, they read no value. `get_fields_grouped` now reads the values of a Symbol key, an Integer key or a Range key too, where no group held them before. [#1337](https://github.com/owen2345/camaleon-cms/pull/1337).
  - [Upgrade notes](docs/upgrading-to-2.9.5.md#custom-field-group-numbers-are-validated).

- **Bug fix:** An admin save that renders its form again, after a refusal or a failed validation, no longer answers with a 500 when `field_options` is not a set of groups of fields and the record has a custom field group. The form renders with no submitted custom-field value. [#1336](https://github.com/owen2345/camaleon-cms/pull/1336).

- **Bug fix:** A refused admin save now answers an XHR without `cama_ajax_request` with the message as text and a 422, not with a redirect and a flash. The nav menu item settings modal shows the refusal and stays open, and the post editor shows a refused value of a draft save. [#1335](https://github.com/owen2345/camaleon-cms/pull/1335).
  - [Upgrade notes](docs/upgrading-to-2.9.5.md#an-xhr-admin-save-that-is-refused-gets-a-422).

- **Bug fix:** `set_field_values` now reads a plain Hash with String keys, for example a `JSON.parse` result, and `set_field_value` reads its args by String keys. Before, such calls deleted stored values. A String key and its Symbol twin at one level now raise `ArgumentError`. [#1333](https://github.com/owen2345/camaleon-cms/pull/1333).
  - [Upgrade notes](docs/upgrading-to-2.9.5.md#set_field_values-reads-a-plain-hash-with-string-keys).

- **Security fix:** The development lockfile moves Rails to 8.1.4.1, which the Audit job of CI refused at 8.1.4 for advisories. The gemspec does not change, so a host app updates Rails in its own bundle. Development-only. [#1334](https://github.com/owen2345/camaleon-cms/pull/1334).

- **Bug fix:** A captcha request no longer fails when the random challenge starts with `NAN` or `INF`, which ImageMagick read as a number. The captcha generator now quotes the text in the draw primitive. [#1332](https://github.com/owen2345/camaleon-cms/pull/1332).

- **Tooling:** The one rerun of a workflow run in the `review-loop` skill is now the `ci-rerun.sh` script under `.claude/skills/review-loop/scripts`, with a spec. Development-only. [#1331](https://github.com/owen2345/camaleon-cms/pull/1331).

- **Security fix:** The development lockfile moves nokogiri to 1.19.7, loofah to 2.25.3 and rails-html-sanitizer to 1.7.2, which the Audit job of CI refused for advisories. The gemspec does not change, so a host app updates the three gems in its own bundle. Development-only. [#1330](https://github.com/owen2345/camaleon-cms/pull/1330).

- **Security fix:** The development lockfile moves rack to 3.2.8 and addressable to 2.9.2, which the Audit job of CI refused for published advisories. The gemspec does not change, so a host app updates the two gems in its own bundle. Development-only. [#1328](https://github.com/owen2345/camaleon-cms/pull/1328).

- **Tooling:** The embedded shell, awk, Ruby and jq commands of the `review-loop` skill are now scripts under `.claude/skills/review-loop/scripts`, each with a spec. The rule files name a script where a command stood, and keep their one-line `git` and `gh` commands. Development-only. [#1327](https://github.com/owen2345/camaleon-cms/pull/1327).

- **Tooling:** The development Ruby moves to 3.4.12, and Bundler and RubyGems to 4.0.23, in `.tool-versions`, `Gemfile.lock` and the CI workflows. The gemspec does not change. Development-only. [#1326](https://github.com/owen2345/camaleon-cms/pull/1326).

- **Tooling:** The development lockfile moves to Rails 8.1.4, crass 1.0.8 (fixes [GHSA-pq4g-8rxf-4g29](https://github.com/advisories/GHSA-pq4g-8rxf-4g29)) and the current development gems. The gemspec does not change, so a host app updates crass in its own bundle. Development-only. [#1325](https://github.com/owen2345/camaleon-cms/pull/1325).

- **Tooling:** The `review-loop` skill now follows the commit rule of `docs/ai/workflows.md` Phase 3. Related fixes can share a commit, the checks run before each commit, and the loop reads the CI checks of the PR head. `docs/ai/failures.md` now finds the cause of a failed check. The skill is now a bootstrap `SKILL.md`, which copies the rule files at the start of a run. The run follows the copy of `procedure.md`. Development-only. [#1320](https://github.com/owen2345/camaleon-cms/pull/1320).

- **Tooling:** Each run of the Camaleon suite now leaves a run marker under `tmp/rspec-runs` in the repo root. At exit, a run names the run markers of the other runs that were active during it (`docs/ai/run-markers.md`). Development-only. [#1321](https://github.com/owen2345/camaleon-cms/pull/1321).

- **Bug fix:** The group number of a custom-field value is now validated. It must be nil, or an integer from 0 to 2147483647 (an Integer, or a String of 1 to 16 digits). Before, an admin save with a larger number on PostgreSQL or MySQL, or a JSON boolean, failed with a 500. Now the admin shows an error, and the stored values stay. [#1318](https://github.com/owen2345/camaleon-cms/pull/1318).
  - [Upgrade notes](docs/upgrading-to-2.9.5.md#custom-field-group-numbers-are-validated).

- **Bug fix:** After `set_field_value`, a loaded `custom_field_values` association no longer holds the values that the call deleted. Before, the record still read them. [#1318](https://github.com/owen2345/camaleon-cms/pull/1318).
  - [Upgrade notes](docs/upgrading-to-2.9.5.md#custom-field-group-numbers-are-validated).

- **Bug fix:** A multipart request with a part in a charset that is not ASCII-compatible (UTF-16) gets a 400. Before, the param parser of Rack raised an error, and the server answered with a 500. Camaleon adds the `CamaleonCms::MultipartEncodingGuard` Rack middleware to the host app. [#1319](https://github.com/owen2345/camaleon-cms/pull/1319).
  - [Upgrade notes](docs/upgrading-to-2.9.5.md#a-multipart-request-with-a-part-in-utf-16-gets-a-400).

- **Tooling:** The spec suite disables the RSpec monkey patches (`config.disable_monkey_patching!`). A spec file must start with `RSpec.describe`: a bare top-level `describe` fails to load, and the `should` syntax does not exist. Development-only. [#1317](https://github.com/owen2345/camaleon-cms/pull/1317).

- **Bug fix:** Admin saves store checkboxes custom fields again. Since 2.9.2 most admin saves dropped the checked options and removed the options that the record held. `cama_permitted_field_options` keeps `values` sent as a list of scalars. [#1315](https://github.com/owen2345/camaleon-cms/pull/1315).
  - [Upgrade notes](docs/upgrading-to-2.9.5.md#admin-saves-store-checkboxes-custom-fields-again).

- **Docs:** The agent docs now state the prose standard. All prose follows ASD-STE100 Simplified Technical English and must be concise. `docs/ai/prose.md` gives the scope and the rules. Development-only. [#1316](https://github.com/owen2345/camaleon-cms/pull/1316).

- **Security fix:** Admin custom-field saves store only the fields of the groups their form renders for the record being saved, each value under its slug's own field; a nav menu item's custom fields are stored again. `cama_permitted_field_options` takes `field_groups:` and `set_field_values` an optional groups argument. [#1312](https://github.com/owen2345/camaleon-cms/pull/1312).
  - [Upgrade notes](docs/upgrading-to-2.9.5.md#admin-custom-field-saves-store-only-the-records-own-fields).

- **Tooling:** A `review-loop` Claude Code skill, started with `/goal`, repeats `/code-review --fix` passes on a core, plugin, theme or host app PR until they converge; `tmp/` is now ignored, and `AGENTS.md` orders its pre-push checks autocorrect first and no longer asks for them on a branch that changes no code. Development-only. [#1313](https://github.com/owen2345/camaleon-cms/pull/1313).

- **Tooling:** CI also runs the `camaleon-post-clone` plugin's suite against the core commit under test, as a fifth advisory ecosystem check. Development-only. [#1311](https://github.com/owen2345/camaleon-cms/pull/1311).

- **Bug fix:** In the post editor, the Preview link names the draft an autosave created, however it is opened; the autosave no longer re-sends an unchanged form every minute, saves an untouched post or freezes the editor while saving; leaving an untouched post no longer asks to confirm; a failed Save Draft or Preview says so. [#1310](https://github.com/owen2345/camaleon-cms/pull/1310).
  - [Upgrade notes](docs/upgrading-to-2.9.5.md#the-post-editors-draft-save-is-asynchronous).

- **Docs:** `docs/ai/testing.md` no longer tells a local run of an ecosystem member's suite to point `CAMALEON_CMS_PATH` at a worktree away from the member's path; a sibling checkout gets the core migrations. No behavior change. [#1308](https://github.com/owen2345/camaleon-cms/pull/1308).

- **Docs:** The `user-registration-hooks` OpenSpec capability has a written Purpose in place of the placeholder `openspec archive` left, so `openspec validate --specs --strict` passes. No behavior change. [#1307](https://github.com/owen2345/camaleon-cms/pull/1307).

- **Bug fix:** `get_meta` and `get_option` return each read's own default for a meta with no value (no row, null or `''`); a value written with `set_meta` reads back on the writing instance as a freshly loaded record reads it; `the_meta` and `the_option` return a stored number, boolean or hash instead of raising. [#1303](https://github.com/owen2345/camaleon-cms/pull/1303).
  - [Upgrade notes](docs/upgrading-to-2.9.5.md#get_meta-and-set_meta-read-as-a-freshly-loaded-record).

- **Bug fix:** With `auto_include_migrations` on, a host app whose path only shares the engine root as a prefix (a plugin checked out as `camaleon-cms-seo` beside `camaleon-cms`, core sourced as a path gem) gets the core migrations; it was mistaken for the engine's own dummy app and silently got none. [#1306](https://github.com/owen2345/camaleon-cms/pull/1306)

- **Tooling:** CI runs the suites of `cama_contact_form`, `camaleon-cms-seo`, `camaleon_editor` and the `florsan` host app against the core commit under test, each as its own advisory check on the pull request, so a core change that breaks one of them shows before release. No tokens involved, so it runs on fork PRs too. Development-only. [#1305](https://github.com/owen2345/camaleon-cms/pull/1305).
- **Bug fix:** On the record that wrote its options with `set_meta`, `options` and `get_option` read an option by a String key or its Symbol twin, as a freshly loaded record does, whether passed as a plain Hash, request parameters or a JSON string, and an option written on that object afterwards is stored beside them. [#1302](https://github.com/owen2345/camaleon-cms/pull/1302).
  - [Upgrade notes](docs/upgrading-to-2.9.5.md#options-read-by-either-key-type-on-the-instance-that-wrote-them).

- **Bug fix:** Memoized meta and option reads and the ability no longer survive `reload`; `dup` copies share nothing with the original; a boolean meta reads as the boolean and a post reads the request's user and site. [#1301](https://github.com/owen2345/camaleon-cms/pull/1301).
  - **Breaking change:** `reset_ability` and the `PostDefault.current_user`/`current_site` class attributes are removed.
  - [Upgrade notes](docs/upgrading-to-2.9.5.md#reload-and-dup-drop-a-records-memoized-state).

- **Bug fix:** `current_site` no longer reads the `$current_site` global, which left a server's processes serving stale site settings; the error logged when no site matches a request points to domain mapping instead. [#1300](https://github.com/owen2345/camaleon-cms/pull/1300).
  - **Breaking change:** a `$current_site` assignment has no effect, and the `camaleon_cms:generate_thumbnails` task is removed.
  - [Upgrade notes](docs/upgrading-to-2.9.5.md#the-current_site-global-is-no-longer-read).

- **Bug fix:** `data_options` and `data_metas` are written once, by the first save that completes, so a later save of the same instance no longer reverts options or metas changed since, and a post type created with `data_metas` stores them at creation. They read `nil` once written and are queued again if that save is rolled back. [#1299](https://github.com/owen2345/camaleon-cms/pull/1299). [Upgrade notes](docs/upgrading-to-2.9.5.md#data_options-and-data_metas-are-written-once)

- **Bug fix:** `delete_meta` also removes the metas a record holds in memory, so a record with eager-loaded metas no longer reads the deleted value back, and a meta set with `set_meta` and deleted before the record's save is no longer stored by that save. It takes a single key: an Array is no longer matched as a set. [#1298](https://github.com/owen2345/camaleon-cms/pull/1298).

- **Security fix:** A non-admin's post save is refused for a template or layout the editor does not offer, a non-ASCII meta key, a status outside published/pending/draft, or a summary the content scan refuses; engine-maintained metas and options are refused from anyone, and `restore` no longer publishes for a user without the publish permission. [#1297](https://github.com/owen2345/camaleon-cms/pull/1297).
  - [Upgrade notes](docs/upgrading-to-2.9.5.md#post-templates-reserved-keys-and-restore).

- **Bug fix:** A failing plugin hook handler was run a second time by the dispatcher, repeating its side effects; a handler now runs once per dispatch and its error reaches the caller. A handler none of a plugin's helpers defines now raises `NoMethodError` in controllers as in views (2.9.3 and 2.9.4 skipped it there). [#1296](https://github.com/owen2345/camaleon-cms/pull/1296).
  - [Upgrade notes](docs/upgrading-to-2.9.5.md#hook-handlers-run-once-per-dispatch).

- **Security fix:** A post type's `cama_post_decorator_class` option must name a `CamaleonCms::PostDecorator` subclass: other values are refused at save, a stored one is ignored, and the `scan_content` task lists it. [#1295](https://github.com/owen2345/camaleon-cms/pull/1295).
  - [Upgrade notes](docs/upgrading-to-2.9.5.md#cama_post_decorator_class-must-name-a-post-decorator).

- **Bug fix:** camaleon_cms requires json `< 3`, since no released Rails works with json 3, and raises the bundled floors to `cama_contact_form` `~> 0.1.15` and `cama_meta_tag` `>= 1.7.3`. The shipped JSON configs are plain JSON, and config loading keeps accepting comments. Meta and option writes no longer store a key twice or update a row that reads skip. [#1292](https://github.com/owen2345/camaleon-cms/pull/1292).
  - [Upgrade notes](docs/upgrading-to-2.9.5.md#pick-up-the-dependency-fix).

- **Tooling:** The Audit workflow runs RuboCop with its default formatter instead of `-f github`, so the job log lists the offenses and the summary. Development-only. [#1293](https://github.com/owen2345/camaleon-cms/pull/1293).

- **Docs:** Capture the custom-field behaviors fixed in #1288 — the admin edit form's per-field render isolation and colorpicker value handling, and the settings save keeping every per-kind field option — as the `custom-field-render-resilience` and `custom-field-option-persistence` OpenSpec capabilities. No behavior change. [#1291](https://github.com/owen2345/camaleon-cms/pull/1291).

- **Tooling:** The checked-in OpenSpec agent instructions (`/opsx:*` prompts and skills for the four integrations) are regenerated with OpenSpec 1.12.0. Development-only. [#1290](https://github.com/owen2345/camaleon-cms/pull/1290).

- **Tooling:** Rightsize the agent docs for the Claude 5 generation: `AGENTS.md` keeps a one-line repo description plus codebase gotchas, and the docs it routes to (`docs/ai/workflows.md`, `testing.md`, `reference.md`, `criteria.md`) drop generic advice, duplicated rules and stale claims in favour of pointers to real code; `docs/security/permissions.md` no longer says post content is sanitized. Development-only. [#1289](https://github.com/owen2345/camaleon-cms/pull/1289).

- **Bug fix:** A colorpicker custom field whose saved value was not a colour crashed the edit form's field rendering, and saving then silently blanked the record's other custom-field values. Rendering now survives bad values and broken field callbacks, an opened-but-unused picker no longer overwrites the field, and the per-kind field options (colour format, date type, image versions, file formats, post-type filter) persist on save. [#1288](https://github.com/owen2345/camaleon-cms/pull/1288).
  - [Upgrade notes](docs/upgrading-to-2.9.5.md#audit-custom-field-values-after-a-colorpicker-crash).

- **Bug fix:** Destroying a `term_taxonomy` row whose taxonomy value maps to no model — typically one left behind by a removed or renamed plugin — raised `NameError`, which also blocked `Site#destroy` for any site owning such a row. Both now complete normally. [#1287](https://github.com/owen2345/camaleon-cms/pull/1287).
  - [Upgrade notes](docs/upgrading-to-2.9.5.md#deleting-legacy-taxonomy-rows-no-longer-crashes).

- **Bug fix:** Media rows stored `is_public` inverted — `site.public_media` returned the site's private files and vice versa; uploads now store the flag matching real visibility, plus stale-cache hardening. [#1286](https://github.com/owen2345/camaleon-cms/pull/1286).
  - **Notes for upgraders:** run `bundle exec rake camaleon_cms:repair_media_visibility` right after deploying — [upgrade notes](docs/upgrading-to-2.9.5.md#media-visibility-repair).

- **Security fix:** A media folder-delete whose key resolved to the media root (e.g. `/.`) let a media-permission user delete the site's entire upload directory from disk; deletion is now contained to the media root. The same change stops folders whose stored name or path collapses (e.g. one named `.`) from crashing with `SystemStackError` or deleting sibling media on destroy, and refuses such non-canonical names and paths at save. [#1285](https://github.com/owen2345/camaleon-cms/pull/1285).

- **Security:** Floors the bundled `cama_contact_form` dependency at `~> 0.1.14`, the release that completes its contact-form security series (output escaping, auto-reply recipient validation, a submission throttle, an attachment-count cap, upload-scan coverage, an e-mail tracking-pixel block, and response-file-cleanup confinement). An install still resolving 0.1.13 moves up on `bundle update`; drop-in, no config or API change. [#1284](https://github.com/owen2345/camaleon-cms/pull/1284).

- **Tooling:** Ruby 3.4.10 for development and for the Release job, both of which read `.tool-versions`; RubyGems/Bundler 4.0.19 there, in the two CI matrix workflows and in `BUNDLED WITH`, plus the transitive development bumps that came with it. The CI Ruby/Rails matrices are unchanged, and `openspec/config.yaml` no longer restates the Ruby and Rails versions. Development-only; the gem's supported ranges are unchanged. [#1283](https://github.com/owen2345/camaleon-cms/pull/1283).

- **Tooling:** The checked-in OpenSpec agent instructions (`/opsx:*` prompts and skills for the four integrations) are regenerated with OpenSpec 1.11.0. Development-only. [#1282](https://github.com/owen2345/camaleon-cms/pull/1282).

## [2.9.4](https://github.com/owen2345/camaleon-cms/tree/2.9.4) (2026-08-25)

> **Upgrading to 2.9.4?** The one action for every install is `bundle update camaleon_cms`; required grants, behaviour changes, and notes for theme/plugin developers are collected in **[docs/upgrading-to-2.9.4.md](docs/upgrading-to-2.9.4.md)**. Breaking changes are flagged inline below.

- **Security fix:** The bundled `front_cache` plugin ran `Rails.cache.clear` on every POST/PATCH, wiping every cache-based counter in the shared store — an attacker could reset the per-IP login brute-force counter with one interleaved frontend POST. Pages are now cached per site under versioned keys (one entry per URL, one-week TTL, any store); invalidation bumps the version and never touches entries the plugin does not own. [#1279](https://github.com/owen2345/camaleon-cms/pull/1279).
  - **Breaking change:** the *Invalidate the cache instead of deleting it* checkbox is removed from the front_cache settings — versioned invalidation is now the only behavior, and a stored `invalidate_only` value is ignored. PUT and DELETE requests now invalidate the page cache like POST/PATCH; draft autosaves (`posts/drafts`) no longer invalidate it (a draft is not published content); and the admin *Clean cache* action also physically purges the site's stored pages.
  - [Upgrade notes](docs/upgrading-to-2.9.4.md#front_cache-page-caching).

- **Security fix (dependency):** Raises the bundled `cama_contact_form` floor to `~> 0.1.13`, which validates the contact-form auto-reply recipient: the optional confirmation email previously went to a visitor-controlled address, turning a site into an email relay from its own From address. 0.1.13 also routes the plugin's markup gate through `CamaleonCms::UnsafeMarkup` and gates its `forms` shortcode. [cama_contact_form#76](https://github.com/owen2345/cama_contact_form/pull/76).
  - [Upgrade notes](docs/upgrading-to-2.9.4.md#pick-up-the-dependency-and-security-fixes).

- **Bug fix:** The engine no longer force-requires `factory_bot_rails` nor appends its `spec/factories` to the application's factory paths — a host app loading the gem from a path/git checkout while defining its own same-named factory (e.g. `:site`) crashed at boot with `FactoryBot::DuplicateDefinitionError`. Released-gem installs never received the factories (`spec/` is not packaged). [#1280](https://github.com/owen2345/camaleon-cms/pull/1280).
  - [Upgrade notes](docs/upgrading-to-2.9.4.md#test-harnesses-using-the-engines-factories).

- **Testing:** Specs are now bootstrapped through `rails_helper` — `.rspec` uses `--require rails_helper`, so individual specs no longer `require 'rails_helper'` — and `rails_helper` forces `RAILS_ENV=test` before the app boots, so an exported `RAILS_ENV` can never point the suite (whose `before(:suite)` purges every table) at a development or production database. Development-only. [#1278](https://github.com/owen2345/camaleon-cms/pull/1278).

- **Testing:** The contact-form security specs moved to the `cama_contact_form` plugin, which now has its own camaleon_cms-backed harness and owns the code they exercise; the `contact_form_unfiltered_html` permission-model spec stays here, where the permission is defined. Development-only; no shipped code changed. [#1278](https://github.com/owen2345/camaleon-cms/pull/1278) · pairs with [cama_contact_form#73](https://github.com/owen2345/cama_contact_form/pull/73).

- **Security fix:** Shortcodes in authored content are now gated behind a default-off `content_shortcodes` role permission. A save carrying a registered shortcode is refused (never sanitized) for a non-admin lacking it, across post content, custom-field values, taxonomy content and widget descriptions. Detection is precise and fails closed; admins, stored content and rendering are unaffected. [#1277](https://github.com/owen2345/camaleon-cms/pull/1277).
  - **Breaking change:** a non-administrator role without `content_shortcodes` can no longer publish shortcode-bearing content on any of those surfaces. Grant the permission (Settings → User Roles → *Allow shortcodes in content*) to roles that author shortcodes.
  - [Upgrade notes](docs/upgrading-to-2.9.4.md#shortcodes-in-authored-content-are-gated).

- **Bug fix:** Publishing a post without an explicit date saved it `published` with a nil `published_at` — undated, and raising in themes that format the publish date. `CamaleonCms::Post` now stamps `published_at` (UTC) when a post becomes `published` without one; supplied/scheduled dates and already-published posts are untouched, and existing undated posts are not backfilled. [#1276](https://github.com/owen2345/camaleon-cms/pull/1276).

- **Performance fix:** Frontend post listings no longer issue N+1 queries for post `metas`, `categories`, `post_tags` and post-type `metas` — a `Post.with_eager` `preload` scope loads them up front on the listing paths (single-post lookups stay lean), and stale association caches are reset after category/tag mutations. [#1275](https://github.com/owen2345/camaleon-cms/pull/1275).
  - [Upgrade notes](docs/upgrading-to-2.9.4.md#frontend-listings-preload-their-associations).

## [2.9.3](https://github.com/owen2345/camaleon-cms/tree/2.9.3) (2026-08-16)

> **Upgrading to 2.9.3?** Required operator actions, the post-upgrade maintenance tasks (with copy-paste commands), behaviour changes, and notes for theme/plugin developers are collected in **[docs/upgrading-to-2.9.3.md](docs/upgrading-to-2.9.3.md)**. Breaking changes are flagged inline below.

- **Bug fix:** The post editor could load with an empty body on a cold server when the edit form was opened in a background browser tab, and saving then overwrote the post with the empty body; the editor now restores the server-rendered content when it initializes empty. [#1273](https://github.com/owen2345/camaleon-cms/pull/1273).

- **Performance fix:** On installs with many sites, the first request after a server (re)start could 404 or be served against a still-building route table. Route drawing no longer scales with the number of sites, it is drawn at boot in development so no request is served mid-draw, and admin responses now send `Cache-Control: no-store`. [#1272](https://github.com/owen2345/camaleon-cms/pull/1272).

- **Security fix:** A role holding only the `media` permission could set any same-site user's avatar — including an administrator's — via `media#crop` with `saved_avatar`, gated only by `:manage, :media`. Writing another user's avatar now requires `:manage, :users`; a caller may still set their own with the media permission alone. Completes the media-crop finding (cross-site half shipped in #1267). Reported by Guilherme Facini. [#1271](https://github.com/owen2345/camaleon-cms/pull/1271).
  - **Breaking change:** a role with `:manage, :media` but not `:manage, :users` can no longer set other users' avatars via crop. Grant `:manage, :users` to a role that needs to manage other users' avatars.

- **Security fix:** The upload scan chose its ruleset from the filename, so identical bytes were refused as `x.svg` yet stored as `x.html`. The ruleset now follows how the file renders: markup is parsed and `on*` attributes rejected by shape, `.svgz` decompressed under a bounded read, and executable scripts require `media_unfiltered_upload`. Reported by Guilherme Facini. [#1269](https://github.com/owen2345/camaleon-cms/pull/1269). [Upgrade notes](docs/upgrading-to-2.9.3.md#media--uploads).
  - **Breaking change:** a role without `media_unfiltered_upload` can no longer upload `.js`, `.mjs`, `.cjs`, `.wasm` or `.swf` files. Grant that permission to a role that needs them.

- **Release process:** Releases are now cut by a manually-started **Release** GitHub Actions workflow that verifies, builds, and publishes the gem, then tags the commit and creates the GitHub release from this file's section; `lib/camaleon_cms/version.rb` is the single source of truth. Procedure: [docs/releasing.md](docs/releasing.md). [#1268](https://github.com/owen2345/camaleon-cms/pull/1268).

- **Security fix:** Low-severity hardening bundle — the captcha challenge is drawn from a CSPRNG; `save_comment` fails closed on crafted input and no longer follows an off-host `Referer`; the media crop avatar target is resolved within the current site; and `front_cache` keys its cache on a lossless digest (no URL collisions) and skips malformed path patterns. [#1267](https://github.com/owen2345/camaleon-cms/pull/1267). [Upgrade notes](docs/upgrading-to-2.9.3.md#no-action-needed-front_cache).

- **Security fix:** Four medium admin hardenings — `media#upload` no longer skips CSRF (the uploader now sends the token); draft custom-field options are confined to the post type's registered slugs; the nav-menu reorder resolves its destination through the current site; and the email-confirmation token is consumed on use. [#1266](https://github.com/owen2345/camaleon-cms/pull/1266). [Upgrade notes](docs/upgrading-to-2.9.3.md#admin-routes--external-integrations).

- **Security fix:** The remaining destructive admin endpoints no longer answer GET (audit M6): nav-menu item delete requires DELETE, the legacy `appearances/widgets` delete routes no longer admit GET, and `media/crop` accepts only POST. A routing audit spec enforces that no mutation-named admin route answers GET/HEAD. [#1265](https://github.com/owen2345/camaleon-cms/pull/1265). [Upgrade notes](docs/upgrading-to-2.9.3.md#admin-routes--external-integrations).

- **Security fix:** Destructive admin actions no longer ride GET links (which Rails' CSRF protection exempts): trashing/restoring posts, comment moderation, plugin toggle/upgrade, impersonation, test email, theme sample-data import, and logout now act only over PATCH/POST. [#1264](https://github.com/owen2345/camaleon-cms/pull/1264). [Upgrade notes](docs/upgrading-to-2.9.3.md#admin-routes--external-integrations).

- **Security fix:** Post content from untrusted authors is rejected on save when it contains disallowed HTML, instead of being silently sanitized: the save fails with an error naming the remedy, and stored content always equals authored content. Admins and roles holding `post_content_unfiltered_html` are unaffected; `unfiltered_content!` opts server-side pipelines out. [#1263](https://github.com/owen2345/camaleon-cms/pull/1263). [Upgrade notes](docs/upgrading-to-2.9.3.md#content--editing).

- **Security fix:** Unlocking a password-protected post now happens over POST with a session-side unlock and a constant-time comparison. The prompt used to submit over GET as plain text (exposing the password in URLs, history, logs and `Referer`) and compared with `==`; the query-string parameter no longer unlocks anything. [#1263](https://github.com/owen2345/camaleon-cms/pull/1263). [Upgrade notes](docs/upgrading-to-2.9.3.md#sessions--login).

- **Security fix:** Password-protected posts no longer leak their body through excerpts. `the_excerpt` (listings, search, RSS) was still derived from the body; a locked post's excerpt is now a neutral notice, and such posts are excluded from the `front_cache` page cache. [#1263](https://github.com/owen2345/camaleon-cms/pull/1263).

- **Security fix:** The admin auth cookie is now `HttpOnly` and `Secure` (over SSL), and logging out rotates the server-side `auth_token`. The bearer token was previously readable by JavaScript and sent in the clear, and a cookie copied before logout stayed valid. [#1263](https://github.com/owen2345/camaleon-cms/pull/1263). [Upgrade notes](docs/upgrading-to-2.9.3.md#sessions--login).

- **Security fix:** `field_attrs` custom-field values are now gated at save like editor values and rendered verbatim, closing a second stored-XSS path. The gate scans the decoded members of any JSON shape, so markup hidden by unicode escaping is refused like literal markup; nothing is sanitized. [#1263](https://github.com/owen2345/camaleon-cms/pull/1263).

- **Security fix:** Dangerous custom-field values (rich-text `editor`, URL types) are rejected on save instead of stored, closing a stored-XSS path. A value an untrusted author may not write (scripts, event handlers, embeds, `javascript:` URLs) is refused with an error naming the field; trusted authors are unaffected. [#1263](https://github.com/owen2345/camaleon-cms/pull/1263). [Upgrade notes](docs/upgrading-to-2.9.3.md#audit-tasks--read-only-recommended-for-every-install).

- **Security fix:** Passwords must now be at least 8 characters (NIST-aligned, length-only), applied whenever a password is set; a profile update that leaves the password untouched is unaffected. [#1263](https://github.com/owen2345/camaleon-cms/pull/1263).

- **Security fix:** The forgot-password endpoint no longer reveals whether an email is registered, nor floods an inbox: it returns one neutral message either way and sends at most one reset email per account per 5-minute window. [#1263](https://github.com/owen2345/camaleon-cms/pull/1263).

- **Security fix:** Admin login no longer leaks whether a username exists through response timing — a missing username now spends one bcrypt comparison too, closing a username-enumeration oracle. [#1263](https://github.com/owen2345/camaleon-cms/pull/1263).

- **Security fix:** Two admin endpoints now enforce authorization. `AdminController#search` scoped nothing, so any admin-area user could enumerate every post title/slug in every status; it now scopes results to the caller's authorized post types, categories and tags. `Posts::DraftsController#index` now requires `:posts` authorization. [#1262](https://github.com/owen2345/camaleon-cms/pull/1262).

- **Security fix:** The admin post index no longer leaks another post type's posts through a taxonomy filter. `?taxonomy=category|post_tag` replaced the scope with the taxonomy owner's site-wide posts; the filter is now resolved within the authorized post type (a foreign id 404s) and intersected with its posts. [#1262](https://github.com/owen2345/camaleon-cms/pull/1262).

- **Security fix:** Credential parameters are now filtered from the Rails logs. The engine set no `config.filter_parameters`, so SMTP/S3 secrets, user and protected-post passwords, and token parameters were logged in cleartext on hosts without their own filter. [#1262](https://github.com/owen2345/camaleon-cms/pull/1262).

- **Security fix:** Private uploads to S3 are now stored with an owner-only (`private`) ACL instead of `public-read`, which left a private file world-readable at a guessable `s3://bucket/private/<name>` URL. Public uploads are unchanged. [#1262](https://github.com/owen2345/camaleon-cms/pull/1262). [Upgrade notes](docs/upgrading-to-2.9.3.md#re-apply-the-private-acl-to-s3-uploads--awss3-installs).

- **Fix:** The upload content scanner now accepts embedded raster images encoded as `data:image/*` URIs (e.g. an Inkscape/Figma SVG with `<image xlink:href="data:image/png;base64,…">`), previously rejected as false positives. Dangerous `data:` URIs and `javascript:`/`vbscript:` remain blocked. [#1261](https://github.com/owen2345/camaleon-cms/pull/1261).

- **Security fix:** The uploaded-SVG scanner now rejects uppercase/mixed-case event-handler attributes (e.g. `ONCLICK`), and no longer raises on an SVG declaring a non-UTF-8 encoding — such a file is scanned normally instead of failing the upload. [#1261](https://github.com/owen2345/camaleon-cms/pull/1261).

- **Security fix:** The uploaded-SVG scanner now catches blocked URI schemes hiding a TAB/LF/CR gap inside the scheme name (e.g. `java&#9;script:`), which a browser strips back before executing. Both scheme checks now share `ContentSecurity`'s gap-tolerant pattern and entity normalization. [#1261](https://github.com/owen2345/camaleon-cms/pull/1261).

- **Security fix:** `sort_by_field` no longer interpolates its sort-direction argument into the SQL `ORDER BY`. It is a public API, so a user-controlled direction could 500 or append attacker-chosen `ORDER BY` terms (a blind ordering oracle); the direction is now whitelisted to `ASC`/`DESC` and the value column ordered as a quoted identifier. [#1260](https://github.com/owen2345/camaleon-cms/pull/1260). [Upgrade notes](docs/upgrading-to-2.9.3.md#public-api-changes).

- **Fix:** `sort_by_field` and `filter_by_field` no longer append phantom unsaved records to the collection — class discovery now uses the relation's `klass` instead of `build`. [#1260](https://github.com/owen2345/camaleon-cms/pull/1260).

- **Change:** The `user_before_register` hook now fires during registration (previously a silent no-op), after the register captcha passes; a handler can veto a signup by setting `r[:stop_process]`. [#1259](https://github.com/owen2345/camaleon-cms/pull/1259). [Upgrade notes](docs/upgrading-to-2.9.3.md#hooks--extension-points).

- **Security fix:** Closed an open redirect in the admin session flows. `safe_redirect_url` treated a parsed-host-blank URL such as `return_to=///evil.com` as same-origin; it now follows a host-blank destination only when it is a genuine same-origin path, and a host-matching absolute URL only over `http`/`https`. [#1258](https://github.com/owen2345/camaleon-cms/pull/1258). [Upgrade notes](docs/upgrading-to-2.9.3.md#hooks--extension-points).

- **Fix:** The `user_before_register` hook now fires during account registration — it was dispatched in a form that resolved to a no-op, so a listening plugin never ran. [#1258](https://github.com/owen2345/camaleon-cms/pull/1258).

- **Security fix:** Only an admin may control an admin account. Holding `:manage, :users` let a non-admin mint or strip the `admin` role, or reset an admin's password/email to hijack the account; granting/removing `admin` and changing an existing admin's password, email or username now require being an admin (audit H10). [#1257](https://github.com/owen2345/camaleon-cms/pull/1257).

- **Security fix:** Admin login is now brute-force throttled per client IP. The "under attack" decision was per-session, so dropping the session cookie each request evaded the captcha (H1); the bundled `attack` plugin also keyed on the session id and inserted a row per request (H2). Failures are now counted per IP in the cache, with a captcha then an HTTP 429 lockout. [#1256](https://github.com/owen2345/camaleon-cms/pull/1256). [Upgrade notes](docs/upgrading-to-2.9.3.md#sessions--login).

- **Security fix:** The captcha is now a single, single-use challenge of bounded length. `GET /captcha?len=` fed its length straight into generation (a huge value tied up the worker; `1` shrank the answer to a letter), and every issued answer accumulated in the session and was accepted forever (H3/H4). The length is clamped and a solved captcha is consumed. [#1255](https://github.com/owen2345/camaleon-cms/pull/1255). [Upgrade notes](docs/upgrading-to-2.9.3.md#hooks--extension-points).

- **Fix:** Saving a frontend comment no longer 500s when the client sends no `User-Agent` header; it is recorded nil-safely without mutating the request string in place. [#1255](https://github.com/owen2345/camaleon-cms/pull/1255).

- **Security fix:** Ending admin impersonation now requires the impersonating admin's password. The Logout link previously restored the stashed admin cookie for whoever held the session, so an admin who walked away mid-impersonation on a shared browser let the next occupant become admin. [#1254](https://github.com/owen2345/camaleon-cms/pull/1254).

- **Security fix:** The session is now reset on a genuine sign-in and on logout. The impersonation stash outlived the admin on a shared browser, so a later user inherited it and was handed the admin's cookie on logout (audit H6); `login_user`/`cama_logout_user` now `reset_session`. [#1253](https://github.com/owen2345/camaleon-cms/pull/1253). [Upgrade notes](docs/upgrading-to-2.9.3.md#hooks--extension-points).

- **Security fix:** The admin custom-fields "list" endpoint no longer writes a post's categories on a GET request — with `categories` omitted it deleted every category relationship, reachable by CSRF. The write now runs only on a CSRF-verified POST, and the endpoint authorizes the caller against the resolved record (audit M6). [#1252](https://github.com/owen2345/camaleon-cms/pull/1252).

- **Fix:** The admin `confirm_email` route now accepts PATCH — its `via:` list carried `path` (a typo for `patch`), so a PATCH request fell through to the "invalid route" handler. [#1252](https://github.com/owen2345/camaleon-cms/pull/1252).

- **Security fix:** Foreign keys that carry a record's tenancy are no longer mass-assignable across sites. A post type's, category's or tag's `parent_id`, and a widget assignment's `sidebar_id`/`widget_id`, were reassignable via hidden fields; these are now dropped from the permits or validated against the current scope (audit H8/H9). [#1251](https://github.com/owen2345/camaleon-cms/pull/1251).

- **Security fix:** The admin user-list and account-creation actions now require `:manage, :users` even when the caller injects their own `?user_id=`. The `validate_role` self-exemption was short-circuiting the capability check on these collection actions, exposing the full user table and account creation (audit H7). [#1250](https://github.com/owen2345/camaleon-cms/pull/1250).

- **Security fix:** The breadcrumb, HTML sitemap, and default theme's taxonomy links now HTML-escape the post/category URL they interpolate into an `href`, closing a stored-XSS via a slug that closes the attribute (audit H11). [#1249](https://github.com/owen2345/camaleon-cms/pull/1249). [Upgrade notes](docs/upgrading-to-2.9.3.md#content--editing).

- **Fix:** Administrator password reset works again. On Rails 7.1+ `has_secure_password` generated a `password_reset_token` method that shadowed Camaleon's same-named column, so every reset dead-ended on "URL incorrect". Reset links now resolve, expire, are single-use, and confined to the account's own site. [#1248](https://github.com/owen2345/camaleon-cms/pull/1248). [Upgrade notes](docs/upgrading-to-2.9.3.md#administrator-password-reset-restored).

- **Security fix:** The installer no longer publishes a default administrator password and can no longer be run by an anonymous visitor on a fresh deploy (audit C1). New sites mint `admin` with a random password shown once, and the first-run installer is gated by a setup token from `CAMALEON_SETUP_TOKEN`. [#1246](https://github.com/owen2345/camaleon-cms/pull/1246). [Upgrade notes](docs/upgrading-to-2.9.3.md#installer-setup-token-breaking-for-scripted-installs).

- **Fix:** The captcha tag now honors a caller-supplied image style and string-keyed input attributes, and the admin "no categories/tags created" message shows a translated label instead of the raw slug. Regression audit L14/L15/L17. [#1245](https://github.com/owen2345/camaleon-cms/pull/1245). [Upgrade notes](docs/upgrading-to-2.9.3.md#constants--modules-moved-or-removed).

- **Fix:** A failed avatar crop now shows an error instead of silently blanking the saved avatar; the theme generator and the repair rake tasks print progress to the terminal (via a shared `CamaleonCms::TaskReporter`). Regression audit L3/L16/L11/L18. [#1244](https://github.com/owen2345/camaleon-cms/pull/1244). [Upgrade notes](docs/upgrading-to-2.9.3.md#content--editing).

- **Security fix:** SVG uploads and `/media/` SVG responses are now matched by extension case-insensitively, so an uppercase-extension SVG (`image.SVG`) is scanned by the SVG parser and served with the `nosniff` / `script-src 'none'` headers like a lowercase one. Regression audit L5/L6. [#1243](https://github.com/owen2345/camaleon-cms/pull/1243).

- **Fix:** The admin media browser paginates at the database again instead of loading a folder's entire media list into memory per page view; sites with large media folders load the manager far faster. Regression audit M27. [#1242](https://github.com/owen2345/camaleon-cms/pull/1242).

- **Security fix:** An uploader without `media_unfiltered_upload` could use a `before_upload` hook to substitute bytes the scanner never saw; the pipeline now re-scans substituted content for untrusted uploaders. Also: a blank/`0` "Max file size" no longer rejects every upload, and the content scan folds its event-handler patterns into one pass. Regression audit N2/M26/M24/M25. [#1241](https://github.com/owen2345/camaleon-cms/pull/1241).

- **Security fix:** The two admin theme-settings paths that still saved custom-field values raw now go through the same allowed-slugs filter as every other admin custom-field save (added in 2.9.2), closing a mass-assignment gap reachable by any role with the theme-settings capability. [#1240](https://github.com/owen2345/camaleon-cms/pull/1240). [Upgrade notes](docs/upgrading-to-2.9.3.md#admin--editing-workflow).

- **Fix:** An admin custom-field save whose submitted slugs were all unregistered under the target scope wiped the object's stored values; the filter now drops those empty groups, so the save is a no-op instead. [#1240](https://github.com/owen2345/camaleon-cms/pull/1240).

- **Fix:** User custom fields work again for host apps configuring a namespaced `user_model` (e.g. `'Admin::User'`): the settings form, edit page, and save filter now derive the demodulized scope name, so submitted user field values are no longer silently discarded (broken since 2.9.2). Regression audit N5. [#1239](https://github.com/owen2345/camaleon-cms/pull/1239). [Upgrade notes](docs/upgrading-to-2.9.3.md#re-key-user-field-groups--namespaced-user_model-installs).

- **Fix:** The `object_class` scope naming for metas, custom fields, and field groups returns to the demodulized 2.9.2 contract (`'Main'`, `'User'`), reverting an unreleased rename that stranded existing rows; the bulk-delete cascade on definition associations is also removed. Regression audit M9/M8/N4. [#1238](https://github.com/owen2345/camaleon-cms/pull/1238). [Upgrade notes](docs/upgrading-to-2.9.3.md#data-scope-note-unreleased-tracking-installs-only).

- **Fix:** Three legacy model-API surfaces restored: `Media.find_by_key` (alias of `by_key`), `Post#unassign_category` (with reliable counter refresh), and the default ascending-id ordering on `NavMenu`/`NavMenuItem`. Regression audit M5/M6/M10/M4/M11. [#1237](https://github.com/owen2345/camaleon-cms/pull/1237).

- **Removed:** The `ActiveRecordExtras` mixin and its `update_or_create`, `update_or_create!` and `assign_or_new` methods. Use the Rails idiom (`find_or_initialize_by(...).tap { … save }`); the 2026-08 ecosystem sweep found no external caller. Regression audit M4. [Upgrade notes](docs/upgrading-to-2.9.3.md#constants--modules-moved-or-removed).

- **Fix:** Three session-adjacent regressions: the admin login/register/forgot pages render in the site's language again (with `?locale=` honored); same-host `return_to` is followed regardless of host case; and malformed `?user_id[]=` / `?locale[]=` requests no longer 500. Regression audit M15/M17/M14. [#1236](https://github.com/owen2345/camaleon-cms/pull/1236).

- **Security fix:** Draft autosaves could be forged to parent a new draft under an arbitrary post, and an edit-own-only user was locked out of autosaving their own post. `post_parent` is now create-only (derived from the validated `post_id`), and draft buffers are per-user, authorized against the post being edited. Regression audit M12/M13. [#1235](https://github.com/owen2345/camaleon-cms/pull/1235). [Upgrade notes](docs/upgrading-to-2.9.3.md#admin--editing-workflow).

- **Fix:** Restores seven admin and frontend runtime-compatibility contracts broken by the `CurrentRequest` and admin-menu refactors (2-arg `post_type_list_taxonomy`, signed-out `cama_current_user` memoization, quote-safe admin menu `data-*`, and more). Regression audit M16/M18–M20/M22/M23. [#1234](https://github.com/owen2345/camaleon-cms/pull/1234).

- **Fix:** On multisite installs, background and cross-site email (password reset, email confirmation, admin notifications) raised `NameError` and sent nothing — `SiteHelper#current_site` stopped honoring the `@current_site` that `HtmlMailer` sets. Single-site installs were unaffected. [#1233](https://github.com/owen2345/camaleon-cms/pull/1233).

- **Docs:** Codified the security-capability-gating rule — a security-sensitive action is admin-only by default and gated for non-admins by a dedicated, off-by-default, fail-closed permission — as an OpenSpec capability, a `docs/security/permissions.md` section, and a `docs/ai/criteria.md` checkpoint. [#1231](https://github.com/owen2345/camaleon-cms/pull/1231).

- **Docs:** Removed the defunct Autocomplete plugin from the README plugin list and example Gemfile, and recorded the external plugin/theme binding surface as the `ecosystem-plugin-bindings` OpenSpec capability with a `docs/ai/ecosystem.md` inventory. [#1229](https://github.com/owen2345/camaleon-cms/pull/1229).

- **Security fix:** A `media`-only user could upload an SVG the ruleset accepted, then re-crop it under an `.html` name to have the identical bytes served as `text/html`, unscanned. Scanning is now gated on a new `media_unfiltered_upload` role permission. Also fixes seven defects found reviewing #1223–#1227. [#1228](https://github.com/owen2345/camaleon-cms/pull/1228). [Upgrade notes](docs/upgrading-to-2.9.3.md#media--uploads).

- **Fix:** Validating a post without an explicit slug raised `FrozenError` instead of reporting `Slug can't be blank`, so creating posts programmatically was impossible. `String#translations` no longer memoizes on a frozen receiver. Long-standing, not a regression. [#1227](https://github.com/owen2345/camaleon-cms/pull/1227).

- **Fix:** The upload hardening in #1198–#1211 rejected legitimate work: uploads staged outside `public/`/temp failed, animated SVGs and re-crops of stored files were refused, and prose with a word before a colon tripped the scheme detector. Trusted callers can widen roots per call, animation elements are accepted, and scheme detection matches the browser rule. [#1226](https://github.com/owen2345/camaleon-cms/pull/1226). [Upgrade notes](docs/upgrading-to-2.9.3.md#uploads-server-side-callers).

- **Fix:** Save-time post-content sanitization (#1206) destroyed legitimate markup for untrusted authors and sanitized every programmatic save; untrusted `Post#content` now keeps structural, non-executable markup while stripping scripts and handlers. Also restores activation of the bundled `camaleon_first` theme. (Superseded by the reject-on-save gate in #1263.) [#1225](https://github.com/owen2345/camaleon-cms/pull/1225). [Upgrade notes](docs/upgrading-to-2.9.3.md#uploads-server-side-callers).

- **Fix:** Fallout from the native-STI conversion (#1173): rows with custom `taxonomy`/`post_class` raised `SubclassNotFound`; deleting a user orphaned their comments and destroyed their widgets; and wrong `inverse_of` declarations made `.owner` raise. All restored to 2.9.2 behavior. [#1224](https://github.com/owen2345/camaleon-cms/pull/1224). [Upgrade notes](docs/upgrading-to-2.9.3.md#reassign-orphaned-comments--pre-release-master-trackers-only).

- **Fix:** Six high-severity regressions introduced after 2.9.2, each pinned by a reproducing spec: engine boot on nginx/Apache static hosts, a plugin/theme config without a `helpers` key, `GET /search` 500, mixed-case PostgreSQL search, `/sitemap.html` crashes, and case-sensitive login/reset. [#1223](https://github.com/owen2345/camaleon-cms/pull/1223).

- **Fix:** Slug-uniqueness validation was silently inert on Rails 7.0+ — `UniqValidator`/`PostUniqValidator` pushed onto `errors[:base]`, which modern Rails discards, so duplicate slugs and recursive page hierarchies saved without complaint. Errors are registered with `errors.add` again. [#1222](https://github.com/owen2345/camaleon-cms/pull/1222). [Upgrade notes](docs/upgrading-to-2.9.3.md#content--editing).

- **Tests:** Feature specs now sign in by setting the auth cookie instead of driving the login form, and the sign-in actually verifies credentials; the form-driven flow lives on in `admin_form_sign_in`. [#1221](https://github.com/owen2345/camaleon-cms/pull/1221).

- **Tests:** The suite installs a single shared Camaleon site per run instead of before nearly every example, cutting a local full run from ~18 minutes to ~5; `init_site(fresh: true)` keeps a per-example site for multi-site UI specs. [#1220](https://github.com/owen2345/camaleon-cms/pull/1220).

- **Fix:** Admin headings and tooltips showed raw HTML entities instead of the characters they encode, so a site named `Ben & Jerry's` read `Ben &amp; Jerry&#39;s`. Affected site settings, the post edit form, the sites form, and the categories/tags indexes. [#1219](https://github.com/owen2345/camaleon-cms/pull/1219). [Upgrade notes](docs/upgrading-to-2.9.3.md#public-api-changes).

- **Security fix:** Stored XSS in two server-generated fragments. `PostDecorator#the_status` and `CustomFieldGroup#get_caption` built markup by interpolation and were rendered through `raw` without escaping the spliced values; both now escape and return a `SafeBuffer`. Thanks, Enrik Mustafa, for pressing the re-check. [#1218](https://github.com/owen2345/camaleon-cms/pull/1218). [Upgrade notes](docs/upgrading-to-2.9.3.md#content--editing).

- **Security fix:** Cross-site custom field group injection. The custom-fields controller wrote the submitted `assign_group` placement without checking ownership, so a manager on one site could stamp a group with another site's placement id and render it there, invisible to that site's admins (multi-site installs only). [#1217](https://github.com/owen2345/camaleon-cms/pull/1217). [Upgrade notes](docs/upgrading-to-2.9.3.md#cross-site-custom-field-groups-multi-site).

- **Fix:** The site settings form rendered every custom field group in the site, not just the site's own, so required fields on other content types blocked submit and were discarded anyway. `Site` now reads placement (`object_class`/`objectid`) instead of tenancy (`parent_id`). Reported as [#1124](https://github.com/owen2345/camaleon-cms/issues/1124). [#1216](https://github.com/owen2345/camaleon-cms/pull/1216). [Upgrade notes](docs/upgrading-to-2.9.3.md#public-api-changes).

- **Security fix:** HTML injection in `Hash#to_attr_format` and the bundled `cama_contact_form` plugin. `to_attr_format` used a Ruby string escape (inert in HTML) and interpolated attribute *names* verbatim; the contact form built markup by raw interpolation, so visitor input and form fields could inject script into the same-origin admin. Requires `cama_contact_form` 0.1.12. [#1215](https://github.com/owen2345/camaleon-cms/pull/1215) — thanks, Amir Aliu and Enrik Mustafa.

  **Breaking changes**

  - **The contact form refuses unsafe content instead of rewriting it** — content is stored and delivered verbatim, or the save is refused and the author told which setting to fix. An author holding `contact_form_unfiltered_html` is unaffected; a visitor's submission is refused whole. Ordinary writing (`Tom & Jerry`, `<br/>`, `Fish & Chips <today>`) still passes.
  - **`to_attr_format`** emits `&quot;` where it emitted `\"`, and drops pairs whose key is not a valid HTML attribute name. A plugin relying on the old output to inject markup will stop working.
  - **`to_attr_url_format`** emits `value.to_s.inspect`; it did not escape backslashes before. No callers in this repo.
  - **The role editor** gains "Allow unfiltered HTML in contact forms" (off for every role but `admin`), and now renders an `admin` role's permissions as held and locked, matching `can :manage, :all`.
  - **#1206's permission is renamed** `allow_unfiltered_html` → `post_content_unfiltered_html`. No migration: #1206 has not shipped in any release.
  - **The `cama_contact_form` dependency is raised to `~> 0.1.12`** (dropping the vulnerable 0.1.0 from its range); `bundle update camaleon_cms` is enough.

- **Security bumps** picked up while re-resolving `cama_contact_form`: rails 8.1.3 → 8.1.3.1, concurrent-ruby, erb, json, net-imap; Bundler 2.7.2 → 4.0.17, with both CI workflows pinning `rubygems: 4.0.17` to match. [#1215](https://github.com/owen2345/camaleon-cms/pull/1215).

- **Developer tooling:** Document when an OpenSpec change is archived — on the branch as part of the PR, not post-merge. `AGENTS.md` and `docs/ai/workflows.md` Phase 4 now say so. [#1214](https://github.com/owen2345/camaleon-cms/pull/1214).

- **Developer tooling:** Correct the skip-ci guidance in `docs/ai/workflows.md` — the marker is a per-push decision (omit until the PR has had one full check run), not an unconditional rule for the Phase 4 changelog commit. [#1214](https://github.com/owen2345/camaleon-cms/pull/1214).

- **Fix:** Report an unresolvable target in `Admin::UsersController#updated_ajax` in the action's own error format instead of an HTML error page, and switch the failure paths from `render inline:` (an ERB-injection sink on the `422` path) to `render plain:`. Not a security fix. [#1214](https://github.com/owen2345/camaleon-cms/pull/1214).

- **Developer tooling:** Capture the target-user resolution invariant for `Admin::UsersController` as the `user-target-resolution` OpenSpec capability and close the regression-coverage gap it exposed (new request specs for `update`/`destroy`/`impersonate`). No behavior change. [#1214](https://github.com/owen2345/camaleon-cms/pull/1214).

- **Security fix:** Close a user-existence oracle left by the profile IDOR fix in #1197 — `profile` authorized against the loaded record, so a nonexistent id 500ed while an existing one 302ed. Authorization is now decided from the request parameter before loading, and any bad `user_id` redirects with "Not found user." instead of 500ing. [#1213](https://github.com/owen2345/camaleon-cms/pull/1213).

- **Refactor:** De-duplicate the two uploader entry points (`RuntimeUploaderConcern` and `UploaderHelper`, 349 byte-identical lines) into shared `UploaderPipeline`/`UploaderImageProcessing`/`UploaderSupport` modules. Both entry points keep their full public API, so host apps, plugins and themes are unaffected. [#1212](https://github.com/owen2345/camaleon-cms/pull/1212).

- **Security fix:** Prevent rejected media uploads from persisting in the web-served staging directory — a rejected `data:` payload was still written to `public/tmp/<site_id>/` and served same-origin. Content is now scanned before staging, and staged files are removed on any failure. [#1211](https://github.com/owen2345/camaleon-cms/pull/1211) — thanks, Lukman Azri. [Upgrade notes](docs/upgrading-to-2.9.3.md#clear-the-upload-staging-directory).

- **Developer tooling:** Restructure the `AGENTS.md` docs tree for progressive disclosure — remove superseded process docs, consolidate reference docs, and add a `CLAUDE.md` import shim. [#1208](https://github.com/owen2345/camaleon-cms/pull/1208).

- **Developer tooling:** Add OpenSpec skills for Claude. [#1207](https://github.com/owen2345/camaleon-cms/pull/1207).

- **Security fix:** Fix stored XSS via unsanitized post content — add server-side sanitization to `Post#content` at save with role-based allowlisting, so untrusted contributors cannot inject scripts into `raw @post.the_content`. Also fixes `normalize_attrs` data loss on plain-text fields (e.g. `Name <user@domain.com>`). (Later superseded by the reject-on-save gate in #1263.) [#1206](https://github.com/owen2345/camaleon-cms/pull/1206) — thanks, Theodosis Paidakis.

- **Security fix:** Add defense-in-depth URL validation to the crop action — validate user-supplied HTTP/HTTPS URLs before the temporary upload pipeline, via a shared `cama_upload_url_error` helper. Same-site URLs are checked for path traversal only; remote URLs get full SSRF validation pinned to the validated IP to defeat DNS rebinding. [#1203](https://github.com/owen2345/camaleon-cms/pull/1203) — thanks, Theodosis Paidakis.

- **Security fix:** Fix path traversal bypass in file upload guards — canonicalize paths with `File.expand_path` before prefix validation at all four sinks, compare site URLs by host+port, and harden the `data:` branch against `name`-based traversal. Also bumps `loofah` and `rails-html-sanitizer`. [#1201](https://github.com/owen2345/camaleon-cms/pull/1201) — thanks, Jose Rivas (Zero Trust Offsec).

- **Security fix:** Fix SVG stored XSS via Nokogiri parse-based detection — replace the regex denylist with an XML parser that resolves entities, blocks `script`/`on*`/`javascript:`/`data:`/embed, and disables XXE. Add Rack middleware serving `/media/` SVGs with `nosniff` and `script-src 'none'`. [#1199](https://github.com/owen2345/camaleon-cms/pull/1199) — thanks, Jose Rivas (Zero Trust Offsec).

- **Security fix:** Fix arbitrary server-side file read via media upload — validate the path prefix before `File.open` in `upload_file` and `cama_tmp_upload`, coerce nil `formats` to `'*'`, and handle crop errors gracefully. [#1198](https://github.com/owen2345/camaleon-cms/pull/1198) — thanks, Jose Rivas (Zero Trust Offsec).

- **Security fix:** Fix profile IDOR in `Admin::UsersController#profile` — add an inline `authorize!` check when viewing another user, so low-privilege users can no longer enumerate arbitrary accounts. [#1197](https://github.com/owen2345/camaleon-cms/pull/1197) — thanks, Neo Andrew.

- **Security fix:** Fix improper authorization in the draft autosave endpoint — scope draft lookups to post type, add `authorize!` checks before draft mutations, and validate `post_parent` against a real post. [#1196](https://github.com/owen2345/camaleon-cms/pull/1196) — thanks, Enrik Mustafa and Óscar Uribe.

- **Security fix:** Prevent an SVG XSS bypass via missing animation event handlers (`onbegin`/`onend`/`onrepeat`) in the upload content filter, and DRY `UNSAFE_EVENT_PATTERNS` into the shared `CamaleonCms::ContentSecurity` module. [#1195](https://github.com/owen2345/camaleon-cms/pull/1195) — thanks, Mohamed Almuhaya.

- **Fix:** Restore legacy widget assignments, configured navigation order, and frontend plugin controller helper compatibility. [#1194](https://github.com/owen2345/camaleon-cms/pull/1194).

- **Developer tooling:** Add the OpenSpec planning workflow and agent guidance. [#1193](https://github.com/owen2345/camaleon-cms/pull/1193).

- **Security bumps:** Bump json, puma to 8.0.2, rubocop to 1.88.1, zeitwerk to 2.8.2 and other development gems, fixing all new Rubocop offenses. [#1186](https://github.com/owen2345/camaleon-cms/pull/1186).

- **Security fix:** Prevent account takeover in `Admin::UsersController#updated_ajax` by unifying target-user lookup and authorization. [#1185](https://github.com/owen2345/camaleon-cms/pull/1185) — thanks, Lukman Azri.

- **Fix:** Restore TinyMCE editor icons in development — `sprockets-rails` >= 3.5's asset-url post-processor rewrote the skin's relative font urls to an invalid root path; a `TinymceSkinSafeAssetUrlProcessor` now expands them to full logical paths for the skin only. [#1183](https://github.com/owen2345/camaleon-cms/pull/1183).

- **Fix:** Restore `object_class` scoping on `CustomField#metas` and `CustomFieldGroup#metas` — a #1173 regression dropped the scope, so a colliding numeric id read the wrong `_default` meta (visible as the theme-settings editor field rendering as a plain text box). [#1183](https://github.com/owen2345/camaleon-cms/pull/1183).

- **Refactor:** Finalize the Phase 6G runtime-concern decomposition — runtime concerns now `include` their helper modules (single source of truth) while keeping back-compat ivars for templates/plugins; restores several controller-context helpers, per-site theme view overrides, legacy-thumbnail fallbacks, plugin template lookup, Sprockets-4 asset precompilation, and localized-slug lookups. [#1183](https://github.com/owen2345/camaleon-cms/pull/1183).

- **Fix & Refactor:** Phase 5 — restore theme preview rendering (preview theme state, legacy ivars, preview hook dispatch, auto-created preview menus) and refactor the nav-menu helper onto request-scoped `CurrentRequest` state. [#1181](https://github.com/owen2345/camaleon-cms/pull/1181).

- **Refactor:** Replace Phase 4 session/shortcode/comment helper instance-variable state with request-scoped `CurrentRequest` state, preserving controller/view compatibility. [#1179](https://github.com/owen2345/camaleon-cms/pull/1179).

- **Refactor:** Replace Phase 3 admin/menu/taxonomy helper instance-variable state with `CurrentRequest`-backed state, keeping legacy taxonomy-list compatibility. [#1178](https://github.com/owen2345/camaleon-cms/pull/1178).

- **Refactor:** Replace Phase 2 frontend helper context (content, SEO, site helpers) with `CurrentRequest`-backed state. [#1177](https://github.com/owen2345/camaleon-cms/pull/1177).

- **Refactor:** Replace Phase 1 helper instance-variable state (content, hooks, html, theme helpers) with `CurrentRequest`-backed state. [#1176](https://github.com/owen2345/camaleon-cms/pull/1176).

- **Fix:** Restore admin preview locale compatibility for decorators and plugin helpers removed by #1166, preserving theme previews and admin-rendered frontend flows. [#1175](https://github.com/owen2345/camaleon-cms/pull/1175).

- **Security fix:** Fix Rails OutputSafety sinks while preserving menu and asset rendering — escape untrusted HTML in attack responses, media crop output, edit-link labels, hierarchy titles, and select options. [#1174](https://github.com/owen2345/camaleon-cms/pull/1174).

- **Refactor:** Implement native Rails STI for term taxonomies and posts, and add polymorphic `owner` associations for metas and custom-field records. [#1173](https://github.com/owen2345/camaleon-cms/pull/1173).

- **Style & tooling:** Add RuboCop plugin gems (performance, rails, capybara, factory_bot, rake, rspec_rails), fix hundreds of offenses across 92 files, and set the maximum line length to 120. [#1167](https://github.com/owen2345/camaleon-cms/pull/1167).

- **Style & testability:** Refactor HTML in Ruby code to Rails tags (`content_tag`, `tag`, `link_to`, `safe_join`) across 12 files, and add factories and specs for nav menus, the captcha helper, and `fix_post_order`. [#1172](https://github.com/owen2345/camaleon-cms/pull/1172).

- **Security fix:** Fix two unprotected redirects via `params[:return_to]` in `sessions_controller.rb` and `session_helper.rb` by routing through the existing `safe_redirect_url` helper. [#1168](https://github.com/owen2345/camaleon-cms/pull/1168).

- **Security, style, and cleanup:** Rubocop fixes part 1 — style/performance/rails offenses, dead-code removal, and `TargetRailsVersion` set to `6.1`. [#1168](https://github.com/owen2345/camaleon-cms/pull/1168).

- **Security fix:** Bump gems — Nokogiri to 1.19.3, action_text-trix, aws-sdk, puma, rubyzip, selenium-webdriver, sqlite3, Bundler 2.7.2. [#1170](https://github.com/owen2345/camaleon-cms/pull/1170).

- **Fix:** Decorator locale resolution and language context mixing (fixes issue #233) — move `cama_get_i18n_frontend` to the parent controller and rely on `I18n.locale`, so decorators use the site's frontend language in frontend context and the admin language in admin context. [#1166](https://github.com/owen2345/camaleon-cms/pull/1166).

- **Bug fix:** Fix thread-safety issues with `PluginRoutes.reload` causing persistent 500 errors — remove the reload from `plugins#index`/`themes#index` and guard route reloading/cache access with a `Monitor`. [#1163](https://github.com/owen2345/camaleon-cms/pull/1163).

- **Optimize `PluginRoutes.draw_gems` and `apps_dir`** — micro-optimizations for memory consumption and performance. [#1164](https://github.com/owen2345/camaleon-cms/pull/1164).

## [2.9.2](https://github.com/owen2345/camaleon-cms/tree/2.9.2) (2026-05-01)

**This release is fixing several security vulnerabilities! Please, upgrade ASAP!**

- **BREAKING CHANGE - Security fix:** Fix Broken Access Control (CWE-862) in MediaController, [#1147](https://github.com/owen2345/camaleon-cms/pull/1147)
  - Add consistent authorization checks to all MediaController endpoints requiring `:manage, :media` permission
  - Previously, only `index` and `ajax` actions checked authorization; other endpoints (`upload`, `download_private_file`, `crop`, `actions`) only checked authentication
  - All endpoints now protected by centralized `before_action :verify_media_authorization`
  - Thanks, Seoyoung Kang for reporting this
- **BREAKING CHANGE - Security fix:** Centralize plugin admin authorization in `PluginsAdminController`, [#1142](https://github.com/owen2345/camaleon-cms/pull/1142)
  - All plugin admin routes now require `manage :plugins` permission by default (fail-closed)
  - `/admin/plugins/*/settings` and related endpoints protected without per-controller opt-in
  - Third-party plugins (via Ruby gems like `cama_contact_form`, `cama_meta_tag`) automatically protected when inheriting from `PluginsAdminController`
  - Thanks, Amir Aliu and Enrik Mustafa for reporting this
- **BREAKING CHANGE - Security fix:** Restrict `select_eval` custom field type to authorized users only, [#1136](https://github.com/owen2345/camaleon-cms/pull/1136)
  - The `select_eval` field type can execute arbitrary Ruby code and now requires explicit permission
  - Added `select_eval` permission to User Roles UI (appears as "Select Eval" checkbox under Manager Permissions)
  - Users with 'admin' role automatically have full access (via `can :manage, :all`)
  - Non-admin users must be explicitly granted `select_eval: 1` permission in their role meta
  - Implemented `CurrentRequest` (ActiveSupport::CurrentAttributes) for thread-safe, request-scoped access to `current_user` and `current_site`
  - Added authorization checks at model layer: `CustomFieldGroup#add_field`, `CustomFieldGroup#add_fields`, and `CustomField` before_update callback
  - **Migration required:** See [docs/MIGRATION_SELECT_EVAL.md](docs/MIGRATION_SELECT_EVAL.md) for detailed upgrade instructions
  - **Security documentation:** See [Permissions & Security Guide](docs/security/permissions.md)
  - Run `bundle exec rake camaleon_cms:backfill_select_eval_permission` to fix the permission checkbox on admin roles
    - Thanks, Ik0nw, Thomas Wells, Amir Aliu & Enrik Mustafa, and l1nk for reporting this 
- **BREAKING CHANGE** - Add permissions for Custom Fields management in the admin area, [#1134](https://github.com/owen2345/camaleon-cms/pull/1134)
  - Existing installs upgrading to 2.9.2 should review the [migration guide](docs/upgrading-to-2.9.2.md)

- **Security fix:** Fix Brakeman vulnerabilities: dangerous eval in plugin_routes, path traversal in MediaController, and SQL injection in visibility_post_helper, [#1160](https://github.com/owen2345/camaleon-cms/pull/1160)
- **Security fix:** Fix Brakeman XSS vulnerabilities, [#1159](https://github.com/owen2345/camaleon-cms/pull/1159)
- **Security fix:** Fix mass assignment vulnerabilities in Categories, Widgets, Posts, Users, and other admin controllers, [#1158](https://github.com/owen2345/camaleon-cms/pull/1158)
- **Security fix:** Fix mass assignment vulnerabilities in NavMenusController, [#1157](https://github.com/owen2345/camaleon-cms/pull/1157)
- **Security fix:** Fix open redirect vulnerability in session helper via return_to cookie, [#1155](https://github.com/owen2345/camaleon-cms/pull/1155)
- **Security fix:** Fix reflected XSS vulnerability via `params[:info]` in flash messages, [#1154](https://github.com/owen2345/camaleon-cms/pull/1154)
- **Security fix:** Fix mass assignment and open redirect vulnerabilities in SitesController, [#1152](https://github.com/owen2345/camaleon-cms/pull/1152)
  - Replace `permit!` with strong `site_params` allowing only `:name`, `:slug`, `:description`
  - Redirect to `cama_admin_path` instead of `@site.the_admin_url` to prevent open redirect
- **Security fix:** Fix Stored XSS (CWE-79) in the_content helper, [#1149](https://github.com/owen2345/camaleon-cms/pull/1149)
  - The `the_content` helper was using `.html_safe` which bypassed Rails' XSS protection
  - Changed to use `sanitize()` which uses Rails' allowlist approach
  - Thanks, Pratik Karan for reporting this
- **Security fix:** Fix IDOR (CWE-639) in CategoriesController, [#1148](https://github.com/owen2345/camaleon-cms/pull/1148)
  - Users with category management permission for one Post Type could modify/delete categories from other Post Types by manipulating request parameters
  - Changed `set_category` to scope lookup to authorized `@post_type` instead of global lookup
  - Thanks, Seoyoung Kang for reporting this
- **Security fix:** Fix SSTI (Server-Side Template Injection) in test_email endpoint, [#1145](https://github.com/owen2345/camaleon-cms/pull/1145)
  - Replace `render inline:` with `render plain:` to prevent ERB evaluation of exception messages
  - This prevents authenticated admins from potentially executing arbitrary code via crafted error messages
  - Thanks, Amir Aliu and Enrik Mustafa for reporting this
- **Security fix:** Fix SQL Injection in `PostUniqValidator` (authenticated, boolean-based blind SQLi via post slug), [#1144](https://github.com/owen2345/camaleon-cms/pull/1144)
  - Use parameterized queries instead of string interpolation for slug validation
  - Thanks, Amir Aliu and Enrik Mustafa for reporting this
- **Security fix:** Fix Stored XSS in post title rendering, [#1143](https://github.com/owen2345/camaleon-cms/pull/1143)
  - Add HTML escaping to post titles when displayed in admin views (e.g., drafts list)
  - Thanks, Amir Aliu and Enrik Mustafa for reporting this
- **Security fix:** Upgrade development Rails to 8.1.3 and other gems, [#1141](https://github.com/owen2345/camaleon-cms/pull/1141)
- **Security fix:** Fix mass assignment vulnerability in user registration (cross-tenant account injection), [#1140](https://github.com/owen2345/camaleon-cms/pull/1140)
  - Replace `permit!` with explicit whitelist of allowed params in `SessionsController#user_permit_data`
  - Remove `params[:meta]` from user registration to prevent arbitrary meta injection
  - Thanks, Aryan Bhagat for reporting this
- **Security fix:** Add authorization checks for broken access control, [#1139](https://github.com/owen2345/camaleon-cms/pull/1139)
  - Thanks, Amir Aliu & Enrik Mustafa for reporting this 
- **Security fix:** Fix SSRF vulnerability in media URL upload, [#1133](https://github.com/owen2345/camaleon-cms/pull/1133)
  - Thanks, Minjun Lee for reporting this 
- **Security fix:** Bump `json`, `action_text-trix`, `bcrypt`, `loofah` to fix vulnerabilities, [#1132](https://github.com/owen2345/camaleon-cms/pull/1132)
- **Security fix:** Fix RCE in custom-field i18n rendering, [#1129](https://github.com/owen2345/camaleon-cms/pull/1129)
  - Thanks, Nguyen Trung Kien and Mohammad KH Yaseen for reporting this 
- **Security fix:** Fix path traversal in `CamaleonCmsAwsUploader`, [#1127](https://github.com/owen2345/camaleon-cms/pull/1127)
  - Thanks, William chengw625@gmail.com, Michael Loomis (@investigato), and Wade Sparks III from VulnCheck for reporting this 



- Add Brakeman and bundle-audit to CI, [#1161](https://github.com/owen2345/camaleon-cms/pull/1161)
- CI: Update `actions/checkout` to v6, [#1156](https://github.com/owen2345/camaleon-cms/pull/1156)
- CI: Use binstubs in CI, [#1151](https://github.com/owen2345/camaleon-cms/pull/1151)
- Security: Add `brakeman` and `bundle-audit` gems to development/test groups, [#1150](https://github.com/owen2345/camaleon-cms/pull/1150)
- Docs: Harden `AGENTS.md` to enforce agent workflow, [#1146](https://github.com/owen2345/camaleon-cms/pull/1146)
- Docs: Add `AGENTS.md` and AI agent documentation in `docs/ai/` for agent behavior, Rails/RSpec conventions, and project guidance, [#1138](https://github.com/owen2345/camaleon-cms/pull/1138)
- Fix: rewind Tempfile after scanning to avoid 0-byte uploads (regression fixed; tests added), [#1137](https://github.com/owen2345/camaleon-cms/pull/1137)
  - Thanks, Minjun Lee for reporting this
- Fix: Apply Rubocop style fixes, [#1131](https://github.com/owen2345/camaleon-cms/pull/1131)
- Dependencies: Bump `flatted` from 3.2.7 to 3.4.2, [#1130](https://github.com/owen2345/camaleon-cms/pull/1130)
- Fix: Add migration safe-guards and modernize migration code, [#1128](https://github.com/owen2345/camaleon-cms/pull/1128)
- Dependencies: Bump `minimatch` from 3.1.2 to 3.1.5, [#1126](https://github.com/owen2345/camaleon-cms/pull/1126)
- CI: Modernize CI, remove EOL Ruby/Rails versions, [#1125](https://github.com/owen2345/camaleon-cms/pull/1125)
- Dependencies: Bump `cross-spawn` from 7.0.3 to 7.0.6, [#1122](https://github.com/owen2345/camaleon-cms/pull/1122)
- Fix: Normalize widget behavior, [#1120](https://github.com/owen2345/camaleon-cms/pull/1120)
- Fix: Replace deprecated `JSON.fast_generate` with `generate`, [#1116](https://github.com/owen2345/camaleon-cms/pull/1116)

# [2.9.1](https://github.com/owen2345/camaleon-cms/tree/2.9.1) (2025-03-15)

**This release is fixing several security vulnerabilities! Please, upgrade ASAP!**

- **Security fix:** Mitigate a Privilege Escalation through a Mass Assignment, [fixing the `updated_ajax` action of admin 
UsersController to permit only legit params](https://github.com/owen2345/camaleon-cms/pull/1109)
  - Thanks Joshua Martinelle from Tenable cybersecurity company for reporting this
- **Security fix:** 
[Sanitize fields, comments, and metas against xss attacks](https://github.com/owen2345/camaleon-cms/pull/1113)
  - Thanks [glno815](https://github.com/glno815) for [reporting this](https://github.com/owen2345/camaleon-cms/issues/1103)
- Removed Gemfile.lock from .gitignore - [as recommended](https://github.com/owen2345/camaleon-cms/pull/1108)
- Fix requiring logger, because concurrent-ruby isn't doing this anymore
- [Avoid CI jobs duplication](https://github.com/owen2345/camaleon-cms/pull/1112)
- Restrict Chromedriver to 124.x version and selenium-webdriver to 4.23.0 to avoid test failures
  - Selenium isn't keeping pace with Chromes development of the Webdriver BiDi protocol, so several tests were 
intermittently failing, and with Chromedriver 134.x it became totally unusable. Let's wait for future fixes


# [2.9.0](https://github.com/owen2345/camaleon-cms/tree/2.9.0) (2025-01-06)
- Fix false positive on malicious upload check
- Add magic comment to silence Ruby 3.4 deprecation warnings
- **Feature:** Support custom aws endpoint
  -  Thanks [Grayson Chen](https://github.com/graysonchen) for crafting a PR adding this feature

# [2.8.3](https://github.com/owen2345/camaleon-cms/tree/2.8.3) (2024-09-16)

- Remove unused underscore.js
- Bump IntroJS to 7.2.0
- Upgrade jquery-validate to 1.21.0
  - Add messages for Arabic language
  - Add `methods_ln.js` files with regexps for DE, NL, and PT languages
  - Modify admin layout view to load the `methods_ln.js` file with a `javascript_include_tag` if the file exists
- Fix uploads to AWS S3 folders
  - Also, introduced the path traversal validation to the add_folder method, which was found unsafe

## [2.8.2](https://github.com/owen2345/camaleon-cms/tree/2.8.2) (2024-08-25)

- Bump AdminLTE to 2.3.11
  - Has several CSS fixes and doesn't yet require jQuery 3.x
- Fix `TermTaxonomy` attributes sanitizing to not remove translation tags in [\#1091] (https://github.com/owen2345/camaleon-cms/pull/1091)
- Add bootstrap.min.css.map
  - Works OK in the development environment if the `config.assets.debug = true` is set.

## [2.8.1](https://github.com/owen2345/camaleon-cms/tree/2.8.1) (2024-08-21)

**This release is fixing several security vulnerabilities! Please, upgrade ASAP!**

- Replace sass-rails with dartsass-sprockets
  - Remove `sass` and `sass-rails` gems from the main app's Gemfile when upgrading `camaleon_cms` to this version
- Fix colorpicker missing admin asset, adding it to `admin-manifest.css`
- **Security fix:** Mitigate arbitrary path write in uploader (GHSL-2024-182)
  - Thanks [Peter Stöckli](https://github.com/p-) for reporting and providing clear reproduction steps
- Add Rails 7.2 to stable testing on CI, point rails_edge to main branch
- **Security fix:** Mitigate arbitrary path traversal in download_private_file (GHSL-2024-183)
  - Thanks [Peter Stöckli](https://github.com/p-) for reporting and providing clear reproduction steps
- **Security fix:** Mitigate stored XSS through user file upload (GHSL-2024-184)
  - Thanks [Peter Stöckli](https://github.com/p-) for reporting and providing clear reproduction steps
- **Security fix:** Mitigate remote code execution through code injection (GHSL-2024-185)
  - Thanks [Peter Stöckli](https://github.com/p-) for reporting and providing clear reproduction steps
- **Security fix:** Mitigate arbitrary file delete vulnerability (GHSL-2024-186)
  - Thanks [Peter Stöckli](https://github.com/p-) for reporting and providing clear reproduction steps
- Use actions/checkout@v4 on CI to remove warning about deprecated Node JS version

## [2.8.0](https://github.com/owen2345/camaleon-cms/tree/2.8.0) (2024-07-26)
- Use jQuery 2.x - 2.2.4
  - **If there are `//= require jquery` clauses in the main application, replace them with `//= require jquery2`**
- Add Ruby 3.3 and Rails 7.2 to CI
- Replace Tuzitio links with `camaleon.website` and `http` with `https`
- On cama_site_check_existence, if site is unknown, use `allow_other_host: true` for redirection to main site
  - Starting from Rails 7.0 a redirection to other host will raise an exception unless the `redirect_to` method is
    called with the `allow_other_host: true` option
- Set sprocket-rails version to be at least 3.5.1
- Use MiniMime for mime types, because the MiniMagick 5.0 has no Image#mime_type
- Reimplement the temporary uploaded file removing, wrapping it in a bl…ock to make possible overriding the block in the app initializer to use an async job
- Sanitize name and description attrs of TermTaxonomy classes to prevent XSS attacks
- **Potentially breaking change:** Fix ActiveRecord deprecations from Rails 6.1
  - `fields`, `field_values`, and `field_groups` associations have been removed from the CustomFieldsRead mixin module
  - `custom_fields`, `custom_field_values`, and `custom_field_groups` associations should be used instead
  - Beware that the CustomFieldsRead mixin is included into the TermTaxonomy base model, PostDefault model, and UserMethods mixin

## [2.7.5](https://github.com/owen2345/camaleon-cms/tree/2.7.5) (2023-11-22)
- Fix the test email for non-main sites by [brian-kephart](https://github.com/brian-kephart) in [\#1050](https://github.com/owen2345/camaleon-cms/pull/1050)
- Bump semver from 7.3.8 to 7.5.3 by [dependabot](https://github.com/apps/dependabot) in [\#1057](https://github.com/owen2345/camaleon-cms/pull/1057)
- UserUrlValidator for SSRF mitigation by [texpert](https://github.com/texpert) in [\#1048](https://github.com/owen2345/camaleon-cms/pull/1048)
  - Thanks [paragbagul111](https://github.com/paragbagul111) for reporting the issue
- Bump word-wrap from 1.2.3 to 1.2.4 by [dependabot](https://github.com/apps/dependabot)  in [\#1059](https://github.com/owen2345/camaleon-cms/pull/1059)
- Remove webdrivers gem, which has no support for Chrome v115 [texpert](https://github.com/texpert) in [\#1060](https://github.com/owen2345/camaleon-cms/pull/1060)
- Fix JS after conversion from CoffeeScript [texpert](https://github.com/texpert) in [\#1062](https://github.com/owen2345/camaleon-cms/pull/1062)

## [2.7.4](https://github.com/owen2345/camaleon-cms/tree/2.7.4) (2023-04-11)
- Sanitize error messages when rendering them directly from the controller

## [2.7.3](https://github.com/owen2345/camaleon-cms/tree/2.7.3) (2023-04-07)
- Inclusion of CommonRelationships into subclasses is now performed in an inherited hook

## [2.7.2](https://github.com/owen2345/camaleon-cms/tree/2.7.2) (2023-03-24)
- Fix bug rendering category pages

## [2.7.1](https://github.com/owen2345/camaleon-cms/tree/2.7.1) (2023-03-22)
- Fix common relationships

## [2.7.0](https://github.com/owen2345/camaleon-cms/tree/2.7.0) (2023-03-22)
- Change some render calls from `inline` to `plain`
- Stop monkeypatching ActiveRecord::Base
  - Use CamaleonRecord, not ApplicationRecord, as a base class for the models
- Fix canonical URLs for translated sites
- Lint Ruby using RuboCop
- Lint JS using ESLint
- Use cama_contact_form v. 0.1.0
- Migrate CoffeeScript files to JS
- Do not redundantly compile default theme assets
- Remove temporary dependencies
- Add Ruby 3.2 to CI
- Require Rails 6+
- Require Ruby 2.7+

## [2.6.4](https://github.com/owen2345/camaleon-cms/tree/2.6.4) (2022-06-08)
- Reformat JSON comments for OJ compatibility
- Use OJ in testing
- Test for asset existence when running spec
- Fix some typos

## [2.6.3](https://github.com/owen2345/camaleon-cms/tree/2.6.3) (2022-03-11)
- Move glyphicons to correct folder

## [2.6.2](https://github.com/owen2345/camaleon-cms/tree/2.6.2) (2022-02-21)
- Fix TinyMCE icons
- Update welcome post
- Make sure built-in theme assets get compiled

## [2.6.1](https://github.com/owen2345/camaleon-cms/tree/2.6.1) (2021-12-7)
- Ruby 3.1 support
- Rails 7.0 support
- Require Ruby 2.6+
- Require Rails 5.2+

## [2.6.0.1](https://github.com/owen2345/camaleon-cms/tree/2.6.0.1) (2021-10-12)
- Fix comment injection vulnerability
- Fix DoS vulnerability when uploading empty SVG
- Log out user when admin changes their password
- Disallow uploading from local URLs to prevent SSRF

## [2.6.0](https://github.com/owen2345/camaleon-cms/tree/2.6.0) (2021-01-27)
- Add Moldavian language
- Separate locales in files per folders/namespaces
- Add unfilled strings to English locale
- Rails 6.1 support

## [2.5.3.1](https://github.com/owen2345/camaleon-cms/tree/2.5.3.1) (2020-08-04)
- Use non-digest-assets gem for using 3rd party assets (fix missing not found glyphicon fonts)

## [2.5.3](https://github.com/owen2345/camaleon-cms/tree/2.5.3) (2020-07-02)
- Russian locale additions and fixes
- Fix deprecation warnings present in Ruby 2.7 and Rails 6.0
- Fix admin error path
- Process shortcodes when evaluating widgets
- Add canonical option to seo
- Theme template include i18n
- Upgrade Bootstrap from 3.3.4 to 3.4.1

## [2.5.0](https://github.com/owen2345/camaleon-cms/tree/2.5.0) (2020-01-08)
- feat: sprockets 4 support
- feat: for sprockets 4, generate config manifest to precompile
- feat: precompile assets only for sprockets <= 3x
- fix: Rails 6 missing to_s for session id
- fix: preview error

## [2.4.6.7](https://github.com/owen2345/camaleon-cms/tree/2.4.6.7) (2019-08-05)
- Fixed rails 6 bundle install error
- Added https to default uri options
- Use default page if no other pages exist

## [2.4.6.4](https://github.com/owen2345/camaleon-cms/tree/2.4.6.6) (2019-08-05)
- Fixed posts slug index length
- Added support for rails 6
- Improved themes list UI

## [2.4.6.4](https://github.com/owen2345/camaleon-cms/tree/2.4.6.1) (2019-05-02)
- Updated aws-sdk dependency to include only s3 needed dependency available in aws-sdk v3+

## [2.4.6.3](https://github.com/owen2345/camaleon-cms/tree/2.4.6.1) (2019-05-02)
- Fixed cache plugin to support several domains/hosts

## [2.4.6.2](https://github.com/owen2345/camaleon-cms/tree/2.4.6.1) (2019-05-02)
- Fixed route errors for error for non static error pages

## [2.4.6.1](https://github.com/owen2345/camaleon-cms/tree/2.4.6.0) (2019-04-16)
- Fixed s3 nil error

## [2.4.6.0](https://github.com/owen2345/camaleon-cms/tree/2.4.6.0) (2019-04-05)
[Full Changelog](https://github.com/owen2345/camaleon-cms/compare/2.4.5.14...2.4.6.0)

- Cannot create site on Rails 6 [\#884](https://github.com/owen2345/camaleon-cms/issues/884)
- Loosen CanCanCan version restriction [\#886](https://github.com/owen2345/camaleon-cms/pull/886) ([brian-kephart](https://github.com/brian-kephart))
- Set config.belongs\_to\_required\_by\_default = false for Rails 6 [\#885](https://github.com/owen2345/camaleon-cms/pull/885) ([brian-kephart](https://github.com/brian-kephart))
- Use implicit return on case statement assignment [\#858](https://github.com/owen2345/camaleon-cms/pull/858) ([chukitow](https://github.com/chukitow))
- Fixed update posts to exclude slug verification in trash posts
- Updated min version of contact form plugin

## [2.4.5.14](https://github.com/owen2345/camaleon-cms/tree/2.4.5.14) (2019-03-24)
[Full Changelog](https://github.com/owen2345/camaleon-cms/compare/2.4.5.13...2.4.5.14)

**Closed issues:**

- Issue in production mode [\#882](https://github.com/owen2345/camaleon-cms/issues/882)
- Missing template themes/\[themename\]/views/single [\#875](https://github.com/owen2345/camaleon-cms/issues/875)

**Merged pull requests:**

- Use headless Chrome instead of Capybara-Webkit [\#881](https://github.com/owen2345/camaleon-cms/pull/881) ([brian-kephart](https://github.com/brian-kephart))
- apply fix in \#878 when site has a custom error page [\#880](https://github.com/owen2345/camaleon-cms/pull/880) ([brian-kephart](https://github.com/brian-kephart))

## [2.4.5.13](https://github.com/owen2345/camaleon-cms/tree/2.4.5.13) (2019-03-11)
[Full Changelog](https://github.com/owen2345/camaleon-cms/compare/2.4.5.12...2.4.5.13)

**Closed issues:**

- Contact form throws error on submission [\#877](https://github.com/owen2345/camaleon-cms/issues/877)
- "the\_avatar" showing as undefined. [\#874](https://github.com/owen2345/camaleon-cms/issues/874)
- PG::UndefinedFunction: ERROR: function lower\(boolean\) when searching in admin panel [\#866](https://github.com/owen2345/camaleon-cms/issues/866)
- SEO field is not saving for specific custom group [\#863](https://github.com/owen2345/camaleon-cms/issues/863)
- module CamaleonCms::UploaderHelper - north\_east north\_west params [\#860](https://github.com/owen2345/camaleon-cms/issues/860)
- Camaleon CMS in Rails 5, adding a new post the form disappear when updating the category [\#859](https://github.com/owen2345/camaleon-cms/issues/859)
- Intro Popups in the Admin Screen [\#781](https://github.com/owen2345/camaleon-cms/issues/781)

**Merged pull requests:**

- Restrict sqlite3 version due to Rails incompatibility [\#879](https://github.com/owen2345/camaleon-cms/pull/879) ([brian-kephart](https://github.com/brian-kephart))
- Fix 500 errors when missing theme CSS is requested [\#878](https://github.com/owen2345/camaleon-cms/pull/878) ([brian-kephart](https://github.com/brian-kephart))
- Revert "fixed S3 bucket options merge error" [\#873](https://github.com/owen2345/camaleon-cms/pull/873) ([owen2345](https://github.com/owen2345))
- fixed S3 bucket options merge error [\#872](https://github.com/owen2345/camaleon-cms/pull/872) ([superchell](https://github.com/superchell))
- changed aws-sdk dependency version for ActiveStorage support [\#870](https://github.com/owen2345/camaleon-cms/pull/870) ([superchell](https://github.com/superchell))
- Fix query builder bug when params\[:q\] specified [\#868](https://github.com/owen2345/camaleon-cms/pull/868) ([blaszczakphoto](https://github.com/blaszczakphoto))
- fixed url in hreflang link [\#831](https://github.com/owen2345/camaleon-cms/pull/831) ([superchell](https://github.com/superchell))

## [2.4.5.12](https://github.com/owen2345/camaleon-cms/tree/2.4.5.12) (2018-12-04)
[Full Changelog](https://github.com/owen2345/camaleon-cms/compare/2.4.5.11...2.4.5.12)

**Closed issues:**

- Broken Preview Function for Draft Post [\#861](https://github.com/owen2345/camaleon-cms/issues/861)

## [2.4.5.11](https://github.com/owen2345/camaleon-cms/tree/2.4.5.11) (2018-12-04)
[Full Changelog](https://github.com/owen2345/camaleon-cms/compare/camaleon_cms-2.4.5.11.gem...2.4.5.11)

## [camaleon_cms-2.4.5.11.gem](https://github.com/owen2345/camaleon-cms/tree/camaleon_cms-2.4.5.11.gem) (2018-12-04)
[Full Changelog](https://github.com/owen2345/camaleon-cms/compare/2.4.5.10...camaleon_cms-2.4.5.11.gem)

**Closed issues:**

- Some errors in apache proxy  [\#844](https://github.com/owen2345/camaleon-cms/issues/844)

**Merged pull requests:**

- image custom field remove button [\#857](https://github.com/owen2345/camaleon-cms/pull/857) ([superchell](https://github.com/superchell))

## [2.4.5.10](https://github.com/owen2345/camaleon-cms/tree/2.4.5.10) (2018-10-26)
[Full Changelog](https://github.com/owen2345/camaleon-cms/compare/2.4.5.7...2.4.5.10)

**Closed issues:**

- How to override \_data.js [\#855](https://github.com/owen2345/camaleon-cms/issues/855)
- Update the Website [\#848](https://github.com/owen2345/camaleon-cms/issues/848)
- How can I add new language ? [\#846](https://github.com/owen2345/camaleon-cms/issues/846)
- Site is down [\#840](https://github.com/owen2345/camaleon-cms/issues/840)
- Shortcode yield content  [\#838](https://github.com/owen2345/camaleon-cms/issues/838)
- Problems loading the Documentation [\#837](https://github.com/owen2345/camaleon-cms/issues/837)
- install problem [\#833](https://github.com/owen2345/camaleon-cms/issues/833)
- Route problem [\#827](https://github.com/owen2345/camaleon-cms/issues/827)
- Multilanguage and varchar field length issue [\#820](https://github.com/owen2345/camaleon-cms/issues/820)
- Test fix prevents testing plugins [\#817](https://github.com/owen2345/camaleon-cms/issues/817)
- Support for old Ruby/Rails versions [\#813](https://github.com/owen2345/camaleon-cms/issues/813)
- Images are not being created in different versions [\#808](https://github.com/owen2345/camaleon-cms/issues/808)
- Uploading image doesn't auto orient [\#786](https://github.com/owen2345/camaleon-cms/issues/786)
- post order problem [\#783](https://github.com/owen2345/camaleon-cms/issues/783)
- Cant create theme without sudo [\#771](https://github.com/owen2345/camaleon-cms/issues/771)
- Sprockets::FileNotFound in CamaleonCms::AdminController\#dashboard [\#763](https://github.com/owen2345/camaleon-cms/issues/763)
- AWS Media doesn't scale [\#757](https://github.com/owen2345/camaleon-cms/issues/757)
- Unable to add attachments to custom content type [\#753](https://github.com/owen2345/camaleon-cms/issues/753)
- Contact form throws error on submission [\#729](https://github.com/owen2345/camaleon-cms/issues/729)
- We're sorry, but something went wrong. If you are the application owner check the logs for more information. [\#728](https://github.com/owen2345/camaleon-cms/issues/728)
- Hi Owen [\#727](https://github.com/owen2345/camaleon-cms/issues/727)
- How to implement Paper Trials in Camaleon CMS? [\#725](https://github.com/owen2345/camaleon-cms/issues/725)
- Cannot add custom fields to custom user [\#719](https://github.com/owen2345/camaleon-cms/issues/719)
- Copy from Word into Rich editor? [\#717](https://github.com/owen2345/camaleon-cms/issues/717)
- Default user\_model? [\#715](https://github.com/owen2345/camaleon-cms/issues/715)
- Media gallery uses different path than actual path [\#714](https://github.com/owen2345/camaleon-cms/issues/714)
- Serve camaleon assets from cloudfront? [\#709](https://github.com/owen2345/camaleon-cms/issues/709)
- NoMethodError in CamaleonCms::Admin::InstallersController\#save [\#702](https://github.com/owen2345/camaleon-cms/issues/702)
- Redirect loop with existin devise model [\#699](https://github.com/owen2345/camaleon-cms/issues/699)
- Tags created with tag form do not appear [\#695](https://github.com/owen2345/camaleon-cms/issues/695)
- Tags for multiple post types [\#694](https://github.com/owen2345/camaleon-cms/issues/694)
- NoMethodError in CamaleonCms::Admin\#dashboard [\#687](https://github.com/owen2345/camaleon-cms/issues/687)
- Comment's submit flash messages doesn't shows [\#686](https://github.com/owen2345/camaleon-cms/issues/686)
- Error action save\_comment [\#685](https://github.com/owen2345/camaleon-cms/issues/685)
- NoMethodError in CamaleonCms::Admin::SessionsController\#login\_post [\#684](https://github.com/owen2345/camaleon-cms/issues/684)
- Authoring Posts plugin shows all users instead of current\_site.users [\#681](https://github.com/owen2345/camaleon-cms/issues/681)
- Contact Form Item not translate to chinese [\#606](https://github.com/owen2345/camaleon-cms/issues/606)
- Feature request [\#597](https://github.com/owen2345/camaleon-cms/issues/597)
- warning: already initialized constant JSON::\* [\#596](https://github.com/owen2345/camaleon-cms/issues/596)
- Can I migrate existing pages from BrowserCMS to CamaleonCMS? [\#595](https://github.com/owen2345/camaleon-cms/issues/595)
- I18n.backend translations not working [\#593](https://github.com/owen2345/camaleon-cms/issues/593)
- json pagination problem [\#584](https://github.com/owen2345/camaleon-cms/issues/584)
- Asset Undefined And Testing Repo [\#579](https://github.com/owen2345/camaleon-cms/issues/579)
- Unable to install. Command `gem 'camaleon\_cms'` not working. [\#573](https://github.com/owen2345/camaleon-cms/issues/573)
- Request Update Feature [\#572](https://github.com/owen2345/camaleon-cms/issues/572)
- Using Camaleon with existing database and models [\#567](https://github.com/owen2345/camaleon-cms/issues/567)
- Assign a template to a content-group global page [\#561](https://github.com/owen2345/camaleon-cms/issues/561)
- Bootstrap Sass variable and Mixin are also undefined with Camaleon CMS version 2.4 [\#560](https://github.com/owen2345/camaleon-cms/issues/560)
- Assets conflict [\#557](https://github.com/owen2345/camaleon-cms/issues/557)
- How to avoid N+1 queries in CamaleonCms? [\#556](https://github.com/owen2345/camaleon-cms/issues/556)
- Urgently BUG: Camaleon Version 2.1.1 does not upload file to S3 [\#555](https://github.com/owen2345/camaleon-cms/issues/555)
- Multiple Language: Editor field of other language doesn't show container body to input data [\#552](https://github.com/owen2345/camaleon-cms/issues/552)
- Integrate with an existing authentication system [\#545](https://github.com/owen2345/camaleon-cms/issues/545)
- Rspec tests are failing  [\#540](https://github.com/owen2345/camaleon-cms/issues/540)
- Server migration and image url problem [\#538](https://github.com/owen2345/camaleon-cms/issues/538)
- How to add leadpages to Camaleon [\#535](https://github.com/owen2345/camaleon-cms/issues/535)
- Multi Site: How to assign users to specific sites only? [\#525](https://github.com/owen2345/camaleon-cms/issues/525)
- Image uploader caching is not scalable [\#518](https://github.com/owen2345/camaleon-cms/issues/518)
- Creating a folder in image uploader should clear cache [\#517](https://github.com/owen2345/camaleon-cms/issues/517)
- Theme settings missing [\#513](https://github.com/owen2345/camaleon-cms/issues/513)
- Favicon Causes DNS issues.  [\#510](https://github.com/owen2345/camaleon-cms/issues/510)
- Image upload enhancements [\#509](https://github.com/owen2345/camaleon-cms/issues/509)
- Dynamic URLs for pagination [\#505](https://github.com/owen2345/camaleon-cms/issues/505)
- Test suite does not run [\#470](https://github.com/owen2345/camaleon-cms/issues/470)
- Setting Custom Homepage Via Theme Settings in Default Theme Not Working Correctly [\#467](https://github.com/owen2345/camaleon-cms/issues/467)
- How to create mobile app for Camaleon CMS and subdomains [\#462](https://github.com/owen2345/camaleon-cms/issues/462)
- Direction should be :asc or :desc [\#425](https://github.com/owen2345/camaleon-cms/issues/425)
- How to avoid numeric values in tags [\#403](https://github.com/owen2345/camaleon-cms/issues/403)
- NoMethodError in CamaleonCms::Frontend\#index [\#397](https://github.com/owen2345/camaleon-cms/issues/397)
- Is there a blogs json api? [\#393](https://github.com/owen2345/camaleon-cms/issues/393)
- Themes assets not found on production [\#348](https://github.com/owen2345/camaleon-cms/issues/348)
- Hang in Heroku/Dokku push-deploy [\#321](https://github.com/owen2345/camaleon-cms/issues/321)
- Add Custom field [\#319](https://github.com/owen2345/camaleon-cms/issues/319)
- Custom field types extendable by plugins [\#293](https://github.com/owen2345/camaleon-cms/issues/293)
- MIT License [\#292](https://github.com/owen2345/camaleon-cms/issues/292)
- New user role for basic info, theme setting and Contact Response [\#285](https://github.com/owen2345/camaleon-cms/issues/285)
- Specs not running [\#228](https://github.com/owen2345/camaleon-cms/issues/228)
- Pt-BR translation to admin [\#177](https://github.com/owen2345/camaleon-cms/issues/177)
- "Author Name" Confusion in SEO Settings [\#98](https://github.com/owen2345/camaleon-cms/issues/98)

**Merged pull requests:**

- Support Plugin / Theme usage and development [\#852](https://github.com/owen2345/camaleon-cms/pull/852) ([westonganger](https://github.com/westonganger))
- Fix upload to s3 for private files - Updated [\#851](https://github.com/owen2345/camaleon-cms/pull/851) ([westonganger](https://github.com/westonganger))
- Cleanup cruft in test output [\#850](https://github.com/owen2345/camaleon-cms/pull/850) ([westonganger](https://github.com/westonganger))
- Fix UX for Plugins Activate/Deactivate buttons [\#849](https://github.com/owen2345/camaleon-cms/pull/849) ([westonganger](https://github.com/westonganger))
- Update Project [\#847](https://github.com/owen2345/camaleon-cms/pull/847) ([westonganger](https://github.com/westonganger))
- Ability to search for a post by it's slug [\#841](https://github.com/owen2345/camaleon-cms/pull/841) ([tostasqb](https://github.com/tostasqb))
- fix login page logo [\#836](https://github.com/owen2345/camaleon-cms/pull/836) ([superchell](https://github.com/superchell))
- \[WIP\] Fix upload to s3 for private files [\#830](https://github.com/owen2345/camaleon-cms/pull/830) ([max2320](https://github.com/max2320))
- Add Lang Arabic in Admin Panel [\#828](https://github.com/owen2345/camaleon-cms/pull/828) ([Abd-El-Rahman-HSN](https://github.com/Abd-El-Rahman-HSN))
- Change Color MAIN NAVIGATION And Add Lang Arabic [\#826](https://github.com/owen2345/camaleon-cms/pull/826) ([Abd-El-Rahman-HSN](https://github.com/Abd-El-Rahman-HSN))
- added fix\_list\_elements parameter for TinyMCE [\#823](https://github.com/owen2345/camaleon-cms/pull/823) ([superchell](https://github.com/superchell))
- fixes owen2345/camaleon-cms\#820 [\#822](https://github.com/owen2345/camaleon-cms/pull/822) ([christianmeyer](https://github.com/christianmeyer))
- Remove TinyMCE test workaround that breaks plugin tests [\#819](https://github.com/owen2345/camaleon-cms/pull/819) ([brian-kephart](https://github.com/brian-kephart))
- added last opened folder in the media manager [\#818](https://github.com/owen2345/camaleon-cms/pull/818) ([superchell](https://github.com/superchell))
- Added translatable default value [\#816](https://github.com/owen2345/camaleon-cms/pull/816) ([superchell](https://github.com/superchell))
- Create build matrix in Travis CI and clarify supported versions [\#815](https://github.com/owen2345/camaleon-cms/pull/815) ([brian-kephart](https://github.com/brian-kephart))
- Custom fields groups of custom fields for posts belonging to the same category. [\#814](https://github.com/owen2345/camaleon-cms/pull/814) ([superchell](https://github.com/superchell))
- Cache bundle on Travis CI [\#811](https://github.com/owen2345/camaleon-cms/pull/811) ([brian-kephart](https://github.com/brian-kephart))
- Fix typos in README & gemspec [\#810](https://github.com/owen2345/camaleon-cms/pull/810) ([brian-kephart](https://github.com/brian-kephart))

## [2.4.5.7](https://github.com/owen2345/camaleon-cms/tree/2.4.5.7) (2018-05-15)
[Full Changelog](https://github.com/owen2345/camaleon-cms/compare/2.4.5.1...2.4.5.7)

**Closed issues:**

- image versions are not created [\#805](https://github.com/owen2345/camaleon-cms/issues/805)
- Plugin tests fail [\#799](https://github.com/owen2345/camaleon-cms/issues/799)
- Redirect after subscription [\#798](https://github.com/owen2345/camaleon-cms/issues/798)
- SVG uploads failing [\#787](https://github.com/owen2345/camaleon-cms/issues/787)
- Updating custom fields does not update parent [\#785](https://github.com/owen2345/camaleon-cms/issues/785)
- Image cropper is broken [\#782](https://github.com/owen2345/camaleon-cms/issues/782)
- wildcard ssl using nginx redirects page to localhost instead of main sub-domained site [\#780](https://github.com/owen2345/camaleon-cms/issues/780)
- \[Request\] Use Travis CI [\#778](https://github.com/owen2345/camaleon-cms/issues/778)
- There should be an endpoint for rendering a 404 page [\#772](https://github.com/owen2345/camaleon-cms/issues/772)
- translation missing: en.camaleon\_cms.admin.post\_type.private [\#768](https://github.com/owen2345/camaleon-cms/issues/768)
- Page not found not giving 404 status code [\#767](https://github.com/owen2345/camaleon-cms/issues/767)
- "wrong number of arguments \(given 1, expected 0\)" when using gretel [\#765](https://github.com/owen2345/camaleon-cms/issues/765)
- Create a folder with spaces breaks image path [\#756](https://github.com/owen2345/camaleon-cms/issues/756)
- ActionController::InvalidCrossOriginRequest: Security warning [\#742](https://github.com/owen2345/camaleon-cms/issues/742)
- Feature Request: Wordpress Import [\#34](https://github.com/owen2345/camaleon-cms/issues/34)

**Merged pull requests:**

- Fix plugin generator so plugin tests pass [\#807](https://github.com/owen2345/camaleon-cms/pull/807) ([brian-kephart](https://github.com/brian-kephart))
- fixed creating uploded image versions [\#806](https://github.com/owen2345/camaleon-cms/pull/806) ([superchell](https://github.com/superchell))
- added parent id data attribute in category list [\#804](https://github.com/owen2345/camaleon-cms/pull/804) ([superchell](https://github.com/superchell))
- added id attribute in category list table tag [\#800](https://github.com/owen2345/camaleon-cms/pull/800) ([superchell](https://github.com/superchell))
- added create and update post\_type hooks [\#797](https://github.com/owen2345/camaleon-cms/pull/797) ([superchell](https://github.com/superchell))
- added create category hooks [\#796](https://github.com/owen2345/camaleon-cms/pull/796) ([superchell](https://github.com/superchell))
- added post type edit link on post elements list page [\#795](https://github.com/owen2345/camaleon-cms/pull/795) ([superchell](https://github.com/superchell))
- more fixed russian translates [\#793](https://github.com/owen2345/camaleon-cms/pull/793) ([superchell](https://github.com/superchell))
- fixed russian translates [\#792](https://github.com/owen2345/camaleon-cms/pull/792) ([superchell](https://github.com/superchell))
- updated Fontawesome link [\#791](https://github.com/owen2345/camaleon-cms/pull/791) ([superchell](https://github.com/superchell))
- fix SVG thumbs on AWS [\#789](https://github.com/owen2345/camaleon-cms/pull/789) ([brian-kephart](https://github.com/brian-kephart))
- convert SVGs to JPEG when editing to avoid errors [\#788](https://github.com/owen2345/camaleon-cms/pull/788) ([brian-kephart](https://github.com/brian-kephart))
- Update camaleon\_cms.gemspec [\#784](https://github.com/owen2345/camaleon-cms/pull/784) ([gdurelle](https://github.com/gdurelle))
- Fix 'before\_upload' hook when uploading to local filesystem [\#775](https://github.com/owen2345/camaleon-cms/pull/775) ([brian-kephart](https://github.com/brian-kephart))
- Created endpoint for page not found [\#773](https://github.com/owen2345/camaleon-cms/pull/773) ([jpac-run](https://github.com/jpac-run))
- fix post\_order when no records [\#770](https://github.com/owen2345/camaleon-cms/pull/770) ([cestivan](https://github.com/cestivan))
- 767: Page not found not giving 404 status code [\#769](https://github.com/owen2345/camaleon-cms/pull/769) ([jpac-run](https://github.com/jpac-run))
- calc post order for persisted record only [\#766](https://github.com/owen2345/camaleon-cms/pull/766) ([cestivan](https://github.com/cestivan))
- Skip forgery check on .js files in /assets [\#764](https://github.com/owen2345/camaleon-cms/pull/764) ([brian-kephart](https://github.com/brian-kephart))
- fix post order bug when old posts are deleted [\#761](https://github.com/owen2345/camaleon-cms/pull/761) ([cestivan](https://github.com/cestivan))
- update will\_paginate column distribution [\#759](https://github.com/owen2345/camaleon-cms/pull/759) ([cestivan](https://github.com/cestivan))
- Slugify folder name when creating [\#758](https://github.com/owen2345/camaleon-cms/pull/758) ([tostasqb](https://github.com/tostasqb))
- Let a hook override the ability to see drafts [\#755](https://github.com/owen2345/camaleon-cms/pull/755) ([tostasqb](https://github.com/tostasqb))
- fix typo error [\#751](https://github.com/owen2345/camaleon-cms/pull/751) ([cestivan](https://github.com/cestivan))
- generate random character when slugify empty [\#750](https://github.com/owen2345/camaleon-cms/pull/750) ([cestivan](https://github.com/cestivan))
- fix post tag created without parent\_id bug [\#749](https://github.com/owen2345/camaleon-cms/pull/749) ([cestivan](https://github.com/cestivan))

## [2.4.5.1](https://github.com/owen2345/camaleon-cms/tree/2.4.5.1) (2018-01-09)
[Full Changelog](https://github.com/owen2345/camaleon-cms/compare/2.4.5...2.4.5.1)

**Closed issues:**

- 500 internal server error & can\_edit\_file? in Media [\#744](https://github.com/owen2345/camaleon-cms/issues/744)
- Any recommended approach to deploying from dev/staging to production? [\#743](https://github.com/owen2345/camaleon-cms/issues/743)
- A question about camaleon's asset [\#740](https://github.com/owen2345/camaleon-cms/issues/740)
- add new language to common.yml [\#736](https://github.com/owen2345/camaleon-cms/issues/736)
- the path to the media file breaks when the frontend and backend localizations do not match [\#733](https://github.com/owen2345/camaleon-cms/issues/733)
- Demo page crash [\#713](https://github.com/owen2345/camaleon-cms/issues/713)
- Timestamp of NavMenu and NavMenuItem not updated [\#539](https://github.com/owen2345/camaleon-cms/issues/539)
- TinyMCE Templates [\#463](https://github.com/owen2345/camaleon-cms/issues/463)

**Merged pull requests:**

- Replaces deprecated fields, field\_values and field\_groups associations [\#746](https://github.com/owen2345/camaleon-cms/pull/746) ([fmfdias](https://github.com/fmfdias))
-  Re \#740 modify admin-manifest file [\#741](https://github.com/owen2345/camaleon-cms/pull/741) ([lanzhiheng](https://github.com/lanzhiheng))
- added .svg extansion to validation image files method [\#739](https://github.com/owen2345/camaleon-cms/pull/739) ([superchell](https://github.com/superchell))

## [2.4.5](https://github.com/owen2345/camaleon-cms/tree/2.4.5) (2017-11-23)
[Full Changelog](https://github.com/owen2345/camaleon-cms/compare/2.4.4.6...2.4.5)

**Closed issues:**

- Unable to upload image: Internal Server Error [\#724](https://github.com/owen2345/camaleon-cms/issues/724)
- How to fix mixed content warnings when moving to production [\#722](https://github.com/owen2345/camaleon-cms/issues/722)
- Inactive site with no page selected is inaccessible [\#690](https://github.com/owen2345/camaleon-cms/issues/690)
- Camaleon store sources ? [\#356](https://github.com/owen2345/camaleon-cms/issues/356)

**Merged pull requests:**

- small fixes of Ukrainian language [\#734](https://github.com/owen2345/camaleon-cms/pull/734) ([superchell](https://github.com/superchell))
- Ukrainian localization [\#732](https://github.com/owen2345/camaleon-cms/pull/732) ([superchell](https://github.com/superchell))

## [2.4.4.6](https://github.com/owen2345/camaleon-cms/tree/2.4.4.6) (2017-11-01)
[Full Changelog](https://github.com/owen2345/camaleon-cms/compare/2.4.4.5...2.4.4.6)

**Closed issues:**

- No such file or directory @ dir\_initialize [\#720](https://github.com/owen2345/camaleon-cms/issues/720)
- Edit link visible when viewing post category while logged out [\#718](https://github.com/owen2345/camaleon-cms/issues/718)
- Visibility plugin bug: Published Date not ok in list view [\#710](https://github.com/owen2345/camaleon-cms/issues/710)
- Disable create new sites? [\#708](https://github.com/owen2345/camaleon-cms/issues/708)
- Dynamic admin URL at system.json ? [\#707](https://github.com/owen2345/camaleon-cms/issues/707)
- Can't see changes when assigning field group to User [\#704](https://github.com/owen2345/camaleon-cms/issues/704)

**Merged pull requests:**

- Fix \#710 Published Date not ok in list view [\#711](https://github.com/owen2345/camaleon-cms/pull/711) ([tostasqb](https://github.com/tostasqb))
- use custom user model name if it present [\#706](https://github.com/owen2345/camaleon-cms/pull/706) ([vikagalkina](https://github.com/vikagalkina))
- Added GIF file types to asset precompilation. [\#703](https://github.com/owen2345/camaleon-cms/pull/703) ([Vaidaz](https://github.com/Vaidaz))

## [2.4.4.5](https://github.com/owen2345/camaleon-cms/tree/2.4.4.5) (2017-10-09)
[Full Changelog](https://github.com/owen2345/camaleon-cms/compare/2.4.4.3...2.4.4.5)

**Closed issues:**

- mounting? [\#700](https://github.com/owen2345/camaleon-cms/issues/700)
- Migration does not work [\#692](https://github.com/owen2345/camaleon-cms/issues/692)
- Image custom field [\#294](https://github.com/owen2345/camaleon-cms/issues/294)

## [2.4.4.3](https://github.com/owen2345/camaleon-cms/tree/2.4.4.3) (2017-10-02)
[Full Changelog](https://github.com/owen2345/camaleon-cms/compare/2.4.4.2...2.4.4.3)

## [2.4.4.2](https://github.com/owen2345/camaleon-cms/tree/2.4.4.2) (2017-10-02)
[Full Changelog](https://github.com/owen2345/camaleon-cms/compare/2.4.4...2.4.4.2)

**Closed issues:**

- ActiveModel::UnknownAttributeError in CamaleonCms::Admin::InstallersController\#save [\#698](https://github.com/owen2345/camaleon-cms/issues/698)
- Support with Gitter? [\#697](https://github.com/owen2345/camaleon-cms/issues/697)

## [2.4.4](https://github.com/owen2345/camaleon-cms/tree/2.4.4) (2017-09-30)
[Full Changelog](https://github.com/owen2345/camaleon-cms/compare/2.4.3.12...2.4.4)

**Closed issues:**

- Not working: users\_share\_sites = false [\#691](https://github.com/owen2345/camaleon-cms/issues/691)
- Assets compilation failing working with webpack [\#688](https://github.com/owen2345/camaleon-cms/issues/688)
- Can't access admin panel for inactive site [\#682](https://github.com/owen2345/camaleon-cms/issues/682)
- Application stops working [\#680](https://github.com/owen2345/camaleon-cms/issues/680)
- Validation with contact\_form [\#679](https://github.com/owen2345/camaleon-cms/issues/679)
- Plugin generator creates duplicate routes in Gemfile [\#663](https://github.com/owen2345/camaleon-cms/issues/663)
- undefined method `saved\_change\_to\_attribute?' for \#\<CamaleonCms::Site:0x007ff468a826b8\> [\#651](https://github.com/owen2345/camaleon-cms/issues/651)

**Merged pull requests:**

- bump cancancan version [\#696](https://github.com/owen2345/camaleon-cms/pull/696) ([wuboy0307](https://github.com/wuboy0307))
- Added hooks for media support [\#693](https://github.com/owen2345/camaleon-cms/pull/693) ([tostasqb](https://github.com/tostasqb))
- Allow login to inactive sites [\#683](https://github.com/owen2345/camaleon-cms/pull/683) ([brian-kephart](https://github.com/brian-kephart))

## [2.4.3.12](https://github.com/owen2345/camaleon-cms/tree/2.4.3.12) (2017-08-13)
[Full Changelog](https://github.com/owen2345/camaleon-cms/compare/2.4.3.11...2.4.3.12)

**Closed issues:**

- Query to find all object with a certain custom field value [\#673](https://github.com/owen2345/camaleon-cms/issues/673)
- Template is missing [\#612](https://github.com/owen2345/camaleon-cms/issues/612)

**Merged pull requests:**

- Remove outdated data in the session [\#678](https://github.com/owen2345/camaleon-cms/pull/678) ([aspirewit](https://github.com/aspirewit))
- Contrib dev [\#677](https://github.com/owen2345/camaleon-cms/pull/677) ([haffla](https://github.com/haffla))
- fix method to delete folders [\#676](https://github.com/owen2345/camaleon-cms/pull/676) ([haffla](https://github.com/haffla))

## [2.4.3.11](https://github.com/owen2345/camaleon-cms/tree/2.4.3.11) (2017-08-01)
[Full Changelog](https://github.com/owen2345/camaleon-cms/compare/2.4.3.10...2.4.3.11)

**Closed issues:**

- show/hide custom fields based on another custom fields value [\#671](https://github.com/owen2345/camaleon-cms/issues/671)
- Loop on the multiple group custom fields on the FO [\#668](https://github.com/owen2345/camaleon-cms/issues/668)
- Can't create new custom\_field\_group [\#666](https://github.com/owen2345/camaleon-cms/issues/666)
- Changer order back office [\#665](https://github.com/owen2345/camaleon-cms/issues/665)
- Ukrainian Flag Image [\#664](https://github.com/owen2345/camaleon-cms/issues/664)
- Import Script to Camaleon CMS Database [\#659](https://github.com/owen2345/camaleon-cms/issues/659)
- Content group slug on multiple sites [\#655](https://github.com/owen2345/camaleon-cms/issues/655)
- Multiple Files Uploading [\#653](https://github.com/owen2345/camaleon-cms/issues/653)

**Merged pull requests:**

- fix paths in cache methods [\#670](https://github.com/owen2345/camaleon-cms/pull/670) ([brian-kephart](https://github.com/brian-kephart))
- Add option to invalidate Front Cache rather than deleting it [\#669](https://github.com/owen2345/camaleon-cms/pull/669) ([brian-kephart](https://github.com/brian-kephart))

## [2.4.3.10](https://github.com/owen2345/camaleon-cms/tree/2.4.3.10) (2017-07-08)
[Full Changelog](https://github.com/owen2345/camaleon-cms/compare/2.4.3.7...2.4.3.10)

**Closed issues:**

- incomplete response in production env [\#661](https://github.com/owen2345/camaleon-cms/issues/661)
- \[Question\] Add fields to post category [\#656](https://github.com/owen2345/camaleon-cms/issues/656)
- admin post\_types page fail to load from time to time [\#634](https://github.com/owen2345/camaleon-cms/issues/634)
- Feature Request: Memcached/Redis support [\#609](https://github.com/owen2345/camaleon-cms/issues/609)

**Merged pull requests:**

- Fix custom fields group issue on Rails 5.1.1 [\#667](https://github.com/owen2345/camaleon-cms/pull/667) ([max2320](https://github.com/max2320))
- Use Rails cache store in Front Cache plugin [\#662](https://github.com/owen2345/camaleon-cms/pull/662) ([brian-kephart](https://github.com/brian-kephart))
- Cast parameters to hash to avoid error in rails 5 [\#660](https://github.com/owen2345/camaleon-cms/pull/660) ([sudoaza](https://github.com/sudoaza))
- upload files sequentially [\#658](https://github.com/owen2345/camaleon-cms/pull/658) ([haffla](https://github.com/haffla))
- using content slug instead of id to prevent conflict between multiple sites [\#657](https://github.com/owen2345/camaleon-cms/pull/657) ([phlcastro](https://github.com/phlcastro))
- fix error when using another model for authentication \(ie.: devise\) [\#654](https://github.com/owen2345/camaleon-cms/pull/654) ([phlcastro](https://github.com/phlcastro))
- memory leak in plugin routes [\#652](https://github.com/owen2345/camaleon-cms/pull/652) ([niedfelj](https://github.com/niedfelj))

## [2.4.3.7](https://github.com/owen2345/camaleon-cms/tree/2.4.3.7) (2017-06-09)
[Full Changelog](https://github.com/owen2345/camaleon-cms/compare/2.4.3...2.4.3.7)

**Closed issues:**

- Incomplete Documentation for Draper patch for Rails 5 [\#646](https://github.com/owen2345/camaleon-cms/issues/646)
- the\_related\_posts returns duplicate records [\#637](https://github.com/owen2345/camaleon-cms/issues/637)
- Title tags truncated to 65 chars [\#635](https://github.com/owen2345/camaleon-cms/issues/635)
- db:migrate StandardError Directly inheriting from ActiveRecord::Migration [\#625](https://github.com/owen2345/camaleon-cms/issues/625)
- Front Cache problem with Rails 5.1 [\#624](https://github.com/owen2345/camaleon-cms/issues/624)
- SEO fields not translate to other languages [\#621](https://github.com/owen2345/camaleon-cms/issues/621)
- default slug from title.to\_url [\#619](https://github.com/owen2345/camaleon-cms/issues/619)
- remove pluralize for some locales [\#618](https://github.com/owen2345/camaleon-cms/issues/618)
- TinyMCE error after upgrading to 2.4.3.2 [\#617](https://github.com/owen2345/camaleon-cms/issues/617)
- How to display different versions/dimensions of an image  [\#614](https://github.com/owen2345/camaleon-cms/issues/614)
- User Roles Disabled [\#613](https://github.com/owen2345/camaleon-cms/issues/613)
- Frontend routes issue [\#600](https://github.com/owen2345/camaleon-cms/issues/600)
- Customize email template [\#599](https://github.com/owen2345/camaleon-cms/issues/599)
- How to get the contact form to actually send the emails [\#598](https://github.com/owen2345/camaleon-cms/issues/598)
- Can I migrate existing pages from BrowserCMS to CamaleonCMS? [\#594](https://github.com/owen2345/camaleon-cms/issues/594)
- Validation error [\#591](https://github.com/owen2345/camaleon-cms/issues/591)
- how can I override default\_url\_options [\#590](https://github.com/owen2345/camaleon-cms/issues/590)
- Probably typo in posts controller [\#586](https://github.com/owen2345/camaleon-cms/issues/586)
- upload\_file method in rake task [\#585](https://github.com/owen2345/camaleon-cms/issues/585)
- How to filter featured posts from a specific category [\#583](https://github.com/owen2345/camaleon-cms/issues/583)
- real estate website functionality [\#582](https://github.com/owen2345/camaleon-cms/issues/582)
- Missing pagination in admin user list [\#581](https://github.com/owen2345/camaleon-cms/issues/581)
- Display the featured image [\#580](https://github.com/owen2345/camaleon-cms/issues/580)
- How to loop through custom fields content [\#578](https://github.com/owen2345/camaleon-cms/issues/578)
- MiniMagick::Error when cropping [\#577](https://github.com/owen2345/camaleon-cms/issues/577)
- Can a custom post type be child of another custom post ? [\#576](https://github.com/owen2345/camaleon-cms/issues/576)
- Feature request: title tag for User profiles [\#575](https://github.com/owen2345/camaleon-cms/issues/575)
- S3 errors [\#571](https://github.com/owen2345/camaleon-cms/issues/571)
- Is there a function like blogcard or linkcard? [\#570](https://github.com/owen2345/camaleon-cms/issues/570)
- Colorpicker field type throws JS bugs in console and does not work [\#569](https://github.com/owen2345/camaleon-cms/issues/569)
- Warning: already initialized constant Cama::User [\#566](https://github.com/owen2345/camaleon-cms/issues/566)
- Wrong shortcode post search? [\#565](https://github.com/owen2345/camaleon-cms/issues/565)
- Enable ability to programatically tie a custom field to a post type [\#564](https://github.com/owen2345/camaleon-cms/issues/564)
- All users are have the permissions to update into admin user [\#563](https://github.com/owen2345/camaleon-cms/issues/563)
- Programatically enable custom field groups with multiple groups [\#562](https://github.com/owen2345/camaleon-cms/issues/562)
- No route matches {:action=\>"search", :controller=\>"camaleon\_cms/frontend", :label=\>"search", :slug=\>"welcome"} missing required keys: \[:label\] [\#558](https://github.com/owen2345/camaleon-cms/issues/558)

**Merged pull requests:**

- remove deprecated method 'render :text' [\#650](https://github.com/owen2345/camaleon-cms/pull/650) ([brian-kephart](https://github.com/brian-kephart))
- fix I18n.backend translations [\#649](https://github.com/owen2345/camaleon-cms/pull/649) ([wuboy0307](https://github.com/wuboy0307))
- Update application\_decorator.rb [\#648](https://github.com/owen2345/camaleon-cms/pull/648) ([gordienko](https://github.com/gordienko))
- Fixed NoMethodError undefined method 'paginate' for comments [\#644](https://github.com/owen2345/camaleon-cms/pull/644) ([pulkit21](https://github.com/pulkit21))
- add draft\_child to slug validation [\#643](https://github.com/owen2345/camaleon-cms/pull/643) ([haffla](https://github.com/haffla))
- wrap custom fields setter in activerecord transaction [\#642](https://github.com/owen2345/camaleon-cms/pull/642) ([niedfelj](https://github.com/niedfelj))
- fix restoring of drafts [\#641](https://github.com/owen2345/camaleon-cms/pull/641) ([haffla](https://github.com/haffla))
- Update post\_decorator.rb [\#639](https://github.com/owen2345/camaleon-cms/pull/639) ([brian-kephart](https://github.com/brian-kephart))
- Added PNG and JPG file types to asset precompilation. [\#638](https://github.com/owen2345/camaleon-cms/pull/638) ([WMPayne](https://github.com/WMPayne))
- Wording change [\#636](https://github.com/owen2345/camaleon-cms/pull/636) ([aspirewit](https://github.com/aspirewit))
- prevent nav menu item field 'kind' to be the empty string [\#633](https://github.com/owen2345/camaleon-cms/pull/633) ([haffla](https://github.com/haffla))
- Add the updated\_category hook [\#632](https://github.com/owen2345/camaleon-cms/pull/632) ([aspirewit](https://github.com/aspirewit))
- Add missing Chinese translation [\#631](https://github.com/owen2345/camaleon-cms/pull/631) ([aspirewit](https://github.com/aspirewit))
- Sanitize the filename of uploaded file [\#628](https://github.com/owen2345/camaleon-cms/pull/628) ([aspirewit](https://github.com/aspirewit))
- Improve media manager style [\#626](https://github.com/owen2345/camaleon-cms/pull/626) ([aspirewit](https://github.com/aspirewit))
- Improve gem plugin generator [\#623](https://github.com/owen2345/camaleon-cms/pull/623) ([aspirewit](https://github.com/aspirewit))
- Reassign comments after destroy user [\#622](https://github.com/owen2345/camaleon-cms/pull/622) ([aspirewit](https://github.com/aspirewit))
- translate post type title in posts custom field [\#620](https://github.com/owen2345/camaleon-cms/pull/620) ([haffla](https://github.com/haffla))
- delete file only when it exists [\#616](https://github.com/owen2345/camaleon-cms/pull/616) ([yfractal](https://github.com/yfractal))
- fix invalid key causes validate\_file\_format throw exception [\#615](https://github.com/owen2345/camaleon-cms/pull/615) ([yfractal](https://github.com/yfractal))
- Fix frontend routes issues [\#611](https://github.com/owen2345/camaleon-cms/pull/611) ([aspirewit](https://github.com/aspirewit))
- add missing chinese translation [\#610](https://github.com/owen2345/camaleon-cms/pull/610) ([yfractal](https://github.com/yfractal))
- add trash/restore hooks [\#608](https://github.com/owen2345/camaleon-cms/pull/608) ([haffla](https://github.com/haffla))
- To restrict user change role [\#607](https://github.com/owen2345/camaleon-cms/pull/607) ([aspirewit](https://github.com/aspirewit))
- Fix test cases [\#605](https://github.com/owen2345/camaleon-cms/pull/605) ([aspirewit](https://github.com/aspirewit))
- Removed some automatic pluralizes [\#604](https://github.com/owen2345/camaleon-cms/pull/604) ([aspirewit](https://github.com/aspirewit))
- Add missing Chinese translation [\#603](https://github.com/owen2345/camaleon-cms/pull/603) ([aspirewit](https://github.com/aspirewit))
- Allow the host application to override the translation [\#602](https://github.com/owen2345/camaleon-cms/pull/602) ([aspirewit](https://github.com/aspirewit))
- Revised simplified Chinese translation [\#601](https://github.com/owen2345/camaleon-cms/pull/601) ([aspirewit](https://github.com/aspirewit))
- add translation for logo upload [\#589](https://github.com/owen2345/camaleon-cms/pull/589) ([wuboy0307](https://github.com/wuboy0307))
- German translation - complement [\#574](https://github.com/owen2345/camaleon-cms/pull/574) ([haffla](https://github.com/haffla))
- German translation [\#559](https://github.com/owen2345/camaleon-cms/pull/559) ([haffla](https://github.com/haffla))

## [2.4.3](https://github.com/owen2345/camaleon-cms/tree/2.4.3) (2017-01-07)
[Full Changelog](https://github.com/owen2345/camaleon-cms/compare/2.4.2...2.4.3)

**Closed issues:**

- "Constrain proportions" can't be deselected in editor [\#554](https://github.com/owen2345/camaleon-cms/issues/554)
- Error when saving posts [\#553](https://github.com/owen2345/camaleon-cms/issues/553)

## [2.4.2](https://github.com/owen2345/camaleon-cms/tree/2.4.2) (2016-12-21)
[Full Changelog](https://github.com/owen2345/camaleon-cms/compare/2.4.1...2.4.2)

## [2.4.1](https://github.com/owen2345/camaleon-cms/tree/2.4.1) (2016-12-21)
[Full Changelog](https://github.com/owen2345/camaleon-cms/compare/2.4.0...2.4.1)

**Closed issues:**

- Could you please add haml for designing template? [\#551](https://github.com/owen2345/camaleon-cms/issues/551)
- Coffeescript is not defined [\#550](https://github.com/owen2345/camaleon-cms/issues/550)
- Allow Each Page's Meta Tags to be Editable [\#547](https://github.com/owen2345/camaleon-cms/issues/547)

## [2.4.0](https://github.com/owen2345/camaleon-cms/tree/2.4.0) (2016-12-15)
[Full Changelog](https://github.com/owen2345/camaleon-cms/compare/2.3.7...2.4.0)

**Closed issues:**

- NotNullViolation [\#548](https://github.com/owen2345/camaleon-cms/issues/548)

## [2.3.7](https://github.com/owen2345/camaleon-cms/tree/2.3.7) (2016-12-12)
[Full Changelog](https://github.com/owen2345/camaleon-cms/compare/2.3.6...2.3.7)

**Closed issues:**

- Method overwrite warning when precompiling [\#549](https://github.com/owen2345/camaleon-cms/issues/549)
- RSS feed error [\#544](https://github.com/owen2345/camaleon-cms/issues/544)
- 500 Internal Server Error [\#541](https://github.com/owen2345/camaleon-cms/issues/541)
- Problem with setting post dates [\#534](https://github.com/owen2345/camaleon-cms/issues/534)
- Typo [\#533](https://github.com/owen2345/camaleon-cms/issues/533)
- Question about login [\#532](https://github.com/owen2345/camaleon-cms/issues/532)
- S3 upload options [\#531](https://github.com/owen2345/camaleon-cms/issues/531)
- Deprecation warning [\#530](https://github.com/owen2345/camaleon-cms/issues/530)
- parent\_auth\_token [\#529](https://github.com/owen2345/camaleon-cms/issues/529)
- Request: async loading with cama\_draw\_custom\_assets [\#521](https://github.com/owen2345/camaleon-cms/issues/521)
- Edit link visible when viewing post category while logged out [\#520](https://github.com/owen2345/camaleon-cms/issues/520)
- How to route subdomain to its own domain [\#514](https://github.com/owen2345/camaleon-cms/issues/514)
- Separate URLs for admin and public site [\#507](https://github.com/owen2345/camaleon-cms/issues/507)
- List of available plugins [\#497](https://github.com/owen2345/camaleon-cms/issues/497)
- TypeError in CamaleonCms::Admin::SettingsController\#save\_theme [\#496](https://github.com/owen2345/camaleon-cms/issues/496)
- Theme per Site [\#493](https://github.com/owen2345/camaleon-cms/issues/493)
- How can I Override FrontendController [\#492](https://github.com/owen2345/camaleon-cms/issues/492)
- Rails 5 [\#487](https://github.com/owen2345/camaleon-cms/issues/487)
- Rails console not running [\#485](https://github.com/owen2345/camaleon-cms/issues/485)
- Use only Admin portal of Camaleon with Rails 4 application [\#483](https://github.com/owen2345/camaleon-cms/issues/483)
- Assigning Custom Field Group to Users has no effects. [\#477](https://github.com/owen2345/camaleon-cms/issues/477)
- adding gem to my plugin [\#468](https://github.com/owen2345/camaleon-cms/issues/468)
- Creating content group in rails 5 [\#458](https://github.com/owen2345/camaleon-cms/issues/458)
- ActiveModel::ForbiddenAttributesError Rails 5 [\#450](https://github.com/owen2345/camaleon-cms/issues/450)
- Feature Request: External Link should have target. [\#444](https://github.com/owen2345/camaleon-cms/issues/444)
- Unable to upload media files. [\#418](https://github.com/owen2345/camaleon-cms/issues/418)
- Changing theme reverting back footer info [\#309](https://github.com/owen2345/camaleon-cms/issues/309)
- How to enable amazon S3 storage for all subdomains [\#270](https://github.com/owen2345/camaleon-cms/issues/270)

**Merged pull requests:**

- Adds ButterCMS sponsorship [\#542](https://github.com/owen2345/camaleon-cms/pull/542) ([rogerjin12](https://github.com/rogerjin12))
- Add translations in zh-CN [\#537](https://github.com/owen2345/camaleon-cms/pull/537) ([cheenwe](https://github.com/cheenwe))
- Cleanup and improvements in custom fields classes [\#528](https://github.com/owen2345/camaleon-cms/pull/528) ([sabinahofmann](https://github.com/sabinahofmann))
- Cleanup category class [\#527](https://github.com/owen2345/camaleon-cms/pull/527) ([sabinahofmann](https://github.com/sabinahofmann))
- cleanup and improvements in ability class [\#526](https://github.com/owen2345/camaleon-cms/pull/526) ([sabinahofmann](https://github.com/sabinahofmann))
- Revert "code cleanup in models" [\#523](https://github.com/owen2345/camaleon-cms/pull/523) ([owen2345](https://github.com/owen2345))
- code cleanup in models [\#522](https://github.com/owen2345/camaleon-cms/pull/522) ([sabinahofmann](https://github.com/sabinahofmann))
- Treat username case insensitively when logging in [\#516](https://github.com/owen2345/camaleon-cms/pull/516) ([p-decoraid](https://github.com/p-decoraid))
-  Fix user agent check to work in test environment.  [\#515](https://github.com/owen2345/camaleon-cms/pull/515) ([p-decoraid](https://github.com/p-decoraid))
- Reenable expect syntax as it was used in examples [\#512](https://github.com/owen2345/camaleon-cms/pull/512) ([p-decoraid](https://github.com/p-decoraid))
- Fix checkbox custom fields always being checked in admin [\#511](https://github.com/owen2345/camaleon-cms/pull/511) ([p-decoraid](https://github.com/p-decoraid))
- Lowercase user email addresses [\#508](https://github.com/owen2345/camaleon-cms/pull/508) ([p-decoraid](https://github.com/p-decoraid))
- Fix spelling of AWS S3 [\#506](https://github.com/owen2345/camaleon-cms/pull/506) ([p-decoraid](https://github.com/p-decoraid))
- Added Gemfile.lock to gitignore file [\#504](https://github.com/owen2345/camaleon-cms/pull/504) ([mazharoddin](https://github.com/mazharoddin))
- Explicitly include plugin helper dependency into hooks helper [\#503](https://github.com/owen2345/camaleon-cms/pull/503) ([p-decoraid](https://github.com/p-decoraid))
- Fix some spelling errors [\#502](https://github.com/owen2345/camaleon-cms/pull/502) ([p-decoraid](https://github.com/p-decoraid))
- just make models more readable [\#501](https://github.com/owen2345/camaleon-cms/pull/501) ([p-decoraid](https://github.com/p-decoraid))
- Just a gemfile.lock update [\#500](https://github.com/owen2345/camaleon-cms/pull/500) ([p-decoraid](https://github.com/p-decoraid))
- Drop executable bits on files that are not executable [\#495](https://github.com/owen2345/camaleon-cms/pull/495) ([p-decoraid](https://github.com/p-decoraid))
- Use an English string by default [\#494](https://github.com/owen2345/camaleon-cms/pull/494) ([p-decoraid](https://github.com/p-decoraid))

## [2.3.6](https://github.com/owen2345/camaleon-cms/tree/2.3.6) (2016-09-21)
[Full Changelog](https://github.com/owen2345/camaleon-cms/compare/2.3.5...2.3.6)

## [2.3.5](https://github.com/owen2345/camaleon-cms/tree/2.3.5) (2016-09-19)
[Full Changelog](https://github.com/owen2345/camaleon-cms/compare/2.3.4...2.3.5)

**Closed issues:**

- Release a new version [\#489](https://github.com/owen2345/camaleon-cms/issues/489)
- Performance issues [\#461](https://github.com/owen2345/camaleon-cms/issues/461)

## [2.3.4](https://github.com/owen2345/camaleon-cms/tree/2.3.4) (2016-09-14)
[Full Changelog](https://github.com/owen2345/camaleon-cms/compare/2.3.3...2.3.4)

**Closed issues:**

- Rendering is broken when using narrower window widths [\#481](https://github.com/owen2345/camaleon-cms/issues/481)
- undefined local variable or method `doorkeeper\_token'  error with new changes. [\#476](https://github.com/owen2345/camaleon-cms/issues/476)
- undefined local variable or method `cama\_root\_url' with rails 5.0. [\#473](https://github.com/owen2345/camaleon-cms/issues/473)
- undefined method `id' for nil:NilClass while trying to access ecommerce posts as un logged in user. [\#472](https://github.com/owen2345/camaleon-cms/issues/472)
- Checkbox and Checkboxes in Custom Fields not working proerly [\#464](https://github.com/owen2345/camaleon-cms/issues/464)
- 2.1.2.6 tag missing [\#460](https://github.com/owen2345/camaleon-cms/issues/460)
- Change history [\#459](https://github.com/owen2345/camaleon-cms/issues/459)
- Cannot use shortcode [\#432](https://github.com/owen2345/camaleon-cms/issues/432)

**Merged pull requests:**

- email\_late hook, to permit modifying e.g. smtp settings [\#488](https://github.com/owen2345/camaleon-cms/pull/488) ([p-decoraid](https://github.com/p-decoraid))
- Custom fields diagnostics [\#486](https://github.com/owen2345/camaleon-cms/pull/486) ([p-decoraid](https://github.com/p-decoraid))
- french traduction for admin panel [\#484](https://github.com/owen2345/camaleon-cms/pull/484) ([Gloumy](https://github.com/Gloumy))
- Further work on testing [\#482](https://github.com/owen2345/camaleon-cms/pull/482) ([p-decoraid](https://github.com/p-decoraid))
- Take 3 at doorkeeper\_token fix. [\#480](https://github.com/owen2345/camaleon-cms/pull/480) ([p-decoraid](https://github.com/p-decoraid))
- Work in progress to fix the test suite [\#479](https://github.com/owen2345/camaleon-cms/pull/479) ([p-decoraid](https://github.com/p-decoraid))
- Second fix for doorkeeper\_token/rescue nil [\#478](https://github.com/owen2345/camaleon-cms/pull/478) ([p-decoraid](https://github.com/p-decoraid))
- Move conditionals for clarity [\#475](https://github.com/owen2345/camaleon-cms/pull/475) ([p-decoraid](https://github.com/p-decoraid))
- Do not rescue nil in session helper [\#474](https://github.com/owen2345/camaleon-cms/pull/474) ([p-decoraid](https://github.com/p-decoraid))
- Added an option to show file actions in media modals [\#471](https://github.com/owen2345/camaleon-cms/pull/471) ([p-decoraid](https://github.com/p-decoraid))
- Indicate development dependencies on rspec and capybara [\#469](https://github.com/owen2345/camaleon-cms/pull/469) ([p-decoraid](https://github.com/p-decoraid))
- Handle the case of shortcodes not being initialized, as might happen … [\#466](https://github.com/owen2345/camaleon-cms/pull/466) ([p-decoraid](https://github.com/p-decoraid))

## [2.3.3](https://github.com/owen2345/camaleon-cms/tree/2.3.3) (2016-08-16)
[Full Changelog](https://github.com/owen2345/camaleon-cms/compare/2.3.2...2.3.3)

**Closed issues:**

- ActionController::RoutingError - Media routes fail when you use relative\_url\_root [\#437](https://github.com/owen2345/camaleon-cms/issues/437)

## [2.3.2](https://github.com/owen2345/camaleon-cms/tree/2.3.2) (2016-08-16)
[Full Changelog](https://github.com/owen2345/camaleon-cms/compare/2.3.1...2.3.2)

**Closed issues:**

- Languages support for camaleon [\#457](https://github.com/owen2345/camaleon-cms/issues/457)
- How to create/change ecommerce plugin as multi vendor store [\#453](https://github.com/owen2345/camaleon-cms/issues/453)
- rails generate camaleon\_cms:install :error" Rais 5 [\#452](https://github.com/owen2345/camaleon-cms/issues/452)
- How to run specs [\#429](https://github.com/owen2345/camaleon-cms/issues/429)

## [2.3.1](https://github.com/owen2345/camaleon-cms/tree/2.3.1) (2016-08-12)
[Full Changelog](https://github.com/owen2345/camaleon-cms/compare/2.2.0...2.3.1)

**Closed issues:**

- ForbiddenAttributesError  in ShippingMethodsController [\#455](https://github.com/owen2345/camaleon-cms/issues/455)
- Custom PaymentMethod Error  [\#454](https://github.com/owen2345/camaleon-cms/issues/454)
- Slim/ Haml support [\#449](https://github.com/owen2345/camaleon-cms/issues/449)
- Where to define current site?  [\#448](https://github.com/owen2345/camaleon-cms/issues/448)
- Adding custom post type and custom field programmatically.  [\#447](https://github.com/owen2345/camaleon-cms/issues/447)
- Forbidden attributes error [\#446](https://github.com/owen2345/camaleon-cms/issues/446)
- Logo doesn't appear after uploaded. [\#445](https://github.com/owen2345/camaleon-cms/issues/445)
- Camaleon doesn't run in both  rails 4.2.7 and with rails 5 ? [\#443](https://github.com/owen2345/camaleon-cms/issues/443)
- Draft posts can not be published [\#442](https://github.com/owen2345/camaleon-cms/issues/442)
- Camaleon App code [\#436](https://github.com/owen2345/camaleon-cms/issues/436)
- Reorder in menu does not work. [\#435](https://github.com/owen2345/camaleon-cms/issues/435)
- Register FAIL [\#433](https://github.com/owen2345/camaleon-cms/issues/433)
- undefined method `\[\]' for nil:NilClass error whith cms 2.2.1 and ecommerce 1.1 version. [\#428](https://github.com/owen2345/camaleon-cms/issues/428)
- install with rails 5.0 [\#424](https://github.com/owen2345/camaleon-cms/issues/424)
- redirect on creation of a second site [\#423](https://github.com/owen2345/camaleon-cms/issues/423)
- Not administrators users editing profile [\#417](https://github.com/owen2345/camaleon-cms/issues/417)
- Image in template email [\#415](https://github.com/owen2345/camaleon-cms/issues/415)
- What cased this problem ? How to solve this ? [\#413](https://github.com/owen2345/camaleon-cms/issues/413)
- How to override plugin views [\#405](https://github.com/owen2345/camaleon-cms/issues/405)
- uninitialized constant CamaleonCms::Admin::AdminController Error if I use cloudfront URL & while trying to delete Images [\#402](https://github.com/owen2345/camaleon-cms/issues/402)

**Merged pull requests:**

- select content helper [\#441](https://github.com/owen2345/camaleon-cms/pull/441) ([Uysim](https://github.com/Uysim))
- Bugfix set\_field\_values [\#431](https://github.com/owen2345/camaleon-cms/pull/431) ([gcrofils](https://github.com/gcrofils))
- Master [\#430](https://github.com/owen2345/camaleon-cms/pull/430) ([gcrofils](https://github.com/gcrofils))
- Fix relative link to RoR site on sample homepage [\#427](https://github.com/owen2345/camaleon-cms/pull/427) ([alexbrinkman](https://github.com/alexbrinkman))
- Fix typos in admin walkthrough [\#426](https://github.com/owen2345/camaleon-cms/pull/426) ([alexbrinkman](https://github.com/alexbrinkman))
- Enable matching paths as regexes. [\#422](https://github.com/owen2345/camaleon-cms/pull/422) ([stahor](https://github.com/stahor))
- Added fix to ability iteration [\#421](https://github.com/owen2345/camaleon-cms/pull/421) ([RafaelTCostella](https://github.com/RafaelTCostella))
- Frontcache plugin [\#420](https://github.com/owen2345/camaleon-cms/pull/420) ([stahor](https://github.com/stahor))
- Fixed update post button in draft and translations for Pt-BR [\#419](https://github.com/owen2345/camaleon-cms/pull/419) ([RafaelTCostella](https://github.com/RafaelTCostella))
- Fixed update password by normal user [\#416](https://github.com/owen2345/camaleon-cms/pull/416) ([RafaelTCostella](https://github.com/RafaelTCostella))
- Fixed logo image in email template [\#414](https://github.com/owen2345/camaleon-cms/pull/414) ([RafaelTCostella](https://github.com/RafaelTCostella))
- add Português \(Portugal\) [\#411](https://github.com/owen2345/camaleon-cms/pull/411) ([filiperocha](https://github.com/filiperocha))
- stacksmith: Add Dockerfile [\#409](https://github.com/owen2345/camaleon-cms/pull/409) ([stacksmith-bot](https://github.com/stacksmith-bot))
- Update ita translations [\#408](https://github.com/owen2345/camaleon-cms/pull/408) ([ramensoup](https://github.com/ramensoup))
- Permit to change post author [\#372](https://github.com/owen2345/camaleon-cms/pull/372) ([gcrofils](https://github.com/gcrofils))

## [2.2.0](https://github.com/owen2345/camaleon-cms/tree/2.2.0) (2016-06-15)
[Full Changelog](https://github.com/owen2345/camaleon-cms/compare/0.2.0...2.2.0)

**Closed issues:**

- pt-BR problems [\#407](https://github.com/owen2345/camaleon-cms/issues/407)
- How to change title for posts [\#400](https://github.com/owen2345/camaleon-cms/issues/400)
- File upload size limit [\#377](https://github.com/owen2345/camaleon-cms/issues/377)
- Rails Best Practices [\#346](https://github.com/owen2345/camaleon-cms/issues/346)
- Switch to Devise [\#103](https://github.com/owen2345/camaleon-cms/issues/103)
- Tests [\#74](https://github.com/owen2345/camaleon-cms/issues/74)

**Merged pull requests:**

- Added fixes to translations in Pt-BR [\#406](https://github.com/owen2345/camaleon-cms/pull/406) ([RafaelTCostella](https://github.com/RafaelTCostella))
- Corrected comment for theme\_asset\_path [\#401](https://github.com/owen2345/camaleon-cms/pull/401) ([jebingeosil](https://github.com/jebingeosil))
- I fixed some issues that I see. [\#399](https://github.com/owen2345/camaleon-cms/pull/399) ([codem4ster](https://github.com/codem4ster))

## [2.1.2.1](https://github.com/owen2345/camaleon-cms/tree/2.1.2.1) (2016-05-20)
[Full Changelog](https://github.com/owen2345/camaleon-cms/compare/2.1.2.0...2.1.2.1)

**Closed issues:**

- How to ensure only specified plugins and themse are available for subdomains [\#398](https://github.com/owen2345/camaleon-cms/issues/398)
- Adding translation by admin? [\#395](https://github.com/owen2345/camaleon-cms/issues/395)
- Please Deploy to ruby gem frequently [\#335](https://github.com/owen2345/camaleon-cms/issues/335)
- Unable to use cloudfront  [\#280](https://github.com/owen2345/camaleon-cms/issues/280)
- Theme views aren't added to the view path [\#278](https://github.com/owen2345/camaleon-cms/issues/278)

**Merged pull requests:**

- Update custom\_fields\_read.rb [\#396](https://github.com/owen2345/camaleon-cms/pull/396) ([stahor](https://github.com/stahor))

## [2.1.2.0](https://github.com/owen2345/camaleon-cms/tree/2.1.2.0) (2016-04-29)
[Full Changelog](https://github.com/owen2345/camaleon-cms/compare/v2.1.1.3...2.1.2.0)

**Closed issues:**

- Custom fields api link broken - https://camaleon.website/custom-fields-api [\#394](https://github.com/owen2345/camaleon-cms/issues/394)
- Not a issue but.. Looking for documentation and camaleon website is down [\#391](https://github.com/owen2345/camaleon-cms/issues/391)
- Cannot use asset in localhost [\#390](https://github.com/owen2345/camaleon-cms/issues/390)
- We would like to suggest that external menu items also have visibility settings [\#389](https://github.com/owen2345/camaleon-cms/issues/389)
- I would like to suggest changing the route name for the back end. [\#388](https://github.com/owen2345/camaleon-cms/issues/388)
- Custom theme for admin interface? [\#387](https://github.com/owen2345/camaleon-cms/issues/387)
- Allow site admin to suspend a subdomain [\#386](https://github.com/owen2345/camaleon-cms/issues/386)
- Media folders can not be deleted with local storage [\#385](https://github.com/owen2345/camaleon-cms/issues/385)
- Sub menues? [\#384](https://github.com/owen2345/camaleon-cms/issues/384)
- Authorization issue [\#383](https://github.com/owen2345/camaleon-cms/issues/383)
- Basic install is generating a permission denied error [\#382](https://github.com/owen2345/camaleon-cms/issues/382)
- Compatibility with rails-composer [\#381](https://github.com/owen2345/camaleon-cms/issues/381)
- change search engine [\#380](https://github.com/owen2345/camaleon-cms/issues/380)
- Typo in CamaleonCms::CustomFieldsRead \(post -\> Post\) ? [\#376](https://github.com/owen2345/camaleon-cms/issues/376)
- How to rename post type menu [\#375](https://github.com/owen2345/camaleon-cms/issues/375)
- Paginate Not Working when custom routes [\#374](https://github.com/owen2345/camaleon-cms/issues/374)
- An unhandled lowlevel error occurred while uploading a photo for a user profile. [\#373](https://github.com/owen2345/camaleon-cms/issues/373)
- Undefined local variable or method `admin\_plugins\_contact\_form\_admin\_forms\_path` [\#370](https://github.com/owen2345/camaleon-cms/issues/370)
- Problem with nav menu generation [\#364](https://github.com/owen2345/camaleon-cms/issues/364)
- Theming tutorial [\#361](https://github.com/owen2345/camaleon-cms/issues/361)
- Sending mail on Heroku [\#360](https://github.com/owen2345/camaleon-cms/issues/360)
- How to close down multiple language support in grain? [\#359](https://github.com/owen2345/camaleon-cms/issues/359)
- Subscribe form  [\#357](https://github.com/owen2345/camaleon-cms/issues/357)
- Docker image [\#355](https://github.com/owen2345/camaleon-cms/issues/355)
- How to let users create subdomains using omniauth [\#354](https://github.com/owen2345/camaleon-cms/issues/354)
- Multiple Custom Field with same value [\#353](https://github.com/owen2345/camaleon-cms/issues/353)
- Camaleon documentation broken [\#342](https://github.com/owen2345/camaleon-cms/issues/342)
- undefined method `get\_taxonomy' error  [\#341](https://github.com/owen2345/camaleon-cms/issues/341)
- Custom Fields [\#329](https://github.com/owen2345/camaleon-cms/issues/329)
- Feature: Role management limited to site [\#325](https://github.com/owen2345/camaleon-cms/issues/325)
- "Slug can't be blank" when creating page [\#323](https://github.com/owen2345/camaleon-cms/issues/323)
- Commit "changed datetimepickerr" breaks creating posts. ref =\>55dfe78906c59df3cb873a8e684f14cfef1b9a56 [\#315](https://github.com/owen2345/camaleon-cms/issues/315)
- nav-menu custom fields 500 error [\#307](https://github.com/owen2345/camaleon-cms/issues/307)
- Dutch Flag Image [\#302](https://github.com/owen2345/camaleon-cms/issues/302)
- Allow users to use cloudfront for AWS S3 bucket [\#291](https://github.com/owen2345/camaleon-cms/issues/291)
- Multiple Domain Needed [\#290](https://github.com/owen2345/camaleon-cms/issues/290)
- Shortcode don't have post's content [\#277](https://github.com/owen2345/camaleon-cms/issues/277)
- Tags on posts? [\#268](https://github.com/owen2345/camaleon-cms/issues/268)
- smtp email settings and notifications [\#265](https://github.com/owen2345/camaleon-cms/issues/265)
- How skip User model? [\#252](https://github.com/owen2345/camaleon-cms/issues/252)
- Reintroduced: Admin section breaks if changing slug of main site [\#249](https://github.com/owen2345/camaleon-cms/issues/249)
- Bug and weird behaivor of the create/update/recover/publish button on post edit/creation section [\#239](https://github.com/owen2345/camaleon-cms/issues/239)
- Wrong locale in backend translation [\#233](https://github.com/owen2345/camaleon-cms/issues/233)
- Permalink link not support utf-8 character [\#194](https://github.com/owen2345/camaleon-cms/issues/194)
- Build nav menu for plugins [\#160](https://github.com/owen2345/camaleon-cms/issues/160)
- Override custom post types in sitemaps [\#157](https://github.com/owen2345/camaleon-cms/issues/157)
- Default layout [\#153](https://github.com/owen2345/camaleon-cms/issues/153)
- Move system.json configuration into environment variables [\#141](https://github.com/owen2345/camaleon-cms/issues/141)
- Custom Post Types [\#129](https://github.com/owen2345/camaleon-cms/issues/129)
- Integrate Post/Page links into tinymce [\#96](https://github.com/owen2345/camaleon-cms/issues/96)
- Post Type form is confusing [\#95](https://github.com/owen2345/camaleon-cms/issues/95)
- Performance [\#93](https://github.com/owen2345/camaleon-cms/issues/93)
- Using Camaleon alongside existing app [\#89](https://github.com/owen2345/camaleon-cms/issues/89)

## [v2.1.1.3](https://github.com/owen2345/camaleon-cms/tree/v2.1.1.3) (2016-04-03)
[Full Changelog](https://github.com/owen2345/camaleon-cms/compare/2.1.2...v2.1.1.3)

**Closed issues:**

- Tinymce attempts to load plugins and themes [\#365](https://github.com/owen2345/camaleon-cms/issues/365)
- Assets not found after clobbering and precompiling assets [\#363](https://github.com/owen2345/camaleon-cms/issues/363)
- Excessive memory consumption problem [\#343](https://github.com/owen2345/camaleon-cms/issues/343)
- How can I have grid editor [\#340](https://github.com/owen2345/camaleon-cms/issues/340)
- example for create custom\_field\_groups at theme installation [\#337](https://github.com/owen2345/camaleon-cms/issues/337)
- Method\_missing sender [\#336](https://github.com/owen2345/camaleon-cms/issues/336)
- Search error [\#330](https://github.com/owen2345/camaleon-cms/issues/330)
- File format not allowed [\#317](https://github.com/owen2345/camaleon-cms/issues/317)
- Media manager "shadow" items [\#313](https://github.com/owen2345/camaleon-cms/issues/313)
- Media manager: can't delete items [\#312](https://github.com/owen2345/camaleon-cms/issues/312)
- Opening category page gives page not found error [\#311](https://github.com/owen2345/camaleon-cms/issues/311)
- CMS demo is broken  [\#306](https://github.com/owen2345/camaleon-cms/issues/306)
- Order post by drag drop [\#296](https://github.com/owen2345/camaleon-cms/issues/296)
- Custom Routes [\#275](https://github.com/owen2345/camaleon-cms/issues/275)
- Translation doesn't work when setting menues [\#271](https://github.com/owen2345/camaleon-cms/issues/271)
- undefined method `init\_seo'  [\#266](https://github.com/owen2345/camaleon-cms/issues/266)
- Custom permalink structure [\#158](https://github.com/owen2345/camaleon-cms/issues/158)

**Merged pull requests:**

- Allow change email subject from hooks [\#371](https://github.com/owen2345/camaleon-cms/pull/371) ([raulanatol](https://github.com/raulanatol))
- Fix tinymce issues when using precompiled assets [\#368](https://github.com/owen2345/camaleon-cms/pull/368) ([cmckni3](https://github.com/cmckni3))
- Fixes media folder navigation [\#367](https://github.com/owen2345/camaleon-cms/pull/367) ([cmckni3](https://github.com/cmckni3))
- Custom fields bugs [\#362](https://github.com/owen2345/camaleon-cms/pull/362) ([cmckni3](https://github.com/cmckni3))
- Add image caption as a default option [\#358](https://github.com/owen2345/camaleon-cms/pull/358) ([gcrofils](https://github.com/gcrofils))
- Fixes sidebar in media search [\#352](https://github.com/owen2345/camaleon-cms/pull/352) ([cmckni3](https://github.com/cmckni3))
- Change searches to be case insensitive [\#351](https://github.com/owen2345/camaleon-cms/pull/351) ([cmckni3](https://github.com/cmckni3))
- Add task to generate thumbnails [\#350](https://github.com/owen2345/camaleon-cms/pull/350) ([cmckni3](https://github.com/cmckni3))
- Add media search [\#349](https://github.com/owen2345/camaleon-cms/pull/349) ([cmckni3](https://github.com/cmckni3))
- Update \_media\_manager.js.coffee [\#347](https://github.com/owen2345/camaleon-cms/pull/347) ([raulanatol](https://github.com/raulanatol))
- Verify if the key on get\_meta is a Symbol before compare [\#339](https://github.com/owen2345/camaleon-cms/pull/339) ([raulanatol](https://github.com/raulanatol))
- moment locale error with locale = en [\#338](https://github.com/owen2345/camaleon-cms/pull/338) ([raulanatol](https://github.com/raulanatol))
- Added hook to customize custom fields render. [\#334](https://github.com/owen2345/camaleon-cms/pull/334) ([raulanatol](https://github.com/raulanatol))
- Temporal log removed [\#333](https://github.com/owen2345/camaleon-cms/pull/333) ([raulanatol](https://github.com/raulanatol))
- Include created\_at order by default [\#332](https://github.com/owen2345/camaleon-cms/pull/332) ([raulanatol](https://github.com/raulanatol))
- per\_page do not use the value of the hook [\#331](https://github.com/owen2345/camaleon-cms/pull/331) ([raulanatol](https://github.com/raulanatol))
- Cleaning useless code [\#326](https://github.com/owen2345/camaleon-cms/pull/326) ([gcrofils](https://github.com/gcrofils))
- Prepare reset password to api methods [\#324](https://github.com/owen2345/camaleon-cms/pull/324) ([raulanatol](https://github.com/raulanatol))
- Contact from email [\#322](https://github.com/owen2345/camaleon-cms/pull/322) ([raulanatol](https://github.com/raulanatol))
- optimized get\_meta when using eager\_load [\#320](https://github.com/owen2345/camaleon-cms/pull/320) ([gcrofils](https://github.com/gcrofils))
- added item\_container\_attrs when drawing menus [\#318](https://github.com/owen2345/camaleon-cms/pull/318) ([gcrofils](https://github.com/gcrofils))
- Email helper error [\#316](https://github.com/owen2345/camaleon-cms/pull/316) ([raulanatol](https://github.com/raulanatol))
- Recovery password using template .html.erb [\#314](https://github.com/owen2345/camaleon-cms/pull/314) ([raulanatol](https://github.com/raulanatol))
- Added russian language YAML file for admin panel [\#310](https://github.com/owen2345/camaleon-cms/pull/310) ([SuperMasterBlasterLaser](https://github.com/SuperMasterBlasterLaser))
- fixes call to partial custom\_fields/render [\#308](https://github.com/owen2345/camaleon-cms/pull/308) ([CBlaize](https://github.com/CBlaize))
- added dutch translation to js.yml [\#304](https://github.com/owen2345/camaleon-cms/pull/304) ([TimVNL](https://github.com/TimVNL))
- Dutch translation update [\#301](https://github.com/owen2345/camaleon-cms/pull/301) ([TimVNL](https://github.com/TimVNL))
- better dutch plugin translation [\#300](https://github.com/owen2345/camaleon-cms/pull/300) ([TimVNL](https://github.com/TimVNL))
- better dutch translation [\#299](https://github.com/owen2345/camaleon-cms/pull/299) ([TimVNL](https://github.com/TimVNL))
- added complete dutch plugin translation [\#298](https://github.com/owen2345/camaleon-cms/pull/298) ([TimVNL](https://github.com/TimVNL))
- added complete dutch locale [\#297](https://github.com/owen2345/camaleon-cms/pull/297) ([TimVNL](https://github.com/TimVNL))

## [2.1.2](https://github.com/owen2345/camaleon-cms/tree/2.1.2) (2016-01-17)
[Full Changelog](https://github.com/owen2345/camaleon-cms/compare/2.1.1...2.1.2)

**Closed issues:**

- Editor and Contributor user roles are cleared when adding a new Post Type [\#289](https://github.com/owen2345/camaleon-cms/issues/289)
- Internal Server Error while trying to upload image on post [\#287](https://github.com/owen2345/camaleon-cms/issues/287)
- NoMethodError if I try to create a subdomain\(slug\) with starting with capital letter [\#286](https://github.com/owen2345/camaleon-cms/issues/286)
- Can't apply font to custom theme [\#284](https://github.com/owen2345/camaleon-cms/issues/284)
- Allow users to create categories on post creation page [\#283](https://github.com/owen2345/camaleon-cms/issues/283)
- Just FYI, your documentation site is down` [\#282](https://github.com/owen2345/camaleon-cms/issues/282)
- How to let users create subdomains  [\#281](https://github.com/owen2345/camaleon-cms/issues/281)
- undefined method `the\_thumb\_url' error if I click on user created tag [\#279](https://github.com/owen2345/camaleon-cms/issues/279)
- Better to have media in current\_site.slug folder [\#272](https://github.com/owen2345/camaleon-cms/issues/272)
- How to use high\_voltage pages as main site home page [\#267](https://github.com/owen2345/camaleon-cms/issues/267)

## [2.1.1](https://github.com/owen2345/camaleon-cms/tree/2.1.1) (2016-01-08)
[Full Changelog](https://github.com/owen2345/camaleon-cms/compare/v2.0.0...2.1.1)

**Closed issues:**

- NoMethodError in CamaleonCms::Admin::SessionsController\#login\_post [\#274](https://github.com/owen2345/camaleon-cms/issues/274)
- Captcha image broken on your demo site [\#273](https://github.com/owen2345/camaleon-cms/issues/273)
- Multi languages with Contents Route Format =\> content/:post\_type\_title/:slug in Content Group [\#264](https://github.com/owen2345/camaleon-cms/issues/264)
- asset-theme-url incorrect path [\#263](https://github.com/owen2345/camaleon-cms/issues/263)
- Error trying to insert image on post [\#262](https://github.com/owen2345/camaleon-cms/issues/262)
- Contents menu icon personalize [\#260](https://github.com/owen2345/camaleon-cms/issues/260)
- Can not load plugin assets [\#258](https://github.com/owen2345/camaleon-cms/issues/258)
- None Favicon [\#257](https://github.com/owen2345/camaleon-cms/issues/257)
- How did you group your navbar by category under documentation? [\#256](https://github.com/owen2345/camaleon-cms/issues/256)
- show the default theme? [\#255](https://github.com/owen2345/camaleon-cms/issues/255)
- Newbie Question [\#254](https://github.com/owen2345/camaleon-cms/issues/254)
- Deployment to heroku : BreadcrumbsOnRails detected it won't be overridden.  [\#251](https://github.com/owen2345/camaleon-cms/issues/251)
- Upgrade guide [\#250](https://github.com/owen2345/camaleon-cms/issues/250)
- ActionView::MissingTemplate in CamaleonCms::Admin::Settings\#site [\#248](https://github.com/owen2345/camaleon-cms/issues/248)
- TypeError in FrontendController\#index [\#244](https://github.com/owen2345/camaleon-cms/issues/244)
- TypeError \(no implicit conversion of Time into String\) [\#243](https://github.com/owen2345/camaleon-cms/issues/243)
- Logout on frontend redirects to dashboard [\#242](https://github.com/owen2345/camaleon-cms/issues/242)
- Bug when creating post simple custom field group [\#240](https://github.com/owen2345/camaleon-cms/issues/240)
- no implicit conversion of Time into String [\#237](https://github.com/owen2345/camaleon-cms/issues/237)
- Could not find "apps" in any of your source paths [\#236](https://github.com/owen2345/camaleon-cms/issues/236)
- loading of S3 assets in admin media index page takes too long [\#235](https://github.com/owen2345/camaleon-cms/issues/235)
- cannot stop intro popups [\#234](https://github.com/owen2345/camaleon-cms/issues/234)
- NoMethodError in CamaleonCms::Admin::SessionsController\#login\_post [\#232](https://github.com/owen2345/camaleon-cms/issues/232)
- theme generator not working [\#231](https://github.com/owen2345/camaleon-cms/issues/231)
- Cannot go to General Setting page [\#230](https://github.com/owen2345/camaleon-cms/issues/230)
- image custom field [\#229](https://github.com/owen2345/camaleon-cms/issues/229)
- Error when creating a custom field group [\#227](https://github.com/owen2345/camaleon-cms/issues/227)
- Custom Fields: undefined local variable or method `post\_data' [\#224](https://github.com/owen2345/camaleon-cms/issues/224)
- Bug after update v2 ActionView::Template::Error \(undefined local variable or method `root\_url' [\#223](https://github.com/owen2345/camaleon-cms/issues/223)
- Missing template themes camaleon\_cms v2 [\#222](https://github.com/owen2345/camaleon-cms/issues/222)
- Posts feature field [\#220](https://github.com/owen2345/camaleon-cms/issues/220)
- Broken Submit button on "Settings\>General Site\>Filesystem Settings"  [\#218](https://github.com/owen2345/camaleon-cms/issues/218)
- undefined local variable or method `admin\_plugins\_contact\_form\_admin\_forms\_path` for CameleonCms::AdminController [\#216](https://github.com/owen2345/camaleon-cms/issues/216)
- awsS3: missing @fog\_connection.endpoint on moduler branch [\#210](https://github.com/owen2345/camaleon-cms/issues/210)
- undefined method when migrating cameleon1x  [\#209](https://github.com/owen2345/camaleon-cms/issues/209)
- Has Comments? Always true.  [\#208](https://github.com/owen2345/camaleon-cms/issues/208)
- install error [\#207](https://github.com/owen2345/camaleon-cms/issues/207)
- missing template [\#206](https://github.com/owen2345/camaleon-cms/issues/206)
- LoadError "cannot load such file -- faraday" [\#204](https://github.com/owen2345/camaleon-cms/issues/204)
- error after installing AWS-S3 plugin [\#189](https://github.com/owen2345/camaleon-cms/issues/189)
- Undefined local variable or method `params` [\#186](https://github.com/owen2345/camaleon-cms/issues/186)
- Add footer text field [\#185](https://github.com/owen2345/camaleon-cms/issues/185)
- shortcodes.html.erb missing [\#178](https://github.com/owen2345/camaleon-cms/issues/178)
- Document to setup multiple domain with application [\#167](https://github.com/owen2345/camaleon-cms/issues/167)
- Expose camaleon view helpers to ActionController::Base.helpers [\#161](https://github.com/owen2345/camaleon-cms/issues/161)
- Cache problems [\#159](https://github.com/owen2345/camaleon-cms/issues/159)
- AJAX [\#146](https://github.com/owen2345/camaleon-cms/issues/146)
- Admin section breaks if changing slug of main site [\#134](https://github.com/owen2345/camaleon-cms/issues/134)
- Alternative File Manager? [\#107](https://github.com/owen2345/camaleon-cms/issues/107)
- OAuth api  [\#101](https://github.com/owen2345/camaleon-cms/issues/101)
- Images upload on heroku [\#100](https://github.com/owen2345/camaleon-cms/issues/100)

**Merged pull requests:**

- Fix Clean Theme to avoid creating duplicate main\_menu [\#276](https://github.com/owen2345/camaleon-cms/pull/276) ([rubyjedi](https://github.com/rubyjedi))
- cama\_print\_i18n\_value method added to evaluate i18n attributes.  [\#269](https://github.com/owen2345/camaleon-cms/pull/269) ([raulanatol](https://github.com/raulanatol))
- Media style updated [\#261](https://github.com/owen2345/camaleon-cms/pull/261) ([raulanatol](https://github.com/raulanatol))
- Clear api rest files and delete old routes [\#259](https://github.com/owen2345/camaleon-cms/pull/259) ([raulanatol](https://github.com/raulanatol))
- Update \_footer.html.erb [\#253](https://github.com/owen2345/camaleon-cms/pull/253) ([raulanatol](https://github.com/raulanatol))
- Activate user after registration [\#247](https://github.com/owen2345/camaleon-cms/pull/247) ([raulanatol](https://github.com/raulanatol))
- pre\_assets\_content [\#246](https://github.com/owen2345/camaleon-cms/pull/246) ([raulanatol](https://github.com/raulanatol))
- Route error admin\_login\_path [\#245](https://github.com/owen2345/camaleon-cms/pull/245) ([raulanatol](https://github.com/raulanatol))
- parse only current fog dir \#235 [\#241](https://github.com/owen2345/camaleon-cms/pull/241) ([momolog](https://github.com/momolog))
- Adding missing namespaces [\#238](https://github.com/owen2345/camaleon-cms/pull/238) ([mmeyerAlitmetrik](https://github.com/mmeyerAlitmetrik))
- \#134 Change how 'main\_site' is determined, and use the class method i… [\#201](https://github.com/owen2345/camaleon-cms/pull/201) ([marksiemers](https://github.com/marksiemers))
