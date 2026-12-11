# Spec Delta

## ADDED Requirements

### Requirement: The markup gate names each refused part of a value

The markup gate SHALL give the list of the refused parts of a value
(`CamaleonCms::UnsafeMarkup.refused_parts`). A refused part is one part of the value that the gate
refuses. The list SHALL hold each refused element, each refused attribute with its element, and each
refused CSS property. It SHALL hold each other refused part by its kind. `unsafe_html?` SHALL be
true for a value exactly when the list of that value is not empty.

#### Scenario: A refused element and a refused attribute

- **WHEN** the gate reads `<iframe src="/x"></iframe><p onclick="x()">t</p>`
- **THEN** the list holds the `iframe` element and the `onclick` attribute of a `p` element

#### Scenario: A refused CSS property

- **WHEN** the gate reads `<p style="color: red; position: fixed">t</p>`
- **THEN** the list holds the CSS property `position`
- **AND** the list does not hold the CSS property `color`

#### Scenario: A script URL

- **WHEN** the gate reads `<a href="javascript:alert(1)">x</a>`
- **THEN** the list holds the `href` attribute of an `a` element

#### Scenario: A refused part with no element name

- **WHEN** the gate reads `<p>t</p><!-- note -->`
- **THEN** the list holds one refused part, of the kind comment

#### Scenario: A value that passes

- **WHEN** the gate reads `<p style="color: red">text</p>`
- **THEN** the list is empty, and `unsafe_html?` is false

#### Scenario: The list and the verdict agree

- **WHEN** the gate reads each example value of the gate spec
- **THEN** `unsafe_html?` is true exactly for each value with a list that is not empty

### Requirement: The list of refused parts keeps the cost of the verdict

`unsafe_html?` SHALL NOT parse a value more often than before. The gate SHALL parse a value that
passes, and that holds no translation, one time. For a value beyond the parse bound, the list SHALL
hold only one entry, which says that the value is beyond the bound. The gate SHALL NOT parse that
value.

#### Scenario: A value that passes is parsed one time

- **WHEN** `unsafe_html?` reads a value with markup that passes and with no translation
- **THEN** the gate parses the value one time

#### Scenario: A value beyond the parse bound

- **WHEN** the gate reads a value beyond the parse bound
- **THEN** the list holds only one entry, which says that the value is beyond the bound
- **AND** the gate does not parse the value

### Requirement: The content of a draft buffer from an untrusted user is held to the content scan

A draft buffer holds the unsaved content of a post, which the post editor stores while the author
works. For a user without `post_content_unfiltered_html` on the post type, each draft save SHALL be
refused when its content fails the content scan. The answer SHALL hold the message that the content
gate gives for that content, and the save SHALL store nothing. A draft save with a blank title SHALL
still succeed.

#### Scenario: An editor's draft with a script is refused

- **WHEN** an editor without `post_content_unfiltered_html` sends a draft save of a post with
  `<p>Intro</p><script>alert(1)</script>` in the content
- **THEN** the draft save answers with the disallowed-markup error of the content gate
- **AND** no draft buffer is stored

#### Scenario: A refused update keeps the stored buffer

- **GIVEN** a draft buffer of that editor with the content `<p>text</p>`
- **WHEN** the editor sends a draft update with a `script` element in the content
- **THEN** the draft save answers with the error, and the buffer still holds `<p>text</p>`
- **AND** the preview of the buffer shows no `script` element

#### Scenario: Content beyond the parse bound

- **WHEN** that editor sends a draft save with content beyond the parse-size bound
- **THEN** the draft save answers with the size-specific error, and stores nothing

#### Scenario: A draft with allowed markup and a blank title is stored

- **WHEN** that editor sends a draft save with a blank title and the content `<p><b>text</b></p>`
- **THEN** the draft buffer is stored with the content as written

#### Scenario: A trusted draft is stored as written

- **WHEN** an administrator sends a draft save with a `script` element in the content
- **THEN** the draft buffer is stored with the content as written

### Requirement: A draft buffer stored before the scan is not rewritten

A draft buffer that an earlier release stored SHALL NOT be rewritten. A draft save that does not
change the content of such a buffer SHALL succeed. The `camaleon_cms:security:scan_content` task
SHALL list the content of such a buffer.

#### Scenario: A draft save that changes only the title

- **GIVEN** a stored draft buffer of an editor, which holds a `script` element from an earlier
  release
- **WHEN** the editor sends a draft update with a new title and the same content
- **THEN** the draft save succeeds, and the content stays as stored

#### Scenario: The scan task lists the buffer

- **WHEN** an operator runs `camaleon_cms:security:scan_content`
- **THEN** the task lists the content of that draft buffer

### Requirement: A draft buffer with the stored content of its post gets no content check

The post save does not check content that the save does not change. A draft buffer can hold content
that is equal to the stored content of its post. For such a buffer, the draft save SHALL run neither
the content scan nor the shortcode gate. A draft save with other content SHALL get both checks.

#### Scenario: The first draft of a post with an older embed

- **GIVEN** a post whose stored content holds an `iframe` element that an administrator stored
- **WHEN** an editor without `post_content_unfiltered_html` sends a draft save with a new title and
  that same content
- **THEN** the draft buffer is stored with the content as written

#### Scenario: A draft that changes such content

- **GIVEN** the same post
- **WHEN** that editor sends a draft save with the stored content and one more paragraph
- **THEN** the draft save answers with the disallowed-markup error of the content gate
- **AND** no draft buffer is stored
