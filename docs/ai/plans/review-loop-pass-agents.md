# Review loop: one sub-agent for each pass

Draft of 2026-11-29, in discussion. No part of this plan is done: the skill and the agent docs are as they were.

## Goal

Each pass of the review loop runs in a sub-agent that starts with an empty context. The session of the `/goal` only starts the sub-agents and reads their results.

The review loop reads the PR first and chooses three values:

- The model of the sub-agent.
- The reasoning effort of that model.
- The level of the `/code-review` command, which sets how wide the review is.

## Why

A pass finds few defects when its context holds the earlier passes of the run. The ledgers under `tmp/review-loop` hold 324 runs, and they show this difference:

| Review pass | Passes that found a correctness defect |
|---|---|
| Pass 2 of a run, after a pass 1 with no correctness fix | 8 of 129 (6%) |
| Pass 1 of the next run at the same level, after a run that converged | 43 of 93 (46%) |
| The same, when 100 lines or fewer changed between the two runs | 13 of 33 (39%) |
| Pass 1 of the first run of a PR | 21 of 54 (39%) |

Pass 2 of a run reviews the whole PR, as pass 1 of the next run does. Thus the scope of the review does not explain the difference.

A new session has the same model, the same settings, the same rule files and the same ledger rows. Only the conversation is different. Almost every run had its own session, so the ledgers cannot tell a new run from a new session. Test 7 below answers that question.

## Terms

- **Orchestrator:** the session where the user types the `/goal`.
- **Pass agent:** the sub-agent that runs one pass. It runs `/code-review`, gives each finding a verdict, and commits the fixes.
- **Review sub-agents:** the sub-agents that `/code-review` starts: the angle finders, the gap sweep finder and the verifiers.
- **Review level:** the argument of `/code-review`: `low`, `medium`, `high`, `xhigh` or `max`.
- **Reasoning effort:** the effort of the model of one agent: `low`, `medium`, `high`, `xhigh` or `max`. The `/effort` command sets it for a session. The app calls `xhigh` Extra. This is a different setting from the review level, with the same names.

## Design

### Who does what

| Agent | Work | Model | Reasoning effort |
|---|---|---|---|
| Orchestrator | Setup, triage, the ci reads, one pass agent in each turn, the PASS line, each stop that pushes | Fable 5.2: the user sets it | `high`: the user sets it |
| Pass agent | One whole pass: review, verdicts, fixes, checks, commits, PASS line | Opus 5.5 or Fable 5.2: the triage chooses | The triage chooses it |
| Review sub-agents | The candidates and the votes of `/code-review` | `CLAUDE_CODE_SUBAGENT_MODEL` (Sonnet 5.5) | The default of that model |

One turn of the orchestrator has these steps:

1. Read the last run header or PASS line of the ledger, as `SKILL.md` says today.
2. For a new run, do the setup and the triage, and write the brief of the pass agents.
3. Start one pass agent with the agent definition and the reasoning effort of the triage.
4. Wait for the notification that the pass agent stopped.
5. Run the checkout test, and read the last PASS line of the ledger.
6. Test the stop rule on the PASS lines of the run. Do the stop when the rule holds (see "Who does the stop").
7. End the turn with the PASS line.

The pass agent follows the copy of `procedure.md` from "Pass start". The ledger and the rule copies hold all the state of a run. Thus the pass agent needs no context of the orchestrator.

When the pass agent stops and the ledger has no new PASS line, the pass is a cut-off pass. The next turn starts a new pass agent, which finishes the pass as `resume.md` says.

### The sub-agents of a run

Claude Code keeps a record of each sub-agent. The numbers below come from the records of 32 sessions of the maintainer. They hold 502 sub-agents, and 448 of them are review sub-agents.

A run starts these sub-agents:

| Sub-agent | Agent type | Who starts it | What it does | Model |
|---|---|---|---|---|
| Pass agent | `review-pass-opus` or `review-pass-fable`, new in this plan | The orchestrator, one for each pass | Runs `/code-review`, gives the verdicts, makes and commits the fixes, writes the PASS line | Opus 5.5 or Fable 5.2 |
| Angle finder | `general-purpose` | `/code-review` | Reads the diff for one angle and writes its candidates to a file. It changes no file of the checkout. | Sonnet 5.5 |
| Gap sweep finder | `general-purpose` | `/code-review` | Looks for the defects that the angle finders did not find | Sonnet 5.5 |
| Verifier | `general-purpose` | `/code-review` | Tests one candidate against the code and gives its vote | Sonnet 5.5 |

An angle is one way to read the diff. The records show ten angles:

- Five angles look for defects: a scan of each line, removed behavior, a trace across files, pitfalls of the language, and wrappers.
- Five angles look at quality: reuse, simplification, efficiency, altitude and conventions.

A `max` review starts one finder for each of the ten angles. The docs do not give the number of finders for a lower review level.

Each review sub-agent in the records is a `general-purpose` agent. That agent type names no model, so it takes Sonnet from `CLAUDE_CODE_SUBAGENT_MODEL`. Test 1 confirms this without FORCE.

The gap sweep finder is a part of `/code-review`. It is not the deferred pass of this plan, which applies DEFERRED rows.

Today `/code-review` runs in the session, so the review sub-agents are one level below the session. In this plan the pass agent is one level below the orchestrator, and the review sub-agents are two levels below it. Claude Code permits three levels.

A spec run and a ci read are background tasks, not sub-agents.

Claude Code has two more built-in agents. A run starts neither of them:

| Agent | What it is | In the records | Model without FORCE |
|---|---|---|---|
| `Explore` | A search agent. It reads files and changes none. A session starts it for a wide search. | 1 of 502 sub-agents, and no review started it | Opus (docs) |
| `Plan` | An agent that designs the plan of a change. It changes no file. | 0 of 502 sub-agents | The model of its parent |

### The token use of the review sub-agents

Each review sub-agent reads the diff and the files by itself, because Claude Code has no cache for one file. Two steps can lower that cost. The second step waits for the numbers of the first.

Step 1 records the token use. Nobody measured where a review at the level `max` uses its tokens. The file reads can use the most tokens. The number of tool calls can use the most too, because each tool call sends the context of the sub-agent again.

- Claude Code keeps a transcript of each sub-agent. Each message there holds its input tokens, its cache tokens and its output tokens. Each tool call there has the name of its tool.
- A new script, `scripts/agent-usage.rb`, reads the transcripts of the sub-agents of one pass. For each sub-agent it prints one line: the description, the model, the tokens of each kind and the tool calls of each tool.
- The orchestrator runs the script after each pass, and appends its lines to the ledger as `usage` lines.

Step 2 saves the diff with function context. Today the loop saves a plain diff, and a finder reads the sections of the changed files in the checkout. With `git diff -W`, each hunk shows its whole function, so a finder needs fewer file reads.

- `-W` needs a diff driver for each language. The repository has no `.gitattributes` file. Without a driver, `-W` shows a whole class for one changed method.
- The loop names the drivers in a file of the skill, and gives that file to git: `git -c core.attributesFile=<file> diff -W`. Thus no file of the repository changes.
- The diff becomes longer, and each finder reads it one time. On twelve merged PRs it had up to 5 times as many lines with the drivers, and up to 10 times without them.
- Thus step 2 helps only when it removes more reads than it adds. The `usage` lines answer that question: compare the Read calls and the tokens of the finders on the same PR, with and without `-W`.

### The model of the orchestrator

The orchestrator always runs on Fable 5.2 with the reasoning effort `high` (the decision of the user). A session cannot change its own model or its own reasoning effort, so the user sets both: type `/model claude-fable-5-2` and `/effort high` before the `/goal`.

Setup tests the model of the session before the run header. The session reads its model ID in its own system prompt. The test accepts each ID that starts with `claude-fable-`, so a newer Fable model needs no change of the rule. For any other ID, the run stops in a `PASS 0/8` line that names the model of the session. The ledger gets no run header.

That stop meets the `/goal`, so the goal ends. The user types `/model claude-fable-5-2` and then the `/goal` again.

A session cannot read its own reasoning effort, so setup does not test it.

The reasoning effort `high` is enough, because the orchestrator only follows a procedure. The pass agent gives the verdicts and makes the fixes, with the reasoning effort that the triage chooses.

The model of the orchestrator does not change the model of a sub-agent. The pass agent takes its model from its agent definition, and the review sub-agents take Sonnet from `CLAUDE_CODE_SUBAGENT_MODEL`.

### Settings

- Remove `CLAUDE_CODE_SUBAGENT_MODEL_FORCE` from `~/.claude/settings.json`. While it is on, Claude Code ignores the `model` field of each agent definition. Each pass agent then runs on Sonnet.
- Keep `CLAUDE_CODE_SUBAGENT_MODEL`. Without FORCE, it is the default for an agent that names no model.
- Start a new session after the change. A session reads these variables only at its start.

The removal of FORCE has one more effect. The Claude Code docs say that `CLAUDE_CODE_SUBAGENT_MODEL` alone does not change the model of the built-in Explore and Plan agents. Without FORCE, a Plan agent runs on the model of its parent, and an Explore agent runs on Opus.

The plan leaves both built-in agents as they are (the decision of the user). No review started an Explore agent or a Plan agent in the records of "The sub-agents of a run". An agent file with the name `Explore` can change its model to Sonnet, but that file also replaces the prompt of the built-in agent. The plan adds such a file only when test 1 shows an Explore agent in a review.

### Agent definitions

The Agent tool of the desktop app takes no model. Thus an agent definition is the only way to choose the model of a pass agent.

The directory `.claude/agents/` of camaleon-cms gets one file for each model that the triage can choose:

- `review-pass-opus.md` with `model: claude-opus-5-5`.
- `review-pass-fable.md` with `model: claude-fable-5-2`.

The pass agent never runs on Sonnet (the decision of the user). Sonnet is the model of the review sub-agents.

Each definition has no `tools` field, so the pass agent gets all the tools, `Skill` and `Agent` too. The prompt of each definition is short: it tells the agent to read its brief.

The orchestrator passes the reasoning effort in the `effort` parameter of the Agent tool. The docs say that this parameter needs Claude Code 2.1.292. The Agent tool of the desktop app has the parameter.

### Triage

Setup runs a new script, `scripts/triage.sh`. The script prints facts and decides nothing:

- The changed lines of the code files, of the spec files, and of the Markdown and OpenSpec files.
- The number of changed files.
- The prefix of the branch.
- The changed files that are on a list of risk paths.
- The earlier runs of the ledger, with their levels and their results.

A table in `setup.md` maps the facts to the three values. Setup appends one `triage` line to the ledger, with the facts and the three values. Each pass of the run reads the values from that line, also after a resume.

A parameter of the user wins over the triage. The parameter `effort` gives the review level, as today. Two new parameters, `model` and `reasoning`, give the model and the reasoning effort of the pass agent. The `effort` parameter of the loop is not the `effort` parameter of the Agent tool. The orchestrator gives the value of `reasoning` to the Agent tool.

The risk of a PR chooses the model, and its size chooses the review level (the decision of the user). The pass agent gives the verdicts, and a wrong verdict costs the most in security work. A larger diff has more findings of the same kind, so it needs a wider review and not another model.

The models of the table are decided. Its reasoning efforts and its review levels are a draft: step 3 of part 2 can change them with the values of the ledgers.

| PR | Model of the pass agent | Reasoning effort | Review level |
|---|---|---|---|
| Only Markdown and OpenSpec files | Opus | `medium` | `medium` |
| Code, 100 changed lines or fewer, no risk path | Opus | `high` | `high` |
| Code, 101 to 1,000 changed lines, no risk path | Opus | `high` | `xhigh` |
| Code, more than 1,000 changed lines, no risk path | Fable | `high` | `xhigh` |
| A `security/` branch or a file on a risk path | Fable | `xhigh` | `max` as advice: the user chooses `max` or `xhigh` |

The last row gives an advice, not a value, and the size of the PR does not count there. The section "The `max` level" says how the user chooses.

Of the last 80 merged PRs, 11 had a `security/` branch, and 23 changed more than 100 lines of code. None changed more than 1,000 lines of code, so that row is for a large refactor.

### The risk paths

A risk path is a file whose change gives the PR Fable. Each repository has a list of its own, in a file of its own. The triage reads only the file of the repository of the PR, and no session loads the other files.

- In the skill, the files are `.claude/skills/review-loop/risk-paths/<repo>.txt`, with one pattern on each line. `scripts/triage.sh` reads the file of `<repo>`.
- A repository with no file has no risk path. There, only the `security/` prefix of the branch and the size of the PR can give Fable.
- "The upkeep of the lists" below says how a list stays correct.

The user decided that the drafts of the lists are right. The drafts are in `docs/ai/plans/review-loop-risk-paths/`, one file for each repository. Open only the file of the repository that you need:

| File | Repository | Patterns |
|---|---|---|
| `camaleon-cms.md` | Camaleon | 22: the content scan, the uploads, the sign-in, the users and roles |
| `cama_contact_form.md` | The contact form plugin | 7: the form of a visitor, the form settings |
| `camaleon_editor.md` | The editor plugin | 5: the script of the editor, the grid templates |
| `camaleon-cms-seo.md` | The SEO plugin | 2: the options and the meta tags |
| `camaleon-post-clone.md` | The post clone plugin | 3: the copy of a post, the settings, the hooks |
| `florsan.md` | A host app | 15: the configuration, the theme files that print the input of a visitor |
| `camaleon_website.md` | A private host app | 19: the store plugin, the other plugins, the themes, the configuration |

These are the members of the ecosystem that have a CI pipeline and that the loop reviews. Three plugins of another owner have a build workflow too. They have no list, because the loop reviews no PR there.

The Camaleon list comes from a test on the merged PRs. A first list held each path that the security documents name. It matched 57% of the PRs that are not on a `security/` branch, so it gave Fable to most PRs. The list of the draft keeps the 18 patterns that a `security/` PR changes at least two times as often as another PR. The user added four files. The whole list matches 29 of the newest 150 other PRs.

The lists of the members come from their code and from their security commits. A member has too few PRs for the same test.

One member, `camaleon_website`, is a private repository. Its list is in this repository with the other lists (the decision of the user). That file names paths only, and it shows no code.

#### The upkeep of the lists

A list is wrong when a pattern matches no file, or when a new file of a security mechanism is not on it. One rule and three checks keep a list correct.

The rule goes in `docs/ai/workflows.md`, Phase 2A. A PR that adds, renames or removes a file of a security mechanism changes the list of its repository. For Camaleon, that change is a commit of the same PR.

Check 1 finds a pattern that matches no file:

- A new script, `scripts/risk-paths-check.sh`, takes a repository and its checkout. It prints each pattern of the list that matches no file at HEAD.
- The triage runs the script at setup, for each repository.
- For Camaleon, a spec under `spec/skills/review_loop` runs the same test. Thus CI fails when a PR renames or removes a listed file and does not change the list.

Check 2 finds a new file of a `security/` PR:

- For a PR on a `security/` branch, the triage prints each code file that the PR adds and that no pattern matches.
- The pass agent gives each such file a verdict. A file of a security mechanism gets a fix: its path goes on the list. For any other file, the ledger records the reason, so a later pass does not raise it again.

Check 3 finds a list that the history no longer supports:

- A new script, `scripts/risk-paths-report.rb`, does the test that made the Camaleon list. It counts, for each file, the `security/` PRs and the other PRs that changed it.
- It prints each file that is not on the list and that a `security/` PR changes at least two times as often. It also prints each pattern that no `security/` PR of the newest 150 PRs changed.
- The user runs it before a release, and decides on each line. `docs/releasing.md` gets that step. This check is for Camaleon only, because a member has too few PRs.

The lists of the members are files of the skill, in Camaleon. Thus a PR of a member cannot change its own list. Check 1 or check 2 can find a change for the list of a member. The orchestrator then makes a task card for a PR of Camaleon. "A change that needs a PR of its own" gives the rules of that card.

### The `max` level

The triage does not start a `max` review by itself. One `max` pass costs 3 to 4 million sub-agent tokens and about 90 minutes. The triage can advise `max`, and the user chooses.

When the `/goal` gave no `effort` parameter and the triage advises `max`, the orchestrator asks the user at setup:

- The question shows the facts that caused the advice, and two answers: `max` and `xhigh`.
- The run waits for the answer. The first pass starts only after it.
- The `triage` line of the ledger records the advice and the answer.
- The orchestrator asks one time for each run. A resumed run reads the answer from the `triage` line.

The orchestrator asks with the question tool of the session. A sub-agent cannot ask the user, and the triage runs in the orchestrator, so the question is possible.

When the `/goal` gave an `effort` parameter, the orchestrator does not ask: the user chose the level already. The `triage` line records the advice, and the report of the STOP repeats it.

Thus a run that must not wait for the user gets an `effort` parameter in its `/goal`.

The user can also see the advice before a run starts. The script runs alone: `scripts/triage.sh <repo> <pr>` prints the three values and the advice.

#### The facts that cause the advice

A PR has a risk fact when it is on a `security/` branch or changes a file on a risk path. Three cases cause the advice of `max` (the decision of the user):

- At setup, the PR has a risk fact. The size of the PR does not count.
- At the end of a run, the run is quiet at the review level `xhigh` and the PR has a risk fact. The recommendation is then a run at `max`, and not the merge.
- At the end of a run at `xhigh`, the run fixed three or more correctness defects in code or in specs. The recommendation is then a run at `max`, and not one more run at `xhigh`.

A PR with only Markdown and OpenSpec files gets no advice of `max`. In the ledgers, most fixes of a `max` run are in Markdown files.

The ledgers show that `max` can be worth its cost:

| Review level | Runs | Runs with a correctness fix | Fixes in each run | Of them in code or specs |
|---|---|---|---|---|
| `max` | 43 | 36 | 14.8 | 2.1 |
| `xhigh` | 117 | 71 | 1.4 | 0.7 |

The size of the PR did not predict the result. A `max` run found defects in code on a PR of 22 changed lines and on a PR of 593. On three of four PRs, the last `xhigh` run before the `max` run was quiet. One of them was on a `security/` branch with 287 changed lines of code. Its `max` runs fixed 19 defects in code and specs.

The user chose the PRs of the `max` runs, so those PRs were the hard ones.

### What a pass agent does not have

- **The memory of the user.** A sub-agent loads `AGENTS.md`, but not `MEMORY.md`. The brief gives the path of the memory index, and the pass agent reads the entries that apply.
- **The system prompt of a session.** A sub-agent gets its own prompt and the details of the environment.
- **Questions to the user.** A sub-agent cannot ask the user. The loop asks nothing in a pass today: a stop reports the open rows.

### Stop rule

The stop rule and the scope rule do not change (the decision of the user). Passes 1 and 2 review the whole PR. Each later pass reviews only the commits of the pass before it. A correctness defect in a Markdown file counts as it does today. The limit of 8 passes stays.

Each pass of a run uses the review level of the run. A pass with a small scope does not get a lower level (the decision of the user).

With an empty context, pass 2 is a real second review of the whole PR. Thus a run can have one or two passes more than today.

### Who does the stop

The orchestrator does each stop that pushes (the decision of the user). The pass agent ends its pass with a PASS line and pushes nothing.

A stop that pushes nothing is only a PASS line, so the pass agent does it. Examples are a checkout that changed, a hang, and a failure with no cause found.

The orchestrator does these steps of a stop that pushes:

- The test of the stop rule on the PASS lines of the run.
- The start of the deferred pass and of the pass after it.
- The push.
- The bind of the PR to the PR monitor, or the wait for CI.
- The update of the PR description. The Markdown gate tests the new text.
- The new rows of the memory entry of the PR.
- The recommendation, or the briefs of the pending rows.
- The questions on the briefs, and the fixes of the answers.
- The report of the run.

The reasons:

- Only the orchestrator starts agents, so it decides the stop when a run converges and a deferred pass must start.
- The push, the ci read and the bind of the PR are one sequence. One owner keeps it whole when a pass agent stops early.
- The push and the edit of the PR description are hard to undo. The user watches the orchestrator, and its permission prompts reach the user.
- A sub-agent does not load `MEMORY.md`, and the orchestrator does.
- A stop has no review of code, so an empty context gives no gain there.

### Deferred findings: one deferred pass in each run

The ledgers hold 1,091 DEFERRED rows, about 3 in each run:

- 549 rows are step 6 findings that came after the freeze.
- 463 rows ask for a change of a sentence that an earlier run polished.
- 79 rows are findings that the check of the pass could not confirm.

A run that converges applies a part of its DEFERRED rows before the STOP push. This step is the deferred pass:

| DEFERRED row | What the deferred pass does |
|---|---|
| Conventions: the PR breaks a rule of `AGENTS.md` | Applies the fix. |
| Coverage only: the PR lacks a spec | Adds the spec. |
| Wording | Applies the fix. |
| Reuse, simplification or efficiency | Applies the fix when it keeps the behavior and changes only lines that the PR added. |
| A finding on a polished sentence | Leaves the row. Each reviewer prefers other words, so such changes never end. |
| Altitude, or another finding on the design | Leaves the row for the user. |
| A finding that the check could not confirm | Asks for one more verifier vote or one probe. A confirmed finding gets a correctness fix. |

The user decided each row of this table.

A polished sentence is a sentence that an earlier run polished and that no commit changed after that run. A finding there only asks for other words. In the ledgers, the runs with no correctness fix left 39 wording rows that were not on a polished sentence. The deferred pass now applies such rows.

The rules of the deferred pass:

- A run has one deferred pass, so the run ends.
- One pass agent runs the deferred pass, which is a pass of the run. Each fix is a commit with its checks, as any fix of a pass.
- The stop rule does not change. After a deferred pass with a commit, the run needs one more quiet pass, which reviews only the commits of the deferred pass.
- The report of the STOP lists the rows that the deferred pass left.

The deferred pass costs one or two passes with a small scope. In the ledgers, 167 DEFERRED rows got a fix at the same location in a later run.

### Two wording findings become correctness findings

Today `procedure.md` gives the category wording to four findings on a Markdown file: an ambiguity, a dangling pointer, a missing case and an imprecise term. Two of them move to the category correctness (the decision of the user):

- A dangling pointer: the text names a file, a section or a step that does not exist.
- A missing case: a rule gives no action for a case that can occur.

Each of the two is wrong for each reader, and it is not a choice of words. A pass then fixes such a finding also after the freeze of step 6. Such a fix also makes a run not quiet (see "The recommendation at the end of a run").

An ambiguity and an imprecise term stay wording. A false sentence, in a comment or in a document, is a correctness defect today, and that does not change.

### Spec runs: CI is the whole-suite check

The user decided: no session runs the whole suite on the developer machine to check a commit. CI runs the whole suite on each push.

Today `AGENTS.md` says: "When the adjacent set is more than half of the suite, run the whole suite instead". A branch with three such commits runs the suite three times, 5 to 8 minutes each time. CI then runs it again.

The new rule is for a commit whose adjacent specs are more than half of the suite. Such a commit runs the specs of its fix and the spec files of the branch.

The whole suite runs on the developer machine only in two cases:

- The user asks for it.
- A session reproduces a failed CI job (`docs/ai/failures.md`).

This rule is for each session, not only for the review loop. In the ledgers, only 4 of about 400 spec runs of the loop were the whole suite.

The effect: a failure outside the specs of a commit shows first in CI, about 18 minutes after the push. A push with a skip marker has no CI run. Thus it must hold no change of a code file, as `docs/ai/workflows.md` Phase 3 says today.

### CI: no pass waits, and the run ends at the push

A CI run of camaleon-cms takes 16 to 27 minutes. Today the loop waits for it two times: at the end of pass 1 and at the STOP.

The read at setup:

- The orchestrator starts the ci read of the `setup HEAD` as a background task, and no pass agent waits for it.
- When the read ends, the orchestrator appends the `ci` line to the ledger.
- The next pass agent traces a failed suite job first, as `trace.md` says.
- When the run converges before the read ends, the orchestrator waits for the read before the STOP.

The read at the STOP:

- After the push, the orchestrator binds the PR to the PR monitor of the desktop app.
- The orchestrator appends `ci <sha> watched` to the ledger, and the PASS line shows `ci watched`. The run ends there.
- The app wakes the session when a CI job of the PR fails. The session then traces the failed job.
- The setup of the next run reads the CI of its `setup HEAD` and traces a failed job, as today. Thus a failure that the session did not see is not lost.
- The text of the `/goal` accepts a STOP that pushed with ci `ok`, `n/a` or `watched`.
- When the monitor cannot watch the PR, the STOP waits for CI as today.

One case keeps the wait of today (the decision of the user). When a commit of the run left out its adjacent specs, CI is the only check of those specs. The STOP of such a run waits for CI and ends with ci `ok`, or with the failed job.

The wait decides who handles a failure. After a wait, a failed job does not meet the `/goal`. The goal then starts a new run, which traces and fixes the job. After `ci watched`, the goal ended already, and the user must type the `/goal` again.

The ledger marks such a commit: its spec run appends the line `adjacent left out <sha>`. The STOP and a resumed run read that line.

The ledgers give the size of this case. CI failed after 3 of 114 pushes of the loop that had a CI run. Only 4 of about 400 spec runs had an adjacent set of more than half of the suite.

### The recommendation at the end of a run

The orchestrator ends each stop that pushes with a recommendation: run the loop again, or merge the PR. The recommendation is an advice. The loop never merges a PR.

The orchestrator gives the recommendation only when the run has no pending row:

- A pending row waits for the user. It is a DECISION or CONFLICT row with no answer, or a design finding that the deferred pass left. A finding that the check could not confirm is pending too.
- A skipped row does not wait. It is a REFUTED row, a row on a polished sentence, or a row that the user answered with "leave it".
- With a pending row, the report of the STOP gives no recommendation. It gives a brief for each pending row (see "The briefs of the pending rows").

A quiet run is a run with no correctness fix, no security fix and no altitude fix (the decision of the user). An altitude finding says that a change is at the wrong level of the code. An example is a guard in one caller for a defect of the method that it calls.

A fix of wording, of conventions or of coverage does not count, and a cleanup does not count. The passes and the deferred pass apply those fixes, so they need no other run.

An altitude finding that a pass deferred is a design finding. The deferred pass leaves it for the user, so it is a pending row.

The rule (the decision of the user):

| The run | The recommendation |
|---|---|
| Quiet at `medium` | Run the loop again at `high`. |
| Quiet at `high`, and the PR changes a code file | Run the loop again at `xhigh`. |
| Quiet at `high`, on a PR with only Markdown and OpenSpec files, with no finding in each pass | Merge the PR. |
| Quiet at `high`, on such a PR, with a finding in a pass | Run the loop again at `high`. |
| Quiet at `xhigh`, and the PR has no risk fact | Merge the PR. |
| Quiet at `xhigh`, and the PR has a risk fact | Run the loop again at `max`. |
| Quiet at `max` | Merge the PR. |
| Not quiet at `xhigh`, with three or more correctness fixes in code or in specs | Run the loop again at `max`. |
| Not quiet, in any other case | Run the loop again at the same review level. |

A PR with only Markdown and OpenSpec files has `high` as its last review level (the decision of the user). Its run at `high` gives the merge only when no pass of the run has a finding. No pass applies a fix of any kind, and no pass leaves a DEFERRED row. A REFUTED row does not count, because that finding was false. A row on a polished sentence does not count.

"The facts that cause the advice" defines a risk fact. A recommendation of `max` is an advice, as each recommendation is: the user types the `/goal` of that run.

The recommendation to merge has two more conditions:

- The deferred pass left only rows on polished sentences.
- The ci check is `ok`. With ci `watched`, the recommendation is to merge after CI passes.

The orchestrator writes the recommendation in two places:

- The report of the STOP gives the recommendation and its reason. For another run, it also gives the `/goal` line with the next review level in its `effort` parameter. A skill cannot start a goal, so the user types that line.
- The ledger gets a `recommend` line. The next run then shows if the recommendation was right.

The triage chooses the review level only when the `/goal` gives no `effort` parameter. Thus the triage chooses the level of the first run, and the recommendation chooses the level of each later run.

The ledgers support the rule. The table shows the run after a quiet run that converged:

| The quiet run | The next run | Found a correctness defect | Found one in code or a spec |
|---|---|---|---|
| `medium` | `high` | 7 of 22 | 3 of 22 |
| `high` | `xhigh` | 11 of 22 | 10 of 22 |
| `xhigh` or `max` | Any level | 11 of 24 | 5 of 24 |

Thus the recommendation to merge accepts a risk. After a quiet run at `xhigh` or `max`, about 1 of 5 later runs still found a defect in code or a spec.

### The briefs of the pending rows

When a run has a pending row, the orchestrator writes a brief for each pending row at the stop (the decision of the user). A brief explains one row, gives the options and recommends one of them. In the ledgers, 133 of 329 runs have a pending row, and most of them have one.

The orchestrator writes the briefs itself, with no sub-agent. The reasons:

- The user asks about a brief and gives the answers in the session of the orchestrator. Thus the orchestrator needs the code of each row in its context.
- The orchestrator runs on Fable with the reasoning effort `high`.
- The orchestrator reads the rows of the whole run and the text at HEAD, and it has the memory of the user.
- The run is over at the stop. A later run reviews in pass agents with an empty context, so the larger context of the orchestrator changes no review.

A brief has these parts:

- The question, in one sentence.
- The text at HEAD.
- The reason why the loop did not decide. For a CONFLICT row, the brief gives both sides.
- Two to four options. Each option gives its gain and its cost.
- The recommendation and its reason.

The orchestrator puts the briefs in the report of the STOP, and in a file next to the ledger. A session wrote such briefs for one earlier PR, when the user asked for them. This plan takes their format.

#### When a brief recommends to leave the code as it is

"Leave it" is an option as any other option. A brief recommends it only when the change costs more than it gives, and the brief names that cost.

These reasons count:

- The change breaks a contract that a plugin or a theme uses.
- The change guards against an action that a trusted role is permitted to do.
- The change adds more risk than the defect has.

These reasons do not count: the effort of the fix, the number of passes, and the end of the run.

For a correctness or security defect that the check confirmed, "leave it" needs one of two reasons. The defect gives no wrong outcome, or the fix does more harm than the defect.

When two options are equal, the brief says so and recommends none.

A brief that recommends "leave it" also names the place of its record in the repository: a comment, a requirement or an upgrade note. A later run then finds the decision there and does not raise the finding again.

#### A finding against the design of the PR

The design of the PR is no reason to leave the code as it is. A finding can show a better design. The brief of such a row compares the two designs:

- It gives the design of the PR and its reason, from the PR description and the `design.md` of the OpenSpec change.
- It gives the design that the finding proposes.
- It compares the cases that each design handles, the defects that each design leaves, and the cost of the change in code, specs and documents.
- It recommends the better design. When that is the design of the finding, the brief says that the change alters the design of the PR. It also says if the change fits this PR or needs a PR of its own.

The loop does not change the design by itself: a pass gives such a finding a DECISION verdict, as today. Such a row is `important`, so its brief comes first.

#### Order

- The briefs of the `important` rows come first.
- Rows that ask the same question share one brief.
- Each pending row gets a brief with all its parts. A run has no limit of briefs (the decision of the user).

In the ledgers, 109 of 135 runs with a pending row have five rows or fewer. Only 15 runs, of three PRs, have more than ten.

#### The answers of the user

The orchestrator asks the user about each brief, and it applies the answers in the same run (the decision of the user). The steps:

1. The run reaches its stop with a pending row. The orchestrator pushes the commits of the run first. Thus CI starts, and the PR shows the fixes while the user decides.
2. The orchestrator gives the briefs, and asks one question for each brief. The options of the brief are the answers, with the recommended option first. Each question also has the answer "decide later", and the user can type another answer.
3. For each answer, the orchestrator makes the change, runs the checks and commits, as for any fix of a pass. For the answer "leave it", it commits the record of the decision.
4. One pass agent reviews the commits of the answers. The stop rule then decides if the run needs more passes.
5. The orchestrator pushes again. When no row is pending now, it gives the recommendation.

The orchestrator applies the answers itself. It wrote the brief, so the code is in its context. It also has the answer of the user with each detail that the user added. A sub-agent gets only a written copy of that answer.

The orchestrator does not review its own fixes. A pass agent with an empty context reviews them, as it reviews each other fix.

These rules apply:

- A row with the answer "decide later" stays pending. When each row stays pending, the run ends as today.
- A question waits for the user. Thus a run with a pending row waits at its questions.
- An applied answer is a fix. A correctness, security or altitude fix makes the run not quiet. Thus a large answer gives the recommendation of a run that is not quiet.
- The passes after the answers count for the limit of 8 passes.
- A run with answers has two CI runs.

Today the `decision` parameter says which row stops the run. In this plan it says when the orchestrator asks:

| Value | The orchestrator asks |
|---|---|
| `stop` | After the pass that gave a DECISION or CONFLICT row |
| `important` | After the pass, for a row that counts as `important` today. At the stop, for each other row. |
| absent | At the stop |

#### A change that needs a PR of its own

A brief can have the option that the change gets a PR of its own. The question then has that answer. For that answer, the orchestrator makes a task card with the tool of the desktop app:

- The user starts the task with a click on the card. Nothing starts before that click.
- The card holds the brief of the task: the finding, the design that the user chose, the files, and the result that ends the task. The new session starts with an empty context, so the card must hold all of it.
- The card has these defaults (the decision of the user): no worktree, the model Opus 5.5 and the reasoning effort `high`. The app permits a model and a reasoning effort that are not above those of the orchestrator.
- The row is then decided for this PR, and it is no pending row. The ledger records the answer at once.

A task card does not keep the run open. The run ends with its PASS line, and the card waits for the click of the user.

With no worktree, the new session works in the checkout of the loop, and it makes its branch from `master` there. That changes the branch of the checkout, and the checkout test of a run then fails. Two rules prevent that:

- The orchestrator makes the cards as the last step of the stop, after the last push and the ci read. Thus no card of the run shows while the run is active. The ledger then records the name of each task.
- The brief of the card starts with a test. The task reads the last PASS line of the ledger of the PR. When that line ends with `continue`, a run is active: the task stops and tells the user.

## Tests before a rule changes

Do the tests in this order, in a new session, after the change of the settings. When a test fails, stop and report: the plan then changes.

The transcript of a sub-agent records its model and its reasoning effort in each message. The file is `~/.claude/projects/<project>/<session>/subagents/agent-<id>.jsonl`. This command counts the models: `grep -o '"model":"[^"]*"' <file> | sort | uniq -c`. The same command with `"effort"` counts the reasoning efforts.

| # | Question | How | The test passes when |
|---|---|---|---|
| 1 | Do the review sub-agents stay on Sonnet without FORCE? | Run `/code-review low` and `/code-review high` on a small diff in the session. | Each sub-agent transcript shows `claude-sonnet-5-5`, also for an Explore agent. |
| 2 | Can a sub-agent run `/code-review`? | Start a `general-purpose` agent that runs `/code-review low` with the Skill tool. | The review returns its result, and finder transcripts exist. |
| 3 | Does a pass agent run on the model of its definition? | Start a `review-pass-opus` agent with the task of test 2. | The pass agent shows Opus, and its finders show Sonnet. |
| 4 | Does the `effort` parameter of the Agent tool apply? | Start the agent of test 3 with `effort: xhigh`. | The transcript of the pass agent shows `xhigh`. |
| 5 | Can a pass agent wait for a spec run? | The agent starts one spec file as a background task and waits for the result. | The agent reports the summary line of the spec run. |
| 6 | Do the permission prompts reach the user? | The agent runs a command that needs an approval. | The user sees the prompt and can answer it. |
| 7 | Does an empty context find more? | After a run converges, run one whole-PR pass in a pass agent, at the same HEAD and review level. Repeat on five PRs or more. | The rate is near 40%, not near 6%. |

| 8 | Does the PR monitor report a failed CI job? | Bind a scratch PR of camaleon-cms and one of a plugin repository, each with one spec that fails. | The session gets the event of the failed job, for both repositories. |

| 9 | Does a question of the orchestrator wait for the answer in a turn of a `/goal`? | In a turn of a `/goal`, ask one question with two answers. | The turn continues with the answer of the user. |
| 10 | Can the orchestrator make task cards in a turn of a `/goal`? | Make four cards in one turn, each with no worktree, Opus 5.5 and the reasoning effort `high`. | Four cards show. A task that starts from a card has that checkout, that model and that reasoning effort. |

Tests 1 to 6 cost little: each uses a small diff. Test 7 costs one pass for each PR. Test 8 costs two CI runs. Tests 9 and 10 cost little.

Test 1 fails when a review sub-agent names its own model and that model is not Sonnet. The plan then keeps FORCE, and the pass runs as a skill in a sub-agent with `model: inherit`. The docs say that such a skill runs on the model of its parent, also under FORCE. The loop then cannot choose the model of the pass agent: the user chooses it with `/model` before the `/goal`.

## Changes

The changes are six parts, in this order, in two PRs of camaleon-cms (the decision of the user). Part 1 is a PR of its own. Parts 2 to 6 share one PR.

### Part 1: the spec-run rule

This part needs no test of this plan, and it changes only Markdown files:

1. Change `AGENTS.md`, "Verify before pushing": remove the whole-suite case of the adjacent set, and give the new rule.
2. Change `docs/ai/testing.md`, "Which specs to run", and `spec-runs.md` of the skill in the same way.

### Part 2: the pass agents and the triage

This part starts after tests 1 to 6 pass:

1. Make the branch `feature/review-loop-pass-agents` from `master`.
2. Add the agent definitions under `.claude/agents/`.
3. Add `scripts/triage.sh`, the table in `setup.md` and the risk-path files of the skill, from the drafts. Take the values of the table from the 324 runs of the ledgers.
4. Add the upkeep of the risk paths: `scripts/risk-paths-check.sh` with its spec, `scripts/risk-paths-report.rb`, the rule in `docs/ai/workflows.md` and the step in `docs/releasing.md`.
5. Change `SKILL.md`: the parameters `model` and `reasoning`, the turn of the orchestrator, and the model test of setup.
6. Change `procedure.md` and `stop.md`: the pass agent runs the pass, and the orchestrator does each stop that pushes. The brief of the pass agent names the ledger, the rule copies and the memory index.
7. Change `resume.md`: a pass agent that stops without a PASS line leaves a cut-off pass.
8. Change the ledger scripts, so that `run-state.sh` prints the `triage` line.
9. Add `scripts/agent-usage.rb` and the `usage` lines of the ledger.
10. Run the checks of `AGENTS.md`, "Verify before pushing".
11. Run the new loop on one small PR, and compare its ledger with a ledger of the old loop.

### Part 3: the CI reads

This part starts after part 2 and after test 8 passes:

1. Change `setup.md` and `ci.md`: the orchestrator owns the ci read, and `watched` is a value of the `ci` line.
2. Change `stop.md`: the bind of the PR and the `watched` line. The STOP waits as today when the monitor cannot watch, or when the run has an `adjacent left out` line.
3. Change `spec-runs.md`: a spec run that leaves out the adjacent specs appends the `adjacent left out` line.
4. Change `SKILL.md`: the text of the `/goal` accepts ci `watched`.
5. Change `procedure.md`: the values of the checks field of the PASS line.

### Part 4: the deferred pass

This part starts after part 2:

1. Change `procedure.md`: the deferred pass after a run converges, its table, and its place in the stop rule.
2. Change the report of the STOP: it lists the rows that the deferred pass left.
3. Add the deferred pass to the ledger scripts, so that a resumed run does no second deferred pass.
4. Change `procedure.md`, Verdicts steps 5 and 6: a dangling pointer and a missing case are correctness defects.

### Part 5: the diff with function context

This part starts after the `usage` lines of three runs of the new loop show how a finder uses its tokens. The new loop can review the PR of these parts itself, from the branch of that PR:

1. Review one PR two times at the same review level, with the plain diff and with the `-W` diff, and compare the `usage` lines.
2. When `-W` uses fewer tokens, add the file of the diff drivers to the skill, and change the diff command and the brief in `procedure.md`.
3. When it does not, record the numbers in this plan and stop this part.

### Part 6: the recommendation, the briefs and the answers

This part starts after parts 3 and 4, and after tests 9 and 10 pass:

1. Change `stop.md`: the recommendation, its conditions and the `/goal` line of another run.
2. Change the report of the STOP in `procedure.md`: it gives the recommendation, or the pending rows.
3. Add the `recommend` line to the ledger scripts.
4. Change `stop.md`: the briefs of the pending rows, with their parts, their rules and their order.
5. Change `stop.md` and `procedure.md`: the questions, the fixes of the answers, the pass that reviews them and the task card.
6. Change `SKILL.md`: the `decision` parameter says when the orchestrator asks.

The specs under `spec/skills/review_loop` test the scripts of the skill. A part that changes a script changes its specs too.

## Not in this plan

- **Haiku for simple commands.** The start of a sub-agent costs more tokens than a direct pull, push or file read.
- **Shared file reads.** Claude Code has no cache for one file. Only a fork reads the cache of its parent, and a fork gets the whole conversation.
- **A project skill that replaces `/code-review`.** It gives control of the finder model, but the project must then maintain the review recipe.
- **A change of the model of the orchestrator by the loop.** Only the user can type `/model` and `/effort`.

## Decisions

No decision is open.

Decided on 2026-11-30:

- Each pass of a run uses the review level of the run. A pass with a small scope does not get a lower level.
- The agent definitions are files of the repository, in `.claude/agents/`.
- The loop has one mode. No parameter keeps the old mode, where a pass runs in the session.
- Part 1 of the changes is a PR of its own, and parts 2 to 6 share one PR.
- The deferred pass applies a finding of reuse, simplification or efficiency, with the condition of its table.
- After a run that is not quiet, the recommendation is one more run at the same review level.
- A PR with only Markdown and OpenSpec files has `high` as its last review level. It gets the merge after a run at `high` with no finding in each pass.

Decided on 2026-11-29:

- The risk of a PR chooses the model of the pass agent. A PR gets Fable for a `security/` branch, a risk path, or more than 1,000 changed lines of code. Each other PR gets Opus.
- Each repository has its own file of risk paths, and the triage reads only the file of the repository of the PR. The Camaleon list has 22 patterns.
- The drafts of the risk paths are right. One rule and three checks keep the lists correct.
- The stop rule and the scope rule stay as they are.
- No session runs the whole suite on the developer machine to check a commit. CI is the whole-suite check.
- A run applies a part of its DEFERRED rows in one deferred pass. That pass applies each finding of wording, conventions and coverage, except on a polished sentence.
- A dangling pointer and a missing case are correctness defects, not wording.
- The orchestrator ends a run with a recommendation, only when no row is pending. A quiet run has no correctness fix, no security fix and no altitude fix. A quiet run at `medium` or `high` gives another run at the next review level. A quiet run at `xhigh` gives the merge when the PR has no risk fact, and a quiet run at `max` gives the merge.
- The recommendation is the merge only when the deferred pass left nothing but rows on polished sentences.
- The orchestrator writes a brief for each pending row at the stop, with options and a recommendation. No sub-agent writes the briefs.
- A brief recommends "leave it" only when the change costs more than it gives. The design of the PR is no reason by itself: the brief compares the two designs.
- The orchestrator asks the user about each brief and applies the answers in the same run. A pass agent with an empty context reviews those fixes.
- For a change that needs a PR of its own, the orchestrator makes a task card: no worktree, Opus 5.5 and the reasoning effort `high`.
- No pass waits for CI, and the run ends at the push when the PR monitor watches CI.
- The STOP waits for CI, as today, when a commit of the run left out its adjacent specs.
- The orchestrator runs on Fable 5.2 with the reasoning effort `high`. The user sets both. Setup stops the run when the model of the session is not a Fable model.
- The orchestrator does each stop that pushes. The pass agent pushes nothing.

- The pass agent runs on Opus 5.5 or Fable 5.2, and the review sub-agents run on Sonnet 5.5.
- The triage advises `max` and does not start it. The orchestrator asks the user with a question, not with a stop.
- A risk fact causes the advice of `max` at any size of the PR. A quiet run at `xhigh` on such a PR gives a run at `max`. A run at `xhigh` with three or more correctness fixes in code or in specs gives one too.
- The loop uses no Haiku agent.

## How to go back

Put `CLAUDE_CODE_SUBAGENT_MODEL_FORCE` back in `~/.claude/settings.json`, and revert the PR.

## Sources

- Sub-agents, models and nesting: `https://code.claude.com/docs/en/sub-agents.md`
- Model and effort settings: `https://code.claude.com/docs/en/model-config.md`
- The cache of sub-agents: `https://code.claude.com/docs/en/prompt-caching.md`
- The local `/code-review`: `https://code.claude.com/docs/en/code-review-local.md`
