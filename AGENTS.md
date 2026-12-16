# Camaleon CMS: Agent Entry Point

Camaleon CMS is a Rails engine shipped as the `camaleon_cms` gem. Everything below applies to every task; load the documents in the table only when the task calls for them.

## Ground rules

- **Gem, not an app.** Root `bin/rails` only runs engine commands. Run app commands (`routes`, `zeitwerk:check`, …) from the dummy app in a subshell: `(cd spec/dummy && bin/rails …)`.
- **Support range.** CI runs Rails 7.1 through 8.1 on Ruby 3.2 through 4.0 (`gemfiles/`, `.github/workflows/`); the gemspec floor is Rails 6.1. Use framework and language APIs that hold across that range. This rule and "Gem, not an app" are the gem's. A host app has no dummy, and it runs the one Rails and Ruby that it pins.
- **Branch first.** Prefix `feature/`, `fix/` or `security/` before writing code (`docs/ai/workflows.md` Phase 1).
- **Specs.** Code changes ship with specs; behavior-preserving refactors and docs/config-only changes are exempt. Say so when a test is infeasible. A vulnerability fix starts with a spec that reproduces it, request or feature over controller (triage: `docs/ai/workflows.md` Phase 2A; templates: `docs/ai/testing.md`).
- **Threat model.** The threat is a visitor, or a value that a link brings into a page. A signed-in role is trusted for the actions that its permissions allow. A value that it stores through such an action is no security finding. A role with the `settings` or the `custom_fields` permission is trusted as an administrator is. The gates stay as they are (`docs/security/permissions.md`, "The gating rule").
- **Security remedy: reject, don't transform.** Content and uploads from untrusted users are scanned and refused at save, never sanitized, stripped or escaped, at save or at render. What passes is stored and served verbatim, so no header, CSP, content-disposition or separate origin may constrain it either: a control that would constrain a trusted user's content is out. Admins can do anything. For other roles prefer the scan; a dedicated default-off permission is the remedy only where no scan can reach a verdict (uploaded JavaScript). Model: `docs/security/permissions.md`.
- **Ecosystem.** Most plugins and themes are separate gems; `README.md` lists the known ones and more exist. A public helper's contract cannot be verified from this repo, so consult `docs/ai/ecosystem.md` before removing, renaming or hardening one.
- **Prose.** A reader must understand all prose easily, and this rule comes before the other prose rules. All prose follows ASD-STE100 Simplified Technical English, in British English, and is concise. This applies to code comments, new commit messages, PR titles and descriptions, the descriptions of new specs, and any Markdown file (`docs/ai/prose.md`).

## Verify before pushing

`bin/rubocop -A` (before the specs, since autocorrect can change behavior), `bin/rspec <the specs the PR adds or changes, plus the adjacent ones>`, `bin/brakeman --no-pager`, `(cd spec/dummy && bin/rails zeitwerk:check)`. The lint runs on the whole repo, as CI lints it, and never on a list of files. With a list of files, RuboCop also corrects a listed file that `.rubocop.yml` excludes. A code file is any file except a Markdown file, in any folder, a file under `openspec/` and a git setting such as `.gitignore`. Run all four when the branch touches a code file.

Before a commit, the same rule applies to the files of that commit (`docs/ai/workflows.md` Phase 3). The spec run of a commit also takes the spec files that the branch adds or changes: `git diff --name-only --diff-filter=d origin/<base>...HEAD -- 'spec/*_spec.rb'`. A commit or a branch that touches code files only under `spec/`, outside `spec/dummy`, runs the lint and the specs. Brakeman and zeitwerk:check read no spec file.

A commit or a branch that changes only comments in its code files runs the lint alone, because a comment changes no behaviour. A magic comment, such as `# frozen_string_literal: true`, is code. A commit or a branch that changes only the descriptions of specs, the strings of `describe`, `context` and `it`, runs the lint alone too. Such a description changes no behaviour. The name of a shared context or of a shared example is code. A change of an example body, a `let` or a helper is code too.

Adjacent specs are those of the code that the PR touches: the same model, concern, controller or helper. `docs/ai/testing.md` "Which specs to run" says how to find them. When the adjacent set is more than half of the suite, run the whole suite instead: it costs the same.

Run the whole suite only in these cases:

- The user asks for it.
- You reproduce a failed CI job (`docs/ai/failures.md`).
- The adjacent set is more than half of the suite (above).

To debug a spec failure, follow `docs/ai/failures.md` too. CI runs the whole suite on every push to the branch of a PR, unless the head commit carries a skip marker (`docs/ai/workflows.md` Phase 3).

A commit that touches `openspec/` also runs `openspec validate --all --strict` and `openspec validate --archived`. `--specs` alone skips a change not yet archived, and `--all` skips an archived one. Only `--archived` checks that an archived change has every task checked (`docs/ai/workflows.md` Phase 4). Given both flags, `validate` runs only the archived set.

A push needs no new check run when each of its commits ran its own checks first, or had none to run (`docs/ai/workflows.md` Phase 3). After an autosquash rebase, `git diff --quiet ORIG_HEAD HEAD` exits with 0 when the rebase kept the tree of the last commit, else the checks run again (Phase 3). A rebase onto the base changes that tree, so the checks run again before the push.

## OpenSpec

OpenSpec records the rules that a developer cannot learn from the code and its RSpec examples. Plan with OpenSpec only when the work adds or changes one of these:

- **A public contract:** a hook, a public helper, a stored format or a JavaScript function that a plugin, a theme or a host app uses.
- **The security policy:** a permission, a gate, a save scan, or the content that a role can store.
- **A cross-cutting design:** a decision that several subsystems must follow.

All other work needs no OpenSpec change. Examples are a bug fix outside these three cases that restores the intended behaviour, a refactor, a dependency update and a docs change. The RSpec examples record the behaviour, and the changelog tells the upgrader. If such work makes a requirement in `openspec/specs/` false, correct that requirement directly, in the commit of the work.

The skills are `openspec-explore`, `openspec-propose` or `openspec-new-change`, then `openspec-apply-change`, `openspec-verify-change` and `openspec-archive-change`. Run `openspec list --json` first and continue a matching active change instead of opening a duplicate. Archive on the branch, before merge, committed in the PR (`docs/ai/workflows.md` Phase 4). The rules of the three cases above become requirements in `openspec/specs/`, not journals under `docs/`. `docs/ai/workflows.md` Phase 2E limits the size of each OpenSpec file.

## Load per task

| Task | Load |
|---|---|
| Branching, vulnerability triage, refactoring protocol, commits, PRs, changelog | `docs/ai/workflows.md` |
| Writing or running tests; reproducing vulnerabilities | `docs/ai/testing.md` |
| Debugging a failed check: the second run, the bisect, a failed CI job | `docs/ai/failures.md` |
| Reading or writing app code: paths, namespacing, decorators, hooks, plugins, idioms | `docs/ai/reference.md` |
| Removing, renaming or hardening a public helper, hook or API | `docs/ai/ecosystem.md` |
| Env files, keys, credentials | `docs/ai/secrets.md` |
| Self-audit before opening a PR | `docs/ai/criteria.md` |
| Cutting a release | `docs/releasing.md` |
