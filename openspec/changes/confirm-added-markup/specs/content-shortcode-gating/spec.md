# Spec Delta

## ADDED Requirements

### Requirement: A draft save is held to the shortcode gate

A draft buffer holds the unsaved content of a post, and the preview of the post expands its
shortcodes. Each draft save with a registered shortcode in its content SHALL be refused for a role
without the `content_shortcodes` permission. The answer SHALL hold the message of the shortcode
gate, and the save SHALL store nothing.

#### Scenario: An editor's draft with a shortcode is refused

- **WHEN** an editor without `content_shortcodes` sends a draft save of a post with
  `[data field='note']` in the content
- **THEN** the draft save answers with the error of the shortcode gate
- **AND** no draft buffer is stored

#### Scenario: A role with the permission stores the shortcode

- **WHEN** an administrator, or a role with `content_shortcodes`, sends the same draft save
- **THEN** the draft buffer is stored with the content as written

#### Scenario: Content with no registered shortcode is stored

- **WHEN** that editor sends a draft save with the content `<p>Price [in euros]</p>`
- **THEN** the draft buffer is stored with the content as written
