# Workflows

## Phase 1: Branch Initialization

Before writing any code:

1. Start from the latest `master`.
2. `git checkout -b <type>/<brief-description>` with the prefixes from `AGENTS.md` (`feature/`, `fix/`, `security/`), and tell the user the branch name.
3. For a security fix, run the Vulnerability Triage Protocol (Phase 2A) before writing the fix.

---

## Phase 2: Execution

### A. Vulnerability Triage Protocol

Verify that a reported vulnerability is present and exploitable in this codebase before acting on it.

1. **Proof of presence.** Do not assume the report is correct. Dependency report: `bin/bundler-audit update && bin/bundler-audit check` — does the gem and version match `Gemfile.lock`? Code or static report: `bin/brakeman -z --only-files <file_path>` — does Brakeman flag the line? Otherwise grep the codebase for the pattern.
2. **Verdict**, stated to the user as one of: ✅ **Legit** (present in our context, with the evidence), ❌ **False positive** (a library we do not use, a pattern only in test-only code, …), ⚠️ **Unverifiable** (the tools cannot confirm the risk; recommend a manual audit).
3. **Only on ✅ Legit**, write the failing reproduction first (rule in `AGENTS.md`; shape in `docs/ai/testing.md`, "Security Vulnerability Reproduction"), then the fix.

### B. Development

The spec-coverage, reproduce-first and reject-don't-transform rules are in `AGENTS.md`. The full security model — the gating rule, the remedy rule, and the pieces that implement them (`CamaleonCms::UnsafeMarkup`, model-level gates, `unfiltered_content!`-style opt-outs, the `camaleon_cms:security:scan_*` audit tasks) — is `docs/security/permissions.md`; read it before touching content saves, uploads, or a permission.

### C. Refactoring Protocol

- **Step-0 cleanup:** before a structural refactor of a file over 300 LOC, remove dead code (unused methods, unused requires, debug output) in its own commit first.
- **Phased execution:** no large multi-file refactor in one pass. Phases touch at most 5 files each; run verification and wait for explicit approval between phases.

### D. CI Parity

Before pushing, `AGENTS.md` "Verify before pushing" passes, as scoped there.

### E. OpenSpec Files

`AGENTS.md` "OpenSpec" says which work needs an OpenSpec change. These rules keep the OpenSpec files short, also when a commit corrects a requirement directly:

- **Requirement:** state one rule that a plugin, a theme, a host app or a role depends on. Do not describe how the code obeys the rule.
- **Scenarios:** write one to three for each requirement: the normal case, and the refusal or the limit that defines the rule. Write each other edge case as an RSpec example only. CI runs an RSpec example, but `openspec validate` reads only the structure of a scenario.
- **`design.md`:** write each decision, its reason and the options that lost, in a maximum of 150 lines. Write a fact about a browser or a library in a comment at the code that depends on it.
- **Old requirements:** apply these rules to each requirement that the branch changes. Do not rewrite the other requirements of the file.

A requirement can have more than three scenarios when each one states a different part of a public contract or of the security policy.

---

## Phase 3: Commit Guidelines

**One fix per commit by default, committed as soon as it is green.** When a review or an audit finds several defects, all their fixes go in the same PR. Each fix comes with the spec that reproduces the defect. A fix can be only a spec or only docs, when that is the whole fix. When a spec is infeasible, the commit message says why.

Related fixes can share a commit. Unrelated fixes never share a commit, also on a pushed PR branch. Related fixes are:

- The fixes of one finding, or of one failed check.
- The fixes of findings on the same sentences, function or spec example.
- The changes of one autocorrect run.
- A failure fix and the uncommitted fix that it joins (below).

Commit each fix or group of related fixes as soon as the `AGENTS.md` checks pass for what it touched. Commit the fix before you start an unrelated fix.

Run the checks in their order. Run `bin/rubocop -A` first, on the whole repo, as `AGENTS.md` "Verify before pushing" says. The changes of the lint go in the commit of the fix.

Then run the specs of the fix, the adjacent specs and the spec files of the branch (`AGENTS.md`). When no spec file applies, skip the spec run: `bin/rspec` with no files runs the whole suite. Then run brakeman and zeitwerk:check. Do not run the checks before you start a change.

A failure fix is the fix of a failed check. It goes in the first case of this list that holds:

- **Bisect names an earlier commit of the branch:** a fixup commit of that commit (below).
- **Another fix is uncommitted:** the commit of that fix. A flake fix for a flake that was there before the branch goes there too: a commit of its own needs the temporary-index recipe below.
- **Otherwise:** a commit of its own.

After a failure fix, run the checks again, the lint first.

When a check fails, find its cause as `docs/ai/failures.md` says. That document holds the second run, the bisect in a scratch clone and the reproduction of a failed CI job.

When bisect (`docs/ai/failures.md`) names a commit of the branch as the cause, record the tree of the checkout first. `.claude/skills/review-loop/scripts/checkout-tree.sh <checkout>` prints it, with no change to the index: `<before>`. Make the failure fix, run the lint, and record the tree the same way as `<after>` before the other checks. The difference between the two trees must be the failure fix alone. Do not change the uncommitted fix between the two records. After a repair of the failure fix, record `<after>` again.

Commit the failure fix from a temporary index, so that no file of the checkout changes: `.claude/skills/review-loop/scripts/fixup-commit.sh <checkout> <before> <after> <sha>`. `<checkout>` is the path of the checkout, and `<sha>` the commit that bisect names. The message names the SHA, not the subject. With an older commit of the same subject in the fold, a `fixup! <subject>` commit lands after the oldest of them, the wrong commit. When the script exits with 1, the two fixes touch the same or adjacent lines, or a file that the uncommitted fix adds. They are related fixes, so the failure fix joins the commit of the uncommitted fix.

Any other exit above 1 means that the script made no fixup commit: report its output and stop.

Then commit the uncommitted fix, after `git add -A`, and run the lease checks (below) when the fold rewrites a pushed commit. Fold the fixup commit last, if any, with `GIT_SEQUENCE_EDITOR=true git rebase -i --autosquash <sha>~1`: a rebase does not start while the tree has changes. When the rebase stops on a conflict, resolve it and continue. After every fold, `git diff --quiet ORIG_HEAD HEAD` exits with 0 when the fold kept the tree. Else run the checks again before the push. A plain `--autosquash` folds nothing before git 2.44, and the rebase still reports success.

In the fold, `<sha>` is the oldest commit that the fixup commits name. Fold before any other rebase, which can give the fixed commits new SHAs that the messages of the fixup commits no longer match. After the fold, `git log --format=%s <sha>~1..HEAD | grep -c '^fixup!'` prints 0, and exits with 1, when the fold left no fixup commit. A count above 0 means that the fold left a fixup commit: do not push, and find the cause. A `fatal:` line from `git log` means that `<sha>~1` is wrong, not that no fixup commit is left.

**A fix and its notes go in one commit.** The commit of a fix holds the code, the spec and the documents that record the fix. Those documents are the OpenSpec artifacts, the upgrade guide and other docs. Do not add those notes in a later commit, which leaves a commit where the code and the documents disagree.

The Phase 4 changelog entry and the OpenSpec archive step stay commits of their own. One exception applies in the review loop. When the loop fixes a bug that is older than the branch, the commit of the fix also holds its changelog entry, if any.

To add notes to an earlier commit, run `git commit -m 'fixup! <sha>'`, then `GIT_SEQUENCE_EDITOR=true git rebase -i --autosquash <sha>~1`. The rebase rewrites only that commit and the later ones.

To push a rewrite of a pushed commit, run `git push --force-with-lease=<branch>:<remote sha> origin <branch>`. `<remote sha>` is the last commit of the branch that you pushed or pulled. With this lease, the push fails when someone else pushed after `<remote sha>`. Always give that SHA. A background fetch, which an IDE can do, moves `origin/<branch>`, and a lease without a SHA trusts it.

Before the first rewrite of pushed commits, make sure that your branch holds `<remote sha>` (`git merge-base --is-ancestor <remote sha> HEAD` exits with 0). Also make sure that the remote branch is at `<remote sha>`: `git ls-remote origin refs/heads/<branch>` prints that SHA. When either check fails, do not rewrite, and tell the user. A fold, an amend and a rebase are rewrites. A push or a pull sets a new `<remote sha>`, and the checks run again before the next rewrite. Push a change that rewrites no pushed commit with a plain `git push`.

GitHub decides **per push, not per commit** whether a push skips CI: it reads the skip marker off the head commit of the push. A marked head suppresses every workflow for that push, including the `pull_request` event when the PR is opened at that tip. To skip CI, write a marker as a literal token on its own line at the end of the message:

```
<commit subject>

[skip ci]
```

GitHub reads these bracket markers anywhere in the message:

- `[skip ci]`
- `[ci skip]`
- `[no ci]`
- `[skip actions]`
- `[actions skip]`

GitHub also reads a `skip-checks: true` trailer, with or without the space, as the last line after two empty lines, which only `git commit --cleanup=verbatim` keeps. A commit message that only names a bracket marker skips CI too. Write "skip-ci directive" instead, unless you want to skip CI.

A commit is **docs-only** when it touches only documentation (`.md` files, `README.md`, `docs/`), `CHANGELOG.md`, `openspec/`, comments, or config with no code path. A commit that changes only the comments of a code file, or only the descriptions of specs (`AGENTS.md` "Verify before pushing"), is docs-only too. A magic comment is code.

1. **The entire PR is docs-only** (every commit on the branch): mark **every** commit, including the first, so the PR runs no CI at all — this overrides rule 2. Earlier unmarked commits do not change this: mark the next commit, and leave the pushed messages as they are. `master` carries no branch protection, so a PR with zero runs still merges; if a required-status-check rule is ever added this carve-out must go (check with `gh api repos/owen2345/camaleon-cms/branches/master --jq '.protected'`).
2. **The PR contains a code change somewhere.** For each push ask: *has this PR already had a full check run on an earlier push?*
   - **No** (no PR yet, or every push so far was docs-only): omit the marker, even on a docs-only push, and say why in the message. A mixed PR gets one full run over its code, and a marked head produces none.
   - **Yes**, and every commit of this push is docs-only: include it. CI validates the tree at the head commit, and a changelog edit changes no tree an earlier run covered. A push with a code commit omits the marker. The Phase 4 changelog commit comes after the PR exists, so it is normally this case. The condition is *no run yet*, not *last commit*.
3. **Consequences to plan for.** A marked push moves the PR head without a run and leaves the passing checks on the previous SHA; fine while `master` has no required checks, re-trigger only if that changes. If you pushed a docs-only commit *without* the marker by mistake, cancel the now-stale runs on the *previous* SHA, not the new ones. Push a marked docs-only commit only once GitHub has created the run for the code push before it (`gh run list --branch <branch>`): a marked push landing seconds after a code push supersedes that push's `pull_request` event before its run exists, and the code gets no run at all.
4. **Never mark a release PR.** The Release workflow refuses a commit with no successful `current_support.yml` and `audit.yml` runs, and a version bump is a code change anyway. See `docs/releasing.md`.

---

## Phase 4: PR Submission & Maintenance

1. **PR description.** Required: a **What and Why** summary and one sentence of **User-Visible Impact** (or "None"). Not allowed: a Files Changed section, test or example counts, verification logs or commands, commit SHAs or history references, and any evolution narrative — describe the PR's net what/why/how as it now stands, and when commits are added later fold their substance into the description instead of appending follow-up or review-history sections.

2. **Metadata maintenance.** A change to setup, test or CI commands updates every document that states the command, in the same PR.

3. **Changelog.** After creating the PR, commit an entry under `## Unreleased` that links it:

    ```
    - **Security fix:** Fix mass assignment and open redirect vulnerabilities in SitesController, [#1152](https://github.com/owen2345/camaleon-cms/pull/1152)
    ```

    The entry is a lookup target for someone deciding whether an upgrade affects them, not a narrative; the reasoning lives in the PR description. The **entire entry must not exceed 500 characters**, PR link and reporter credit included, and it does not restate the root cause, the code path, the attack mechanics or the design rationale. Keep a **Breaking changes** list inline only for what the reader must act on or will observe: two to four bullets, one or two sentences each, *what changed for the reader*, never *why*.

    Everything else that an upgrader must do or know lives in the release's upgrade guide, `docs/upgrading-to-<version>.md`. The guide holds operator actions with copy-paste commands, observable behaviour changes, and notes for theme and plugin developers.

    The CHANGELOG section of each released version has one banner with a link to the guide (see the `## [2.9.3] …` section). Every entry whose notes moved ends with a link to its section of the guide, for example `[Upgrade notes](docs/upgrading-to-<version>.md#sessions--login)`.

    Mid-cycle, before the guide exists, draft an upgrader note inline under a **Notes for upgraders** bullet. The release step consolidates those notes (`docs/releasing.md` Step 1). Once `docs/upgrading-to-<version>.md` exists mid-cycle, new and existing unreleased entries put their detail there and keep only the one-line action plus the anchor link. Before you commit, read the entry again as a person who did not see the PR. If a fact does not change what that person does, move it to the PR description or the upgrade guide.

4. **Archive the OpenSpec change before merge.** For work that you planned with OpenSpec, run the `openspec-archive-change` skill on the branch. Commit the result in the PR. When the skill asks, choose the sync: it syncs the delta specs into `openspec/specs/<capability>/spec.md` and moves the change to `openspec/changes/archive/YYYY-MM-DD-<name>/`. `master` never carries a completed-but-unarchived change, and every box in `tasks.md`, the archive task included, is checked before the branch merges.

    After a release, delete the archived changes that the release contains, in a docs-only PR. Then the archive holds only the changes since the last release. Before you delete a change, read its `design.md`. If a decision still applies, copy it into the requirement or into the document of its subject, for example `docs/security/permissions.md`. Git keeps the deleted files.

5. **Quality gate.** Self-audit against `docs/ai/criteria.md` before completion.
