# Spec Delta

## Purpose

Before a save, tell a trusted author that a text editor value holds markup that the save scan
refuses. Show which of that markup is new. The author decides, and the server never refuses and
never changes the value.

A refused part is one part of a value that the save scan refuses, for example an `iframe` element.
The confirm step is the check before a save, with its two dialog boxes.

## ADDED Requirements

### Requirement: The admin panel asks the author to confirm a save with refused markup

The admin panel SHALL ask the author to confirm a save when a text editor value of the form holds a
refused part. The admin panel SHALL ask also when the stored value already holds that refused part.
The confirm dialog box SHALL open before the browser sends the save. The admin panel SHALL ask only
a role that the save scan trusts for the record.

#### Scenario: An administrator adds an iframe to the content of a post

- **GIVEN** a post whose stored content is `<p>text</p>`
- **WHEN** an administrator adds `<iframe src="https://example.com/embed"></iframe>` in the text
  editor and clicks the save button
- **THEN** a confirm dialog box opens and names the `iframe` element
- **AND** the stored content is still `<p>text</p>`

#### Scenario: A save of content with a stored iframe

- **GIVEN** the stored content `<iframe src="https://example.com/embed"></iframe><p>text</p>`
- **WHEN** an administrator changes only the title of the post and clicks the save button
- **THEN** a confirm dialog box opens and names the `iframe` element

#### Scenario: A save with no refused markup opens no dialog box

- **GIVEN** a post whose stored content is `<p>text</p>`
- **WHEN** an administrator changes the text of the content and clicks the save button
- **THEN** no dialog box opens, and the save is stored

#### Scenario: A script sends the form with the trigger of jQuery

- **GIVEN** the "Save pending" link of the post form, which sends the form with the trigger of
  jQuery
- **WHEN** an administrator adds an `iframe` element and clicks that link
- **THEN** a confirm dialog box opens and names the `iframe` element
- **AND** nothing is stored before the administrator answers

#### Scenario: A role that the scan does not trust gets no dialog box

- **WHEN** a contributor saves content with an `iframe` element
- **THEN** no dialog box opens
- **AND** the save fails with the validation error of the content gate

### Requirement: The confirm step covers each text editor of the admin forms

The confirm step SHALL cover the post content and each custom field of the `editor` kind. It SHALL
cover such a field on each admin form that shows the custom fields of a record. It SHALL NOT cover a
value that no text editor writes, such as the summary of a post.

#### Scenario: An editor field of a category

- **GIVEN** a category with a custom field of the `editor` kind
- **WHEN** an administrator adds an `onclick` attribute to a `p` element in that field and saves the
  category
- **THEN** a confirm dialog box opens and names the field

#### Scenario: The summary opens no dialog box

- **WHEN** an administrator types `<iframe src="https://example.com/embed"></iframe>` in the summary
  of a post and saves
- **THEN** no dialog box opens, and the save is stored

### Requirement: The confirm dialog box shows which refused parts are new

The check SHALL compare the refused parts of the new value with the refused parts of the stored
value of the same field. The confirm dialog box SHALL list the refused parts in two groups. The new
parts are those that the stored value does not hold, and the stored parts are those that it already
holds. A new record has no stored value. For a field with more than one value, the check SHALL
compare all new values with all stored values.

#### Scenario: A post with a stored iframe gets an event handler

- **GIVEN** the stored content `<iframe src="https://example.com/embed"></iframe><p>text</p>`
- **WHEN** an administrator saves the same content with `onclick="x()"` on the `p` element
- **THEN** the confirm dialog box lists the `onclick` attribute of the `p` element as a new part
- **AND** the confirm dialog box lists the `iframe` element as a stored part

#### Scenario: A second iframe

- **GIVEN** the stored content `<iframe src="https://example.com/embed"></iframe><p>text</p>`
- **WHEN** an administrator adds a second `iframe` element and saves
- **THEN** the confirm dialog box lists the `iframe` element as a stored part
- **AND** the confirm dialog box lists no new part

#### Scenario: A style value that the text editor writes in another form

- **GIVEN** the stored content `<p style="color: red">text</p>`
- **WHEN** the text editor sends `<p style="color: red; position: fixed">text</p>` at a save by an
  administrator
- **THEN** the confirm dialog box lists the CSS property `position` as a new part

#### Scenario: A new post

- **WHEN** an administrator creates a post with an `iframe` element in the content
- **THEN** the confirm dialog box lists the `iframe` element as a new part

### Requirement: The confirm dialog box names the field and each refused part

The confirm dialog box SHALL show the label of each field that holds a refused part. It SHALL name
each refused element, each refused attribute with its element, and each refused CSS property. It
SHALL name each other refused part by its kind, for example a comment. It SHALL show each name as
text, never as markup.

#### Scenario: Two fields hold refused markup

- **WHEN** the content adds an `iframe` element, and an `editor` field with the label "Intro" adds
  a `script` element
- **THEN** the confirm dialog box lists the `iframe` element below the label of the content
- **AND** the confirm dialog box lists the `script` element below "Intro"

#### Scenario: A name with a markup character is shown as text

- **WHEN** a value adds the attribute `a<b` to a `p` element
- **THEN** the confirm dialog box shows the text `a<b`
- **AND** the name adds no element to the page

### Requirement: The author decides, and the save does not change

The confirm step SHALL NOT change a value, and the server SHALL NOT refuse a save because of the
check. When the author confirms, the browser SHALL send the save as the form holds it. When the
author chooses to return to the editor, the browser SHALL send nothing, and the form SHALL keep
each edit.

#### Scenario: The author confirms

- **GIVEN** the confirm dialog box names an added `iframe` element
- **WHEN** the administrator clicks "Save anyway"
- **THEN** the stored content equals the content of the text editor, with the `iframe` element

#### Scenario: The author returns to the editor

- **GIVEN** the administrator changed the title and added an `iframe` element, and the confirm
  dialog box is open
- **WHEN** the administrator clicks "Back to the editor"
- **THEN** nothing is stored
- **AND** the form still holds the new title and the `iframe` element

#### Scenario: The next save of a confirmed value asks again

- **GIVEN** an administrator confirmed a save with an `iframe` element
- **WHEN** the administrator changes the title and saves again
- **THEN** the confirm dialog box opens and lists the `iframe` element as a stored part

### Requirement: The confirm dialog box waits for the author

The confirm dialog box SHALL stay open until the author chooses. It SHALL have no time limit. The
browser SHALL NOT send the save, and SHALL NOT close the confirm dialog box, before the author
chooses.

#### Scenario: The author does not answer

- **GIVEN** the confirm dialog box is open
- **WHEN** the author clicks no button
- **THEN** the confirm dialog box stays open, and the browser sends nothing

### Requirement: A check with no result stops the save

The browser SHALL wait for the answer of the check for a maximum of 30 seconds. When the check
answers with an error, or gives no answer in that time, the browser SHALL NOT send the save. A
warning dialog box SHALL say that the check did not run and that nothing is saved. The warning
dialog box SHALL let the author run the check again, or return to the editor. It SHALL NOT offer a
save.

#### Scenario: The check does not answer in the time limit

- **WHEN** the check does not answer for 30 seconds
- **THEN** a warning dialog box opens and says that the check did not run
- **AND** nothing is stored
- **AND** the warning dialog box has no "Save anyway" button

#### Scenario: The check answers with an error

- **WHEN** the check answers with an error, or with an answer that the script cannot read
- **THEN** a warning dialog box opens and says that the check did not run
- **AND** nothing is stored

#### Scenario: A second check finds no refused part

- **GIVEN** the warning dialog box is open, and the check can answer again
- **WHEN** the administrator clicks "Try again", and the check finds no refused part
- **THEN** the browser sends the save, and the save is stored

#### Scenario: A second check finds a refused part

- **GIVEN** the warning dialog box is open, and the check can answer again
- **WHEN** the administrator clicks "Try again", and the check finds an `iframe` element
- **THEN** the confirm dialog box opens and names the `iframe` element

#### Scenario: The author returns to the editor after the warning dialog box

- **GIVEN** the warning dialog box is open
- **WHEN** the administrator clicks "Back to the editor"
- **THEN** nothing is stored, and the form keeps each edit

### Requirement: The check stores nothing and answers only for the form of the author

The check SHALL store nothing. A form names its record to the check with a reference that the
server signs, so a browser cannot change it. A form SHALL carry a reference only for a role that
the save scan trusts for that record. The check SHALL give names only for a valid reference of the
current user and the current site. It SHALL answer each other request with an error and no names.

#### Scenario: The check changes no record

- **WHEN** the check runs for a post with new content and new values of its custom fields
- **THEN** the stored content, the stored values of the custom fields and the draft of the post do
  not change

#### Scenario: The form of an untrusted role carries no reference

- **WHEN** a contributor opens the form of a post
- **THEN** the form carries no reference, and the browser sends no check

#### Scenario: A reference from the form of another user

- **WHEN** a user sends the reference that the form of another user carries
- **THEN** the check answers with an error and no names

#### Scenario: A changed reference

- **WHEN** a request sends a reference with a changed record id
- **THEN** the check answers with an error and no names

### Requirement: A draft buffer compares with the values of its post

A draft buffer holds the unsaved content of a post, which the post editor stores while the author
works. For a form that edits the draft buffer of a post, the stored values SHALL be the values of
that post. The draft autosave SHALL open no dialog box.

#### Scenario: A draft buffer that holds the added markup

- **GIVEN** a post with the stored content `<p>text</p>`
- **AND** a draft buffer of that post, which holds an `iframe` element
- **WHEN** an administrator opens the draft buffer and clicks the save button
- **THEN** the confirm dialog box lists the `iframe` element as a new part

#### Scenario: The draft autosave

- **WHEN** the post editor stores a draft buffer with an added `iframe` element
- **THEN** no dialog box opens

### Requirement: The confirm step shows its texts in the language of the admin panel

Each admin locale file of Camaleon SHALL hold each text of the two dialog boxes of the confirm step.
The confirm step SHALL show its texts in the admin language of the user.

#### Scenario: An administrator with the Spanish admin language

- **WHEN** an administrator whose admin language is Spanish adds an `iframe` element and saves
- **THEN** the confirm dialog box shows its title, its lists and its buttons in Spanish

#### Scenario: Each admin locale file holds each text

- **WHEN** a check compares the confirm step keys of the admin locale file for English with each
  other admin locale file
- **THEN** each file holds each key
