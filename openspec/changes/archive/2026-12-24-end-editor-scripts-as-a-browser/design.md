# Design

## Decisions

### D1: Camaleon gives the schema of TinyMCE an object with an `exec` method

TinyMCE finds the end of the text of a `script` element with a pattern of its schema. An object with
the `lastIndex` property and the `exec` method of a pattern can take the place of that pattern. The
comment of `scriptEndPattern` in `_data.js` tells how TinyMCE uses that property and that method.

`camaleon_editor` uses the same technique, and the code of Camaleon that reads raw text already
accepts such an object.

Options that lost:

- **One regular expression:** the end depends on each `<!--`, `<script`, `</script>` and `-->` before
  it, so the expression is long and hard to read.
- **A change of the markup before TinyMCE reads it:** each listener of a plugin then gets the changed
  script text.

### D2: The `setup` function sets the object in a `PreInit` listener

A `PreInit` listener that a plugin adds at the `AddEditor` event runs after the listener of Camaleon. The
object of the plugin then takes the place of the object of Camaleon. The comment at that listener in
`_data.js` gives the sequence of the events of TinyMCE.

The listener sets the object also when the TinyMCE setting `special` of a page leaves `script` out. With
no `script` in that setting, TinyMCE reads the text of a script as markup. It then stores `if (a<b && c>d)` with
a `strong` element in it. The editor of a role that is not trusted then keeps the script text as content.

Options that lost:

- **The `special` setting wins:** the editor of such a page then changes the code of a script at each
  save.

### D3: The schemas that Camaleon makes get the object too

The paste filter and the rule for two attributes with one name read markup with a schema of their own.
Without the object, they read a part of a script text as tags.

Options that lost:

- **Only the schema of the editor gets the object:** the dialog box of a paste then lists a part of a
  script text as items.

### D4: The rule applies to each role

For a role that is not trusted, the editor removes a `script` element. With the rule of TinyMCE, the
rest of the script text stayed in the content of that role.

Options that lost:

- **The rule applies only to a trusted role:** a part of a script text then stays in the content of each
  other role.

### D5: The editor reads a script of an svg or math element with the tokens of a browser

A browser reads the text of a `script` element of `svg` or MathML as markup. The rule for a script of
HTML is wrong there. So the object reads such a script with the search that Camaleon already has for the
tokens and the namespaces of a browser. The element ends at its end tag, or at a tag that ends an element
around it.

The `namespaces` function of the editor script also keeps the open elements of HTML outside each `svg`
element. An end tag of such an element can end the `svg` element too, by the scope rules of a browser.
Without that list, the editor read an HTML script after `<div><svg></div>` as markup. Each step of the
editor that calls `namespaces` uses the same list.

The same rules serve the elements of HTML in an element of `svg` that holds HTML, such as
`foreignObject`. Without them, a `p` element with no end tag stayed open there. The editor then read the
script after the `foreignObject` element as a script of HTML.

The function also keeps two more states, as a browser does. The first is the way in which each open
`template` element reads a table part. The second is the list of the formatting elements that a browser
opens again. The comment of `namespaces` gives the rules of a browser for both. Without the first state, a
`tr` start tag after `<template><div></div>` ended an `svg` element that a browser keeps open. Without the
second one, the `</b>` in `<p><b></p><svg></b>` ended no `svg` element.

Options that lost:

- **Only a rule for a CDATA section:** an end tag in a comment still ended the script. A start tag
  such as `<p>` before the section did not end it, and the editor then removed content that a page shows.
- **The rule of TinyMCE in an `svg` element:** a CDATA section with `</script>` in it cut the script.
- **The parser of the browser:** it gives no place in the markup for the end of an element.
- **The list in the script search alone:** the other steps still read the `svg` element as open after
  `<div><svg></div>`. For them, a `<style/>` tag there was an empty SVG element. A `<script>` tag in the
  text of that `style` element then started a script, which took the rest of the content.
- **One rule for each end tag of HTML:** a `</form>` then ended a script that a browser keeps open. An
  end tag behind a `foreignObject` element ended such a script too.

### D6: The text of a plaintext element goes into a pre element

A browser reads each character after a `plaintext` start tag as text, and no tag ends that element.
TinyMCE read that text as markup, and wrote a `plaintext` end tag after it. A page then showed that end
tag and the changed tags as text, and the element made text of the rest of the page. A `pre` element
shows the same text with the same default style, and an end tag ends it. So each text editor stores that
text in a `pre` element.

Options that lost:

- **The `plaintext` element stays:** TinyMCE cannot write that element with no end tag, and a page shows
  each end tag after it as text.
- **Only the editor of a trusted role:** the editor of another role removed the tag, and the text after it
  became markup.
