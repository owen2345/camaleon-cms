# Design

## Decisions

### D1: Camaleon gives the schema of TinyMCE an object with an `exec` method

The schema of TinyMCE has a map of the elements whose content is raw text. For each such element, the
map holds a pattern that finds the end tag. TinyMCE writes the start of the text to `lastIndex` of the
pattern, and then calls only its `exec` method. So an object with that property and that method can
take the place of the pattern of the `script` element.

`camaleon_editor` uses the same technique, and the code of Camaleon that reads raw text already
accepts such an object.

Options that lost:

- **One regular expression:** the end depends on each `<!--`, `<script`, `</script>` and `-->` before
  it, so the expression is long and hard to read.
- **A change of the markup before TinyMCE reads it:** each listener of a plugin then gets the changed
  script text.

### D2: The `setup` function sets the object in a `PreInit` listener

TinyMCE makes the schema directly before the `PreInit` event, and reads the first content after it.
TinyMCE runs the `setup` function before it fires the `AddEditor` event for the new editor. So a
`PreInit` listener that a plugin adds at that event runs after the listener of Camaleon. The object of
the plugin then takes the place of the object of Camaleon.

### D3: The schemas that Camaleon makes get the object too

The paste filter and the rule for two attributes with one name read markup with a schema of their own.
Without the object, they read a part of a script text as tags.

### D4: The rule applies to each role

For a role that is not trusted, the editor removes a `script` element. With the rule of TinyMCE, the
rest of the script text stayed in the content of that role.
