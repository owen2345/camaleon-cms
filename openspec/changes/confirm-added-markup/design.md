# Design

## Context

See `proposal.md`, "Why". The design uses these terms:

- **The save scan** is `CamaleonCms::UnsafeMarkup`. It reads a value and refuses markup outside an
  allowlist, for example a `script` element.
- **A trusted role** is an administrator, or a role with the permission that stops the scan for
  a record. For a post, that permission is `post_content_unfiltered_html`. Camaleon stores each
  value of a trusted role as written.
- **A refused part** is one part of a value that the scan refuses, for example an `iframe` element
  or an `onclick` attribute.
- **A draft buffer** is the unsaved content of a post. The post editor stores it each minute while
  the author works.
- **The confirm step** is the new check before a save, with its two dialog boxes.
- **The confirm dialog box** lists the refused parts of a save, and asks the author to confirm the
  save. It shows which parts are new, and which parts are already stored. **The warning dialog box**
  opens in place of the confirm dialog box when the check gives no result. A save opens one of these
  two dialog boxes at most.

These facts shape the design:

- TinyMCE is the text editor of the admin panel. It writes two kinds of value: the content of a
  post, and a custom field of the `editor` kind. The summary of a post is a plain textarea.
- Each admin form shows the custom fields of its record with one partial,
  `camaleon_cms/admin/settings/custom_fields/_render.html.erb`. A plugin form can show the partial
  too.
- Nine kinds of record have such a form. They are a post, a category, a post tag, the site, a
  theme, a user, a post type, a nav menu item and a widget.
- 14 controller actions store the custom field values of these records. Most kinds have a create
  action and an update action.
- `set_field_values` deletes each stored custom field value of a record at each save, and creates
  each one again. So a value gets a new id at each save, and no id links an old value to a new
  value.
- `unsafe_html?`, the method of the save scan, answers only true or false. It stops at the first
  problem that it finds, so it does not know each problem of a value. It also does not say which
  element or attribute it refuses.
- The remedy rule of `docs/security/permissions.md` applies. Camaleon never refuses and never
  changes a value of a trusted role.
- Two scripts already stop the submit of a form and send it again later. `_post.js` does that while
  a draft save runs. The `camaleon_admin_ajax` plugin loads and submits admin pages with no full
  page load.
- The draft save stores a draft buffer with `save(validate: false)`, because a buffer can have a
  blank title. The post save refuses unsafe content in two validations of `Post`. So these two
  validations do not run for a draft buffer.

## Goals / Non-Goals

**Goals:**

- Before the browser sends a save, the author sees each refused part of the save, and which parts
  are new.
- One mechanism serves each form with a text editor, also a plugin form.
- The confirm step changes no save action.
- The draft save refuses the content that the post save refuses.

**Non-Goals:**

- A check on the server that stops the save of a trusted role. The user confirmed this non-goal
  (2026-12-11). The reasons:
  - The confirm step protects a trusted author from a change that TinyMCE makes in the browser of
    that author.
  - Only that author can skip the step, with JavaScript off or with a request from other code.
    TinyMCE does not run there, so it changes no content.
  - A trusted role is allowed to store each value. Code that can send the save can also send
    the confirmation, so a check on the server stops no attacker.
  - A role that is not trusted never reaches this path. The server checks of such a role do not
    depend on the browser.
- A second set of scan rules. The confirm dialog box gets each name from the save scan.

## Decisions

### D1: A confirm step before the save

The user chose a confirm dialog box before the save (2026-12-09). The other option was a flash
notice after the save, and the user did not choose it. With a notice, the content is stored, and a
page can show it, before the author reads the notice. The notice also shows one time only.

### D2: The confirm dialog box opens in the browser, and the page does not load again

A script stops the submit, asks the server, and opens a confirm dialog box. The form stays as it is,
so "Back to the editor" keeps each edit. The user chose this option (2026-12-09), and did not choose
these two other options:

- The save action shows the form again with a "Save anyway" button. Some inputs then show the
  stored value again, for example the summary. TinyMCE also reads the content one more time.
- The server answers with a separate page that asks the author to confirm. To return to the form,
  the author uses the Back button of the browser, which does not always restore the edits.

### D3: The check is an admin action of its own

The script sends the text editor values to one new admin action, `markup_check`. That action only
compares values, and it stores nothing.

The other option was a flag on the save action. There, the script sends the whole form to its save
action, with one more parameter that says "check only, do not save". The user did not choose that
option (2026-12-11), because it has two problems:

- A save action that does not know the parameter saves the form. A plugin form that shows the
  custom-fields partial sends its form to such an action. So the check saves the form, and the real
  submit saves it again.
- Each of the 14 save actions needs code that stops before it writes to the database, and each
  needs a spec.

With an action of its own, no save action changes, and a plugin form needs no code.

The request to the check action holds the reference of D4 and the new values. The content of a
post goes in the parameter `content`. The values of a custom field go in the parameter
`fields[slug][]`. A custom field can have the slug `content`, so the content and the custom fields
do not share one list of names.

### D4: The form tells the check action which record it edits

The check action must read the stored values, so it must know the record. A helper,
`cama_markup_check_reference(record)`, gives a reference. It holds the class name and the id of the
record, the id of the user and the id of the site. Rails signs the reference, so a browser cannot
change it. The helper gives no reference to a role that is not trusted for the record (D9).

The post form and the custom-fields partial put data attributes on each text editor textarea. They
hold the reference, the address of the check action and, for a custom field, its slug. A textarea
with no slug holds the content of a post. The script reads only a textarea with these attributes.
The helper `cama_markup_check_data` gives the attributes, and the custom-fields partial gives the
record to the partial of the `editor` field.

The check action verifies the signature of the reference. It also compares the user and the site of
the reference with the request. So the action needs no authorisation rule of its own, and it never
turns text from a request into a class name. The reference does not expire, because an author can
keep a form open for hours.

- A new record has no id, so it has no stored value.
- The form of a draft buffer gets the reference of the post of that buffer.

One class, `CamaleonCms::MarkupCheck`, signs the reference, reads it and compares the values. The
helper and the check action only call that class.

The check action answers a reference that is not valid with the status 403. It answers with the
status 404 when the record of the reference does not exist any more. Each of these two answers
holds an error text and no names.

The design does not use this other option. There, the form sends the class name and the id as
plain parameters, and the check action authorises the record. The controllers of the nine kinds of
record authorise a record in their own ways. One more copy of those rules can differ from them
after a later change.

### D5: Ask for each refused part, and show which parts are new

The confirm dialog box opens when a new value holds a refused part, also a part that the stored
value already has. The check lists the refused parts of the new value and the refused parts of the
stored value. The confirm dialog box then shows the parts in two groups. One group holds the parts
that are new in this save, and the other holds the parts that are already stored. The user chose
this rule (2026-12-11).

Two other rules were options, and the user did not choose them:

- Ask only for a refused part that the stored value does not have. With that rule, a save of a post
  that holds an iframe opens no dialog box. The author then does not see that the post holds refused
  markup.
- Ask only when the stored value passes the scan and the new value does not. With that rule, no
  dialog box opens for a post that already holds an iframe, also when a save adds an event handler.

A custom field can hold more than one value, and no id links an old value to a new value. So the
check compares all new values of a field with all stored values of that field. The check reads the
stored values only when a new value holds a refused part.

### D6: A refused part has a kind and names

The confirm dialog box must name each refused part, and the check must compare refused parts. So a
refused part has a kind, and most kinds have names. Two refused parts are equal when their kind and
their names are equal.

| Kind | Names | Text of the confirm dialog box |
|---|---|---|
| Element | The element name | the `iframe` element |
| Attribute | The element name and the attribute name | the `onclick` attribute of a `p` element |
| CSS property | The property name | the CSS property `position` |
| Markup in an attribute value | The element name and the attribute name | markup in the `title` attribute of an `a` element |
| Dropped tag | The tag name | a `td` tag that the HTML parser drops |

The scan has more checks, and the parts that they refuse have no name. The confirm dialog box shows
such a refused part by its kind:

- A comment.
- A translation marker inside a tag.
- A tag that the value ends inside of.
- A tag or a value that TinyMCE reads in another way than a browser.
- The character U+FEFF in an attribute value.
- Markup that the HTML parser cannot read.
- A value over the size limit of the scan.
- Other markup outside the allowlist that the scan cannot name (D7).

The scan refuses a script URL as a whole attribute. So the confirm dialog box shows
`href="javascript:alert(1)"` as the `href` attribute of an `a` element. The answer holds a maximum
of 20 refused parts for one value, the new parts first, and then the number of the others.

The check reads a custom field value as the save scan reads it: the value, and each member of a
value that is JSON. `CustomFieldsRelationship.markup_refused_parts` gives these parts. A value over
the size limit of the scan gives a part of the kind "too large", also when it holds no markup. The
save scan refuses each such value.

### D7: One list of checks gives the true-or-false answer and the names

`UnsafeMarkup.refused_parts(value, tags:, attributes:)` is a new public method, which gives the
refused parts of a value. `unsafe_html?` keeps its name, its arguments and its result, because the
`cama_contact_form` plugin calls it. So the scan answers two questions: `unsafe_html?` says if a
value has a refused part, and `refused_parts` says which parts the scan refuses.

Both methods use the same checks in the same order. `unsafe_html?` stops at the first refused part.
`refused_parts` runs to the end and collects each one. The design does not use two copies of the
checks. A later change that adds a check to one copy only makes the two methods disagree.

The last check of the scan removes each element and attribute outside the allowlist from a parsed
copy of the value. To name them, `refused_parts` lists the elements and their attributes before that
step and after it. The names that are gone are the refused parts.

The design does not read the names inside rails-html-sanitizer, the library that removes the
markup. That library removes markup in more than one private method, and a later version can add
one more.

When that step changes the markup and finds no name, it gives one refused part of the kind `other`.
The scan reads the stored value and each translation of it, and each of them is a text here. The
list keeps the part of the kind `other` only when the scan found no other refused part in the same
text. A check before that step names a comment, and that step removes the comment too. A style
declaration whose property name the scan cannot read also gives a part of the kind `other`. So
`unsafe_html?` is true exactly when the list is not empty.

`refused_parts` first reads the verdict of a text, and it searches for names only in a text that the
scan refuses. So a value that passes takes the same time as before, and a refused text costs one
more parse. A refused part is an `UnsafeMarkup::RefusedPart`, and `UnsafeMarkup::REFUSED_PART_KINDS`
lists the kinds.

### D8: One script stops the submit of each form with a text editor

A new file, `_markup_check.js`, holds the script, and the admin manifest loads it. The script puts
one `submit` listener on `document`, in the capture phase. So the listener runs before the other
submit handlers. It serves each form of the page, also on a page that the `camaleon_admin_ajax`
plugin loads.

1. The listener acts only on a form with a textarea that has the data attributes of D4.
2. The listener writes the content of each text editor to its textarea, as `sync_editors` of
   `_post.js` does. It does this before the validation, because the validator reads the textarea.
   A textarea that already holds the content of its text editor gets no change event. So a change
   listener of the page, for example one of a plugin, runs only for new content. The listener acts
   only when the form validation passes.
3. The listener stops the submit. It sends the reference, and each value with its name, to the
   check action. It also sends the CSRF token of the `csrf-token` meta tag.
4. When the answer holds no refused part, the listener sends the submit again with `requestSubmit`
   and the same button. `send_held_submit` of `_post.js` does the same.
5. When the answer holds a refused part, the listener opens a confirm dialog box with `open_modal`.
   "Save anyway" sends the submit again. "Back to the editor" closes the confirm dialog box.

`_post.js` and `camaleon_admin_ajax` can stop the submit that the listener sent, and send it again
later. The listener then gets the same submit a second time. So the listener remembers the values
that it checked, and it lets a submit of the same form with the same values pass.

A script can send a form with the trigger of jQuery, as the "Save pending" link of the post form
does. The browser then fires no submit event. So the script also sets the `trigger` hook of jQuery
for the submit event, which jQuery calls before its listeners. The hook does what the listener
does. A script that calls `form.submit()` itself reaches neither the listener nor the hook, so
that submit gets no check.

The script runs one check at a time. While a check waits for its answer, or while a dialog box is
open, the script sends no other form with a text editor.

The script waits for the answer for a maximum of 30 seconds. After that time it does not send the
save, as the next paragraph says. So the limit is long: a slow server or a large value must not
stop a save. While the script waits, the page shows the wait overlay of the admin panel
(`showLoading`). The limit is a setting of the script, so that a spec can lower it.
`App_post.submit_wait_ms` is such a setting for the draft save.

The check has no result in three cases. The server answers with an error, the answer is no JSON, or
no answer comes in 30 seconds. The script then does not send the submit. It opens a warning dialog
box, which says that the check did not run and that nothing is saved. The warning dialog box has two
buttons. "Try again" runs the check again, and "Back to the editor" closes the warning dialog box.

The user chose this (2026-12-11). The two other options were a save with no dialog box, and a
warning dialog box with a "Save anyway" button. With each of them, the form can store content that
nobody checked.

A save opens one dialog box at most. The confirm dialog box opens when the check finds a refused
part. The warning dialog box opens when the check gives no result.

Each of the two dialog boxes stays open until the author clicks a button. A dialog box has no close
button, and the Escape key or a click beside the dialog box does not close it. Neither dialog box
has a time limit, and the script never sends the save alone.

The user chose this (2026-12-11). The other option was a countdown of 30 seconds that cancels the
save, and the user did not choose it. It does the same as "Back to the editor". An author who is
away then returns to a form that is not saved, and no dialog box says so.

When the script itself raises an error after it stopped the submit, it opens the same warning dialog
box. The script puts each name into the confirm dialog box as text, never as HTML.

### D9: One trust test for the helper and for the validation of a custom field value

Before this change, a private method of a custom field value said if the save scan trusts the
author of that value: `CustomFieldsRelationship#author_trusted_for_unfiltered_value?`. The answer
depends on the record that the value belongs to. For a post, the role needs
`post_content_unfiltered_html` for the post type, as for the post content.

The design moves the trust test to a class method,
`CustomFieldsRelationship.author_trusted_for_values_of?`. The method takes the record that the
values belong to. The validation of a custom field value and the helper of D4 both call that
method, so they cannot disagree.

The class method gives true for an administrator, because the save scan trusts an administrator
for each record. So the helper of D4 needs no other test. The validation still tests for an
administrator before it scans the value, because the scan costs more than that test.

The check action does not run the test again. A role that lost its permission after the form loaded
gets the names one more time. The server then refuses its save.

### D10: The server gives each text of the confirm step

The check action answers with JSON. For each value with a refused part, the answer holds the name of
the value and the text of each refused part. The texts come in two groups: new, and already stored.
The script takes the label of the field from the form.

The answer is an object with one list, `refused`. Each item of the list is one value, with these
members:

- `kind`: `content` for the content of a post, or `field` for a custom field.
- `slug`: the slug of the custom field, in an item of the kind `field`.
- `new` and `stored`: the texts of the refused parts of the two groups.
- `more`: a text with the number of the parts over the limit of D6, or `null`.

The script must also show the warning dialog box when the server gives no answer. So the textarea
carries the fixed texts in one more data attribute. These are the texts of the confirm dialog box
and of the warning dialog box, with their buttons. The script itself holds no text. The JavaScript
locale files exist for 9 languages only, and they do not change.

The texts go under `camaleon_cms.admin.markup_check` in each of the 12 admin locale files. The user
chose a text in each file (2026-12-09). Claude writes the 11 translations, and no native speaker
checks them. When a file does not hold a text, the admin panel shows the English text, as for the
refusal messages.

### D11: The draft autosave opens no dialog box

The draft autosave runs each minute, and it stores a draft buffer that only its author sees. A
confirm dialog box there interrupts the author for content that no page shows. The confirm dialog
box opens when the author saves the post. The check then compares the new content with the stored
content of the post (D4).

### D12: The draft save refuses the content that the post save refuses

The post save refuses unsafe content in two validations of `Post`.
`reject_untrusted_dangerous_content` runs the save scan. `gate_content_shortcodes` refuses a
shortcode from a role without the `content_shortcodes` permission. The draft save runs no
validation, so it runs neither of them.

Each draft save now runs these two checks for the draft buffer: the save that creates the buffer,
and each later save that updates it. The checks run before the request writes to the database. When
a check refuses the content, the draft save stores nothing. It answers with a JSON error, in the
form that `_post.js` already shows to the author.

`Post` gets one public method that runs only these two checks and gives their messages. So the
rules stay in one place, the model. The user chose to close this gap in this PR (2026-12-11).

The design does not use these three other options:

- Remove `validate: false`. The other validations of a post then refuse a draft buffer, for example
  one with a blank title.
- Copy the two rules into the controller, as the summary check does. The summary is a meta, which
  has no model validation. A copy of a model rule can differ from the rule after a later change.
- A `before_save` callback of `Post` that refuses for each `save(validate: false)`. Plugin code can
  call `save(validate: false)`, and the callback changes what that call does.

### D13: A stored draft buffer and the preview do not change

The fix refuses a draft save only. Camaleon does not rewrite a draft buffer that an earlier release
stored, and the preview shows that buffer as before. The `camaleon_cms:security:scan_content` task
reads each post row, also a draft buffer, and lists such content. The upgrade note tells an
operator to run the task.

The two checks read the content only when a save changes it. So a draft save of a stored buffer
still succeeds when its content does not change. The save of a post with older content does the
same.

A new draft buffer has no stored content, so the two checks read its content at the first draft
save. Without one more rule, an editor gets an error at each autosave of a post with an embed that
an administrator stored. The post save accepts that content, because the editor did not change it.
So the draft save runs no check when the content of the buffer is equal to the stored content of its
post. The post already shows that content, so the buffer adds nothing.

## Risks / Trade-offs

- [JavaScript off, or a script that did not load, gives no check] → The server does not stop the
  save of a trusted role. A text editor needs JavaScript too.
- [A script that calls `form.submit()` gives no check] → That call fires no event that a script can
  stop. No script of the admin panel calls it for a form with a text editor. The trigger of jQuery
  gets the check (D8).
- [While the check cannot run, the form stores nothing] → The browser cannot know if a value holds
  a refused part. So it stops each save, as the user chose (2026-12-11). "Try again" runs the check
  again. The draft autosave keeps the content of a post. An administrator can still store a value
  from code.
- [A change of `secret_key_base` makes the reference of an open form invalid] → The check fails
  until the author loads the form again. The author then loses the edits of a form that is no post
  form.
- [The check reads the values that the browser sends] → Camaleon stores a trusted value as the
  browser sends it. When a hook changes a value after that, the check does not read the changed
  value.
- [Two scripts stop one submit] → The listener remembers the checked values (D8). Feature specs
  cover a submit that `_post.js` stops, and a form that `camaleon_admin_ajax` loads.
- [Each save of a value with refused markup opens the confirm dialog box] → An author can get used
  to "Save anyway". For example, each save of a post with an embedded video opens the confirm dialog
  box. The two groups show what is new in a save. The user chose this rule (D5).
- [Each save of a trusted role sends one more request] → The check parses the two values and
  stores nothing.
- [No native speaker checks the translations] → Each text is short, and a maintainer can correct a
  locale file later.
- [The scan gets a new public method] → `refused_parts` changes no data, and `unsafe_html?` keeps
  its contract.
- [The draft autosave now refuses unsafe content of an untrusted author] → The author sees the cause
  before the post save. `_post.js` sends a refused form one time, and sends it again only after a
  change.
