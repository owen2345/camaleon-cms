# Spec Delta

## ADDED Requirements

### Requirement: The text editor of a trusted role reads an insert with the elements around the caret

This requirement applies to an insert, to a paste and to markup that a script sets at the selection. A
browser reads such markup with the rules of the element at the caret. For a caret in an element of `svg`
or MathML, the editor of a trusted role SHALL read it with those rules too. An end tag in that markup
SHALL end no element around the caret. An open comment, an open CDATA section and a tag with no end in
that markup SHALL leave no marker of TinyMCE in the content.

#### Scenario: A comment that holds the end tag of an element with raw text

- **WHEN** a script inserts `<style>x<!--y</style>z` at a caret in the `g` element of `<svg><g>ab</g></svg>`
- **THEN** the insert ends with no error
- **AND** the editor returns `<style>x<!--y</style>z--></style>` at the caret, in the `g` element

#### Scenario: A tag with no end, and an end tag of an element around the caret

- **WHEN** a script inserts `<a b="` at such a caret
- **OR** it inserts `</svg><style>x<!--y</style>z`
- **THEN** the editor returns no marker of TinyMCE
- **AND** the `svg` element still holds the `g` element with the text before and after the caret

#### Scenario: A caret in an element of HTML

- **WHEN** a script inserts `<style>x<!--y</style>z` after the `a` of `<p>ab</p>`
- **THEN** the editor returns `<p>a<style>x<!--y</style>zb</p>`, as the rules of HTML read that markup
