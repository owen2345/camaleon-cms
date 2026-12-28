# Tasks

## 1. Script end

- [x] 1.1 Give the schema of each text editor an object that ends a script as a browser does
  (`design.md` D1, D2, D4). Give it to the other schemas of Camaleon too (`design.md` D3). Verify:
  `spec/features/admin/text_editor_script_end_spec.rb` passes
- [x] 1.2 Describe the change in the 2.9.5 upgrade guide and in `docs/ai/ecosystem.md`. Verify: the
  guide tells an author and a plugin developer what changes
- [x] 1.3 Read a script of an `svg` or `math` element as a browser reads it (`design.md` D5). Give
  an insert, and the content of a trusted role, the end that it lacks. Verify:
  `spec/features/admin/text_editor_script_end_spec.rb` passes

- [x] 1.4 Store the text after a `plaintext` start tag in a `pre` element (`design.md` D6). Verify:
  the plaintext examples of `spec/features/admin/text_editor_script_end_spec.rb` pass

## 2. Archive

- [x] 2.1 Archive the change on the branch, with the sync of the delta spec. Verify:
  `openspec validate --archived` passes
