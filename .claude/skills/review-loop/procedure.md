# Review loop procedure

The procedure of a run. `SKILL.md` gives the parameters and makes the copies of the rule files, and a run follows the copies.

## Pass start

Every pass starts with two reads of the ledger. `<scripts>` is `tmp/review-loop/<repo>/<pr>.rules/.claude/skills/review-loop/scripts`, the copy of the scripts of this skill. A command of a `docs/ai` copy that names `.claude/skills/review-loop/scripts/<name>`, the live script, runs as `<scripts>/<name>` in the loop. Those scripts live in the skill too, so that one archive copies them with the rule files (intended). `<this run>` is `<scripts>/this-run.sh <ledger>`: the lines of this run, from its header on.

The first read is `<scripts>/verdicts.sh <ledger>`, redirected (`>`) to `tmp/review-loop/<repo>/<pr>.verdicts`, which **Verdicts** steps 1 to 3 and the finders grep. It prints the REFUTED, DECISION and CONFLICT rows of the whole ledger, then the DEFERRED rows of this run. Each row prints in a compact form that ends with its HEAD. That HEAD is the `<sha>` after the last `judged at` in its evidence, else the `setup HEAD` of its run (the first run's for pass 0).

The second read, `<scripts>/run-state.sh <ledger>`, prints the state lines of this run and every line after its last PASS line. A PASS line prints as the pass, the HEAD pair and the state. A FIXED row before that PASS line prints as the pass, the location and the category. Read a whole row (`grep -aF -- '<text>' <ledger>`, with `'\''` for an apostrophe) only when a finding names its location or claim.

The `setup HEAD` line of this run gives `<checkout>`, `<project>`, `<head>`, `<base-ref>` and `<polished>`. A command on the branch runs against the checkout: `git -C <checkout> …`, `(cd <checkout> && bin/…)`, `gh … --repo <project>`. The ledger commands run in camaleon-cms, and a spec run in the spec clone (`spec-runs.md`).

A cut-off pass is a pass that an earlier turn left without its PASS line. In pass 1, the `setup HEAD` line takes its place, and the turn of its setup starts pass 1. Its open work is the lines after that line and a candidate file of this pass in `tmp/review-loop/<repo>/<pr>.candidates/`. It finishes as `resume.md` says.

Every pass runs the checkout test (**Checks**) first.

## Pass

Run `/code-review <effort> --fix --max-findings all --include-nits --include-pre-existing` on the checkout: no target for camaleon-cms, the checkout path for another repo. Give it no other argument: it reads any other text as the target. Put no full stop directly after a flag or a value. `/code-review` does not recognise a flag or value that ends with a full stop. The turn gives the brief (below) to the review itself, not in the arguments.

The scope of the review is `git -C <checkout> diff <scope start>...HEAD -- <no openspec skills>`, whatever range `/code-review` picks on its own. `<scope start>` is `<base-ref>` in passes 1 and 2, and the `<before>` of the previous PASS line from pass 3 on. A pass with an empty scope is CLEAN with no review.

`<no openspec skills>` stands for two arguments of `git diff`: `':(exclude).*/skills/openspec*' ':(exclude).*/skills/.openspec-target'`. With them, the diff omits the OpenSpec skills under `.agents/`, `.claude/` and `.junie/`. Only `openspec update` changes the files of these skills, so the loop never reviews or edits them (intended). If a finding is about a file of an OpenSpec skill, ignore the finding.

Also ignore a finding about the prose of a vendored or generated file (intended). For example, ignore a finding about an unclear sentence in the TinyMCE `readme.md`. **Verdicts** step 4 defines both kinds of file, and `docs/ai/prose.md` does not apply to them. A false statement or a wrong command in such a file is a correctness defect, not a finding about prose.

A candidate is a finding that a finder of `/code-review` records in its candidate file (below), also when the review does not report it. A finding or a candidate that the loop ignores gets no verifier, no vote, no verdict and no ledger row. No list or report of the loop names such a finding or candidate.

`@{upstream}...HEAD` lacks the pushed commits, and the PR number lacks the commits of this run. Without `all`, a stored limit applies to every pass. Without the two `--include` flags, some models omit minor findings (nits) and bugs that are older than the branch. When the review cannot cover the scope, stop and say so. Apply findings only as the verdicts allow.

The report of `/code-review` does not have every candidate of the finders. After every review, compare the candidate files and the verifier files of that review (below) with its report. The verifier files hold the votes, which show the refuted candidates. Two candidates with the same claim and location are one finding. One reported finding can name several locations. A candidate with the same claim at one of these locations is then in the report.

The two kinds of candidate below also get a verdict and a ledger row, by the same steps as a reported finding (**Verdicts**). This rule applies also when the review reported fewer findings than its limit (below). The two kinds are:

- **Refuted candidates:** each candidate that at least one verifier refuted and that the report does not have. If your own check (**Verdicts** step 1) also refutes that candidate, the verdict is REFUTED.
- **Omitted findings:** each other candidate that the report does not have.

The command that appends the rows (**Ledger rows**) also appends one line `omitted <claim> | <location>` per omitted finding. The claim and the location are the same as in the ledger row of the finding. A resumed pass reads those lines to list the omitted findings. It also reads the verifier files of the pass, to list the candidates that a verifier refuted.

Also with `all`, `/code-review` can limit the number of findings, and it states that limit when it starts. A review reached its limit when it reports that number of findings. If a review reached its limit, append the line `limit <limit> omitted <count>` in the command that appends the rows. `<limit>` is the limit that the review stated. `<count>` is the number of omitted findings, also when it is 0.

At the end of every pass, write a list above the PASS line. The list holds each REFUTED finding and each omitted finding of the pass. It also holds each candidate that a verifier refuted and that your own check did not refute, also when the review reported that candidate (intended). Give the claim, the location, the verdict and the reason of each one. If the pass has none, say so.

A pass that applied a rework fix (**Pass states and stop**) runs the review once more before its PASS line, when each condition below holds:

- The previous pass is SETTLED, CLEAN or REWORK.
- Each correctness fix of this pass is rework.
- No DECISION or CONFLICT row of this pass stops the run.

The `<scope start>` of that review is `<before>`: its scope is the commits of this pass. Its candidate and verifier files take `<pass>r` in place of `<pass>`. Before it, the first read of **Pass start** runs again, so the verdicts file holds the rows of this pass.

A correctness fix of that review is no rework, whatever sentence it fixes, and the pass is UNSETTLED. That review runs also in a resumed pass (`resume.md`), when no `review` line follows the FIXED rows of the rework fixes.

Before the review, save the diff without the added files: `git -C <checkout> diff --diff-filter=a <scope start>...HEAD -- <no openspec skills> > tmp/review-loop/<repo>/<pr>.diff`. The diff keeps the old text of a rewritten file: the removed-behavior angle reads it. The brief of the review:

- gives the finders that path, for the Read tool, and the paths of the added files (`git -C <checkout> diff --diff-filter=A --name-only <scope start>...HEAD -- <no openspec skills>`). A finder reads those files, and the sections of a changed file that hold its hunks, in the checkout.
- names the verdicts file of **Pass start**, with no copy of its rows. A finder greps it before it keeps a candidate: `grep -aiF -- '<claim word>' <verdicts file> | grep -aiF -- '<claim word>' | tail -n 30`, with `'\''` for an apostrophe, and a hit with the same claim is a match. A match on a REFUTED, DECISION or CONFLICT row drops the candidate when the HEAD of the row still has that code (**Verdicts** step 2). The test is `git -C <checkout> show <HEAD>:<path> | grep -cF -- '<fragment of the quote>'`, with the repository path of the row's file as `<path>`, on the newest such row: a count above 0 drops. A match whose candidate names evidence that the claim of the row does not keeps the candidate, and the finder quotes the row. Any other match keeps it, for **Verdicts** steps 1 and 2.
- tells each finder to append its candidates to `tmp/review-loop/<repo>/<pr>.candidates/<pass>-<angle>.md` in camaleon-cms, and to end the file with a line `done`. The brief and the prompt of a finder name no candidate file of an earlier pass, and no ledger.
- tells the finders not to review the OpenSpec skills (above): only `openspec update` changes them. If a finder still reports a finding about such a skill, the review starts no verifier for the finding.
- tells the finders not to report a finding about the prose of a vendored or generated file (above). If a finder still reports such a finding, the review starts no verifier for the finding.
- tells the finders not to review the message of a commit: the loop never rewrites a commit.
- tells the finders and the verifiers to leave the checkout as it is, apart from their candidate and verifier files. A probe runs in the scratchpad or on a scratch copy there, and starts no spec run.
- asks for two independent verifiers of a correctness finding on a Markdown file: CONFIRMED needs both, and one confirming vote keeps it PLAUSIBLE. A correctness finding is one whose claim is a correctness defect (**Verdicts** step 5), whatever category the review gave it. Any other finding keeps the one vote of `/code-review`, or has no vote when `/code-review` starts no verifiers. Each verifier appends its votes to `tmp/review-loop/<repo>/<pr>.candidates/<pass>-verify-<n>.md`, which a resumed pass reads. Each vote starts with the claim and the location of its candidate, as the candidate file gives them. A label alone, such as `V1`, does not tell a resumed pass which candidate the vote is about.
- tells the conventions angle which `AGENTS.md` to read. A sibling checkout can have an `AGENTS.md` of its own: `git -C <checkout> ls-files AGENTS.md` then prints the name. For such a checkout, the angle reads the `AGENTS.md` of the checkout, and not the `AGENTS.md` of camaleon-cms. For every other repo, the angle reads the live `AGENTS.md` of camaleon-cms, not the copy. The "Support range" rule of the camaleon-cms `AGENTS.md` says which ground rules do not bind a host app. The angle also reads the `CLAUDE.md` of a sibling checkout, if `git -C <checkout> ls-files CLAUDE.md` prints the name.

The `AGENTS.md` of a sibling checkout replaces the conventions of the camaleon-cms `AGENTS.md` in the review (intended). A repository with its own `AGENTS.md` states all its conventions there. A Camaleon plugin that wants the ground rules of Camaleon must repeat or name them in its own `AGENTS.md`. If the `AGENTS.md` of the plugin names rules of the camaleon-cms `AGENTS.md`, the conventions angle also reads those rules in the live camaleon-cms `AGENTS.md`.

The `AGENTS.md` of a sibling checkout can also give rules for prose, commit messages or the changelog. The loop follows those rules when it writes a fix or a commit message for the checkout. For a point that the `AGENTS.md` of the checkout does not cover, the loop follows `docs/ai/prose.md` and `docs/ai/workflows.md`. The Markdown gate and the message gate test only the rules of camaleon-cms. If a gate prints a line about text that obeys the `AGENTS.md` of the checkout, keep the text. If the message gate prints only such lines, run the commit without the gate.

## Ledger rows

pass | claim | file + function, spec example or doc section heading (no line numbers and no `|`) | category | verdict | evidence (fix SHA, then `fixes <sha>` for a failure fix of an earlier commit or `rework` for a rework fix, or reason + `judged at <sha>`)

Append the rows other than FIXED when their findings get a verdict, in one command. That command also appends the line `review` and one line `todo <claim> | <location> | <category>` per finding with the verdict FIXED. The same command appends the `omitted` lines and the `limit` line of the review, if any (**Pass**). The `review` line records that the review ran, also with no finding. Append a FIXED row joined with `&&` to the commit of its fix, which gives the row its SHA. A SHA in a row has 12 characters (`git -C <checkout> rev-parse --short=12 <sha>`), and the `setup`, `ci` and `fix` lines keep the full value.

The message of a commit follows `docs/ai/prose.md`: a subject line and at most three sentences, with no pass number and no ledger label. `docs/ai/workflows.md` Phase 3 decides its skip marker, for the one push of the run at the STOP. Write it to a file outside the checkout, with an absolute path, for `git -C <checkout> commit -F <file>`. The message gate, `<scripts>/message-gate.rb <file>`, prints each sentence over 25 words and the sentence count when over three, and exits with 1. Reword the message when the gate prints a line, unless **Pass** keeps the text of that line. Join the gate with `&&` to `git -C <checkout> commit -F <file>`.

The Markdown gate of `docs/ai/prose.md` reads the staged diff, `git -C <checkout> add -A && git -C <checkout> diff --cached -U99999 -- '*.md' | <scripts>/markdown-gate.rb`, before each append of `fix` lines, and the diff of the fold (`stop.md`). Judge its output as that document says.

A failure fix (`docs/ai/workflows.md` Phase 3) also gets a FIXED row, with the check as its category. The category is `ci` for a failed suite job and `flake` for a flake. A repair of a failure that the uncommitted fix caused is part of that fix, with no row. The loop never rewrites a commit: a rewrite gives commits new SHAs, which the rows no longer match. A failure that an earlier commit of the branch caused gets a fixup commit (Phase 3). The user folds the fixup commits with `GIT_SEQUENCE_EDITOR=true git rebase -i --autosquash <sha>~1`, where `<sha>` is the oldest fixed commit, and the report names the fixup commits and `<sha>`.

## Verdicts

Check the steps in order. The pass applies only FIXED and leaves no finding without a verdict, except the findings that **Pass** ignores. A bug that is older than the branch gets a verdict by the same steps, so the pass can fix it in this PR (intended). The start commit of the branch is the last commit that the branch shares with its base branch. `git -C <checkout> merge-base <base-ref> HEAD` prints it. If a failed check also fails in the same way at the start commit, the run still stops (`spec-runs.md`).

If users notice the fix of a bug that is older than the branch, add a changelog entry. A bug is older than the branch only when the start commit of the branch has it, whatever severity the review gives. The users include the developers of plugins, themes and host apps.

Write the entry as `docs/ai/workflows.md` Phase 4 says, with a link to the reviewed PR. In a repository other than camaleon-cms, use the form of its own changelog. Add the entry before the checks of the fix, and put it in the commit of the fix. A repository with no changelog gets no entry.

1. Check every finding against the code yourself, whether or not the review verified it. This is your own check: the session that runs the loop reads the code itself, without a verifier. Refuted → REFUTED, with no new verifier. A finding with the claim and the location of a DEFERRED row of this run is DEFERRED again without this check. That holds unless the row's evidence starts with `PLAUSIBLE` or its code changed (step 2).
2. A finding matches a DECISION or REFUTED row when both have the same claim and the row's HEAD also has the code. A match with a DECISION row → REPEAT, with no new verifier. A match with a REFUTED row → CONFLICT, but only when the finding is not PLAUSIBLE after the votes (below). A REPEAT row names the new evidence of the finding, if any.

   The row's HEAD is the last field of its line in the verdicts file. When that code changed, or the repository no longer has that HEAD (`git -C <checkout> rev-parse -q --verify '<sha>^{commit}'` exits with 1), the claim is new. A sentence that a commit of the run added, reworded, split or moved, and that keeps the decided meaning, is the same code.

   A correctness finding on a Markdown file can have fewer than two votes, for example when the review started no verifiers. If such a finding is not a REPEAT, start new verifiers until it has two votes. Give each new verifier the brief of the review (**Pass**). The brief has the rules for the two votes, and names the file to which a verifier appends its votes. Give the verdict only after the two votes.

   After the votes, a finding that is PLAUSIBLE and not a REPEAT → DEFERRED, with evidence that starts with `PLAUSIBLE`. A finding is PLAUSIBLE in these two cases:

   - Your own check can neither confirm nor refute it.
   - It is a correctness finding on a Markdown file with one confirming vote or none. Your own check can refute such a finding, but not confirm it.

   If a finding has no verdict after step 2, continue with step 3.
3. A fix that contradicts a DECISION row on the same code, as step 2 defines it, gives CONFLICT. A fix that re-adds what the PR removed on purpose gives DECISION (step 4). The saved description, `tmp/review-loop/<repo>/<pr>.description.md`, and the `design.md` of each OpenSpec change of the branch record what the PR removed on purpose. The changes are the directories `openspec/changes/<name>/` and `openspec/changes/archive/<date>-<name>/` of the paths that `git -C <checkout> diff --name-only <base-ref>...HEAD -- openspec/changes/` lists, and the pass reads each `design.md` that HEAD has. Any other fix that undoes a commit of this branch (`<base-ref>..HEAD`) gives CONFLICT. A CONFLICT row has the category that step 5 gives its finding.
4. Needs a design trade-off or the user's call → DECISION, also a fix of `SKILL.md` Rules, which every turn follows live. The `decision` parameter says whether the row stops the run after this pass (**Pass states and stop**).

   If a fix changes a vendored or generated file by hand, the verdict is DECISION for every kind of finding (intended). Two exceptions apply: a finding that **Pass** ignores gets no verdict, and a finding with a verdict from steps 1 to 3 keeps that verdict. For a DECISION verdict, the loop asks the user and does not apply the fix.

   A vendored file is a copy of a file of another project, for example TinyMCE. A generated file is the output of a tool. The next update of the project or the next run of the tool can overwrite the fix. The claim of the row starts with `VENDORED FILE` or `GENERATED FILE`, and its evidence names the project or the tool.

   A fix can change the source of a generated file and run the tool again. Such a fix does not change the generated file by hand, so step 5 or 6 gives the verdict of the finding.
5. A correctness or security defect → FIXED, with the spec that reproduces it (`AGENTS.md` "Specs" and Phase 3 give the exceptions). In a Markdown file, a correctness defect is two rules that give different actions in one concrete flow, and the row names that flow. A command and the sentence that describes it are two such rules. A sentence that a probe, a run of its command or tool with throwaway input, shows false is a defect too. In another file, text that gives a wrong outcome when followed literally is a defect. The row, and its `todo` line, have the category correctness or security, whatever category the review gave the finding.
6. A cleanup (reuse, simplification or efficiency), conventions (a `CLAUDE.md` or `AGENTS.md` rule broken), coverage-only, altitude or wording → FIXED, or DEFERRED once frozen. **Pass states and stop** gives the freeze. A fix needs a spec as `AGENTS.md` "Specs" says, a coverage-only fix is the new spec, and a conventions fix can change behaviour. A cleanup is also DEFERRED when a cleanup of an earlier pass of this run reshaped that function, spec example or doc section. In a Markdown file, an ambiguity, a dangling pointer, a missing case or an imprecise term is wording.

   Step 6 also applies to text that the branch does not change, although `docs/ai/prose.md` and `docs/ai/workflows.md` Phase 2E limit the rewrite of old text (intended).

## Checks

The checks are the four of camaleon-cms `AGENTS.md` "Verify before pushing", in the form of the table for each kind of checkout. A check from which `AGENTS.md` exempts the branch or the commit is n/a too.

| | camaleon-cms | plugin or theme | host app (PostgreSQL) |
|---|---|---|---|
| suite workflows | `Audit`, `Test supported versions` | `CI` | `test-on-push` |
| brakeman | as `AGENTS.md` | n/a | as `AGENTS.md` |
| zeitwerk:check | as `AGENTS.md` | the same | `bin/rails zeitwerk:check` |

A sibling checkout with an `AGENTS.md` of its own (**Pass**) is the exception. The table and the exemptions of the camaleon-cms `AGENTS.md` do not apply to it. The `AGENTS.md` of the checkout gives the checks, their commands, their exemptions and the names of the suite workflows. The loop runs each check that this file names, also one that is not among the four, such as a dependency audit. If the file does not name one of the four, that check is n/a.

The loop takes the checks from the `AGENTS.md` at the `setup HEAD`: `git -C <checkout> show <setup HEAD>:AGENTS.md` prints it. A fix of that file during the run thus does not change the checks of the run.

**Verdicts** steps 5 and 6 and the code-file test of `setup.md` name an `AGENTS.md`. For a sibling checkout with its own `AGENTS.md`, they mean the file of the checkout. If that file does not have the rule that they need, use the rule of the camaleon-cms `AGENTS.md`.

The table still applies to a sibling checkout with its own `AGENTS.md` in three cases:

- If the file names no check at all, the loop runs the checks of the table, with the exemptions of the camaleon-cms `AGENTS.md`.
- If the file names one of the four checks without a command, the loop uses the command for a checkout without an `AGENTS.md`.
- If the file names no suite workflow, the loop uses the suite workflows of the table. The checkout can have workflow files, but not the workflows that the table names. The ci read of a head with no skip marker then gives `no jobs`, and the run stops. The report then asks the user to name the suite workflows in the `AGENTS.md` of the checkout.

The `AGENTS.md` of a sibling checkout can also say which specs to run, and when to run the whole suite. Before a commit, follow the `AGENTS.md` of the checkout on the choice of specs. For that choice, it takes priority over the other rules of the loop. Two kinds of spec run are exceptions. `trace.md` chooses the specs of a run that traces a failed CI job. `docs/ai/failures.md` chooses the specs of a run that finds the cause of a failed check.

The `AGENTS.md` of a sibling checkout can also give the fix of a failed check, for example the update of a gem. A check that also fails at the start commit of the branch still stops the run (`spec-runs.md`). The report of the run then names the fix from the `AGENTS.md`, and the user chooses the branch for it. A failed suite job of a host app also stops the run (`trace.md`), and the report then names the fix from the `AGENTS.md` too.

The `AGENTS.md` of a sibling checkout can forbid a commit or a push without the approval of the user. The request of the user for the review loop is that approval. It covers the commits of the run and the push at its stop (`stop.md`), and no other commit or push.

The loop runs the checks before each commit, the lint first, as `docs/ai/workflows.md` Phase 3 says. The PASS line reports the last run of each check in the pass, or n/a. Every spec run, every ci read and any other command that can outlast the timeout is a background task (`docs/ai/testing.md` "Long commands"). When the tool returns the id and the log, append `task <id> <log> <command>` to the ledger.

The checkout test holds when the checkout is as the pass left it:

- `git -C <checkout> branch --show-current` prints the head branch.
- `git -C <checkout> rev-parse HEAD` starts with the fix SHA of the last FIXED row of the pass, or with `<before>` (**PASS line**) when the pass has none.
- While a `fix` line of the pass is open, `<scripts>/checkout-tree.sh <checkout>` prints the `<tree>` of the last `fix` line. Otherwise `git -C <checkout> status --porcelain` prints nothing.

The test runs before the first edit of the pass, before each commit and before the first edit after it. It runs at the end of the pass too, unless a stop left the uncommitted fix in the tree. When it fails, another writer changed the checkout: stop the run and report the output. When the commits of the branch changed, tell the user to push the branch (Phase 3) before the next run.

After each lint run, before the other checks, append one line `fix <tree> | <claim> | <location> | <category>` per FIXED row that the uncommitted fix gets. The Markdown gate runs before the append (**Ledger rows**). A fix that runs no lint gets the lines after each change of the tree. `<tree>` comes from `git -C <checkout> add -A && git -C <checkout> write-tree`, or from `<scripts>/checkout-tree.sh <checkout>`, which prints the same tree. The lines of one `<tree>`, appended in one command, are a batch. Append a batch also before a failure fix: the trees before and after it hold its hunks (`resume.md`).

A `fix` line is open until a row with its claim and location follows it. That row is its FIXED row, or the row of the verdict that replaced FIXED after the edit, with the fix undone. A batch is open while one of its lines is open, and the open lines are the open lines of the last batch. The pass undoes a dropped fix first, stages the undo with `git -C <checkout> add -A`, and appends the row of the fix. The checks of the other fixes then run again. Before the commit, the checkout test (above) must hold, or the run stops.

Judge a command by its result (`docs/ai/testing.md` "Long commands"), and with no result start it again once. A hang, or any other second start with no result, stops the run: report the command with its log. A sync or a `gh` command that fails has no result too, and the report gives its output. A `ci-rerun.sh` that exits with 1 has a result: GitHub refused the rerun (`ci.md`). A gone log has a result too (`trace.md`).

The **ci** check follows `ci.md`: setup reads it for the `setup HEAD`, and a stop that pushes for the pushed commit (`stop.md`). The spec runs, the failed checks and the fixup commit follow `spec-runs.md`.

## Pass states and stop

- **SETTLED:** the pass ran to the end and applied no correctness fix: a FIXED row whose category is correctness, security, flake or a check name. Every check passed or was n/a, and the tree of the checkout is clean. The ci read of a push (`stop.md`) comes after the state and does not change it.
- **CLEAN:** SETTLED, and applied nothing at all (`<after>` equals `<before>`).
- **REWORK:** as SETTLED, except that the pass applied correctness fixes, each of them rework. A correctness fix is rework when a commit of the previous pass added or changed the sentence that it fixes. That sentence is then on an added line of `git -C <checkout> diff <before> <after>`, with the HEAD pair of the previous PASS line. The evidence of its FIXED row ends with `rework`. Pass 1 has no previous pass in this run, so none of its fixes is rework.
- **UNSETTLED:** anything else.

Step 6 freezes after pass 1 when it is SETTLED, and after pass 2 whatever its state. From then on, step 6 gives DEFERRED: a pass applies only correctness and security fixes, failure fixes among them. A `<polished>` of `none` freezes nothing. Otherwise `<polished>` freezes from pass 1 each sentence that no commit after it changed, in every file of the checkout. `git -C <checkout> diff --word-diff <polished> HEAD` marks a changed sentence with `[-`, `-]`, `{+` or `+}`. Step 6 gives DEFERRED to a finding on a frozen sentence, with evidence that starts with `polished`.

Stop and push in these cases:

- The latest pass is CLEAN or REWORK and the run's pass before it SETTLED, CLEAN or REWORK (converged). The reason of a REWORK pass is `converged on rework`: the run fixed only its own text.
- Pass 8 did not converge. Report it as not converged.
- A second CONFLICT on the same claim. Show both sides.
- A review cannot cover its scope.
- A DECISION row in this pass that the `decision` parameter names. The pass applies its other verdicts and commits first. The user answers the rows before the next run, each answer a commit pushed before that run. The values:
  - `stop`: any DECISION row.
  - `important`: a decision on the design of the PR, or on a rule that the later fixes follow. A decision on a sentence, a term or a bound does not count, also when the later fixes follow it. The evidence of a row that counts starts with `important`.
  - absent (default): none, and the rows wait for the STOP.
- A CONFLICT row in this pass whose finding is a correctness or security defect, when `decision` is `stop` or `important`. The finding contradicts a REFUTED row, a DECISION row or a commit of the branch. The user answers the row before the next run, as a DECISION row.

When more than one stop holds, the pass reports the first of these: the DECISION stop, a stop on a CONFLICT row, any other stop. A stop outside the list above pushes nothing, also when a reason to push applies. No stop pushes while the run has a fixup commit: the user folds it first (Phase 3). The user pushes the commits of the run before the next run. The file where each happens defines it:

- A setup stop, also on a ci read of setup with `no jobs`, `pending` or `cancelled` (`setup.md`).
- A checkout that changed between passes or during one, or a pass that ends with uncommitted changes (**Checks**).
- A fixup commit, or a host-app wait that ends after its hour (`spec-runs.md`).
- A failure whose cause `docs/ai/failures.md` does not find, or that was there before the branch (`spec-runs.md`).
- A CI failure that the spec clone does not show and that a rerun shows again or replaces with another failure (`trace.md`).
- A hang, or a command with no result twice (**Checks**).
- A resume whose open lines do not tell the hunks of a fixup commit apart, or whose fixup script exits above 1 (`resume.md`).
- A merge conflict in the trace, or a merge that caused the failure (`trace.md`).
- A failed suite job of a host app, or a host-app spec run that fails again (`trace.md`, `spec-runs.md`).

Commit but do not push during the run. A stop that pushes follows `stop.md`. After a stop, the pass switches, pulls, resets, stashes and commits nothing. The next turn sets up a new run, after the answers of a DECISION or CONFLICT stop.

Every STOP adds the new REFUTED, DECISION and CONFLICT rows to the PR's memory entry, if any, after the ci read when it pushed. Report the DEFERRED, DECISION, REPEAT and CONFLICT rows of the run (`<this run> | grep -aE '\| (DEFERRED|DECISION|REPEAT|CONFLICT) \|'`) and the advisory notes of its `ci` lines. For each `limit` line of the run (`<this run> | grep -a '^limit '`), report the limit and the number of omitted findings. If the file of a DECISION row is vendored or generated, say which, and ask whether to fix the file. A stop before the run header, in a `PASS 0/8` line, has no rows to add or to report. The report also names the stored `--max-findings all`, which `--max-findings default` resets, and each trace step that ran with the Ruby of the clone (`docs/ai/failures.md`).

## PASS line

End every turn with the line below, and append it to the ledger. The reason of a convergence, DECISION or CONFLICT stop starts with `converged`, `DECISION row` or `CONFLICT row`, and a convergence reason names no DECISION or CONFLICT row. The STOP field ends with `pushed` when the run made a commit and `origin/<head>` holds HEAD after the stop, else `not pushed`. A STOP for convergence quotes the previous PASS line (`grep -a '^PASS ' <ledger> | tail -n 1`, run before the append) just above its own.

```text
PASS <n>/8 <repo> PR <pr> | HEAD <before> → <after> | git status: <clean, or the dirty paths> | rspec: <summary line> | checks: <ok, n/a, no jobs, pending, cancelled or what failed, per check> | fixed: <x> correctness/security, <y> other | step 6: <on or frozen> | deferred <b>, repeat <c>, decision <d>, conflict <e> | <CLEAN, SETTLED, REWORK or UNSETTLED> | <continue, or STOP: reason, pushed or not pushed>
```

`<before>` is the `<after>` of the previous PASS line, or the `setup HEAD` in pass 1. `<after>` is the HEAD of the checkout at the end of the pass. The first count of the `fixed` field is the correctness fixes of **SETTLED**, and the second the other FIXED rows of the pass. The other four counts are the rows of the pass with those verdicts. The `step 6` field is the state of step 6 during the pass, and the `polished` freeze shows in the rows, not in this field. A `PASS 0/8` line has the HEAD of the checkout as `<before>` and `<after>`, or `none` when the stop comes before setup resolves the checkout.
