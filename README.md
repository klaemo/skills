# Skills

My collection of agent skills.

Skills live in the `skills/` directory.

## Contents

| Skill | Description |
| --- | --- |
| [impossible-states](skills/impossible-states/SKILL.md) | Simplify a codebase by making invalid states unrepresentable, carrying parsed types through every consumer, and removing redundant defenses. |
| [remove-low-value-tests](skills/remove-low-value-tests/SKILL.md) | Remove unjustified tests, preserve behavioral coverage, and simplify obsolete production seams. |
| [slop-audit](skills/slop-audit/SKILL.md) | Run a read-only whole-codebase slop audit using exhaustive file readers, cross-cutting sweeps, adversarial defenders, and line-level deduplication. |
| [lgtm](skills/lgtm/SKILL.md) | Land a PR, an ordered list of PRs, or a stack, babysit checks, follow a documented deployment, and stop their dev servers. |
| [lfg](skills/lfg/SKILL.md) | Take a request to an open PR with a peer review ledger and proof, delegating parts when the work spans several tickets. |
| [orchestrate-lfg](skills/orchestrate-lfg/SKILL.md) | Orchestrate implementation in top-level T3 Code threads on Claude Opus 5.6 (medium effort) kicked off with `/lfg`, without editing code yourself. |
| [peer-review](skills/peer-review/SKILL.md) | Run one read-only cross-lab code review pass (GPT-6.1 Sol / GPT-6.3 Astra by complexity, or Gemini Neon from GPT), check every finding, and report a ledger. |
| [proof](skills/proof/SKILL.md) | Capture evidence that a change works: labelled before/after captures, a screen recording, or command output, attached to the PR. |
| [council](skills/council/SKILL.md) | Ask three models from three providers to weigh in on code, design, architecture, or UI, each with a score out of 10. |
| [api-design](skills/api-design/SKILL.md) | Design or audit an API, module boundary, or codebase structure using six lenses and real call-site ergonomics. |
| [simplify](skills/simplify/SKILL.md) | Simplify code by deleting unnecessary concepts, state, indirection, and work while preserving real features and public contracts. |

## impossible-states

Simplify a codebase by making invalid states unrepresentable, carrying parsed types through every consumer, and removing redundant defenses.

```sh
npx skills add https://github.com/klaemo/skills --skill impossible-states
```

This skill runs only when you explicitly invoke it:

- Claude Code: `/impossible-states`
- Codex: `$impossible-states`

By default, the skill covers the full repository and implements the simplifications it finds, then reports the results. Ask for **audit only** to receive findings and proposals without code changes.

Add a scope after the skill name to focus on changes on the current branch, uncommitted changes, or a particular directory. You can combine scope with audit only:

```text
/impossible-states audit only
/impossible-states only the changes on this branch compared with main
/impossible-states audit only, uncommitted changes
/impossible-states only src/billing
```

In Codex, use `$impossible-states` with the same instructions.

> [!TIP]
> After running the skill, ask your agent to update your project's coding and testing guides based on what the skill discovered.

## remove-low-value-tests

Remove unjustified tests, preserve behavioral coverage, and simplify production seams made obsolete by the cleanup.

```sh
npx skills add https://github.com/klaemo/skills --skill remove-low-value-tests
```

Invoke explicitly with `/remove-low-value-tests` in Claude Code or `$remove-low-value-tests` in Codex.

By default, it sweeps the full repository, removes or consolidates unjustified tests, rewrites brittle assertions, inspects production seams for justified simplification, and reports testing-guidance proposals from concrete findings. It reads applicable repository instructions and style guides, preserves distinct behavioral coverage, and reports a removal ledger and validation results. No deletion quota applies. Guide updates, commits, and PR publication require a request.

Use **audit only** for findings without file edits, **tests only** to restrict edits to tests and their support files, or name a directory or change scope. These options can be combined:

```text
/remove-low-value-tests audit only
/remove-low-value-tests only src/billing
/remove-low-value-tests tests only, changes on this branch compared with main
/remove-low-value-tests audit only, uncommitted changes
```

In Codex, use `$remove-low-value-tests` with the same instructions. Related code may be read to understand contracts, while edits stay within the requested scope.

> [!TIP]
> After running the skill, ask your agent to update your project's coding and testing guides based on what the skill discovered.

## lgtm

Land a PR, an ordered list of PRs, or a stack: rebase, validate, babysit checks, merge bound to the verified head commit, follow a documented deployment to production when asked, and stop the landed worktrees' dev servers.

```sh
npx skills add https://github.com/klaemo/skills --skill lgtm
```

Invoke explicitly with `/lgtm` in Claude Code or `$lgtm` in Codex. Invocation authorizes rebasing, pushing the PR branches, fixing failures within the PRs' scope, and merging once repository requirements pass. Branch protection and merge queues are always respected.

It discovers checks, the merge method, stack tooling, deployment, and server rules from the repository's own instructions. Without stack tooling, it follows PR base branches and lands unmerged ancestors bottom first. Name the PRs, an order, or a thread to notify:

```text
/lgtm
/lgtm #392
/lgtm merge #392 and then #396
/lgtm #392, follow the deployment to production, then tell the release thread
```

## lfg

Take a request to an open PR: restate the intent, implement the smallest change on a feature branch, run the checks, review it with [peer-review](#peer-review), prove it with [proof](#proof), and open the PR with the proof and the review ledger in its body.

```sh
npx skills add https://github.com/klaemo/skills --skill lfg
```

It calls `peer-review` and `proof`, so install those as well.

Invoke explicitly with `/lfg` in Claude Code or `$lfg` in Codex. It never merges; run [lgtm](#lgtm) to land the PR.

When the work spans several tickets, or you ask it to delegate, the agent becomes the lead: each part goes to an implementer in its own checkout, gets its own review and proof, and dependent parts are stacked. The lead finishes by checking the combined result against the original request.

```text
/lfg add a confirmation dialog to the archive action
/lfg tickets ENG-12, ENG-13 and ENG-14, delegate each
```

## orchestrate-lfg

Orchestrate implementation without editing code yourself: split work into parallel or stacked items, launch a top-level T3 Code thread per item on Claude Opus 5.6 at medium reasoning effort (unless another model or effort is specified) kicked off with `/lfg`, verify each PR's checks, peer review, and proof, and verify the integrated result across the stack or repos.

```sh
npx skills add https://github.com/klaemo/skills --skill orchestrate-lfg
```

Implementation threads invoke [lfg](#lfg) (which calls [peer-review](#peer-review) and [proof](#proof)), so install those as well.

Triggers when you ask to orchestrate or coordinate implementation, or invoke explicitly with `/orchestrate-lfg` in Claude Code or `$orchestrate-lfg` in Codex. It never merges or deploys; run [lgtm](#lgtm) to land the PRs.

```text
orchestrate the implementation of the prototype
orchestrate the implementation using opus 5.6 low reasoning
/orchestrate-lfg split #416, #418, and #422 into stacked PRs
```

## peer-review

Run exactly one read-only cross-lab code review pass at high reasoning effort: GPT-6.1 Sol for standard everyday reviews, GPT-6.3 Astra for deep reviews (complex business logic, authorization, concurrency, database transactions, or architectural changes), or the latest Gemini Neon when the calling agent is already on an OpenAI/GPT model. The calling agent checks every finding itself, fixes or declines it with evidence (keeping fixes minimal and avoiding low-value permanent tests), runs the full checks once after the fixes, and reports a ledger. Fixes are committed and pushed when the branch already has an open PR (otherwise left uncommitted), and are not re-reviewed.

```sh
npx skills add https://github.com/klaemo/skills --skill peer-review
```

Invoke with `/peer-review` in Claude Code or `$peer-review` in Codex, or ask for a peer review; other skills such as [lfg](#lfg) call it too. When the repository has its own code-review skill, the reviewer follows it. Name another model or effort to override the default:

```text
/peer-review
/peer-review the changes on this branch compared with main, at max effort
```

The reviewer is started in T3 Code through its delegation tools, elsewhere through the harness's subagent tools. When the reviewer model cannot be reached, the skill reports that instead of using another model.

## proof

Capture proof that a change works: a labelled before/after collage per changed surface for static UI, a screen recording for motion or multi-step flows, and a reproduction or command output for other behavior. Every state the diff touches, such as a tooltip, a confirmation dialog, dark mode, or mobile width, gets its own capture.

```sh
npx skills add https://github.com/klaemo/skills --skill proof
```

Invoke with `/proof` in Claude Code or `$proof` in Codex, or ask for proof; agents also reach for it before reporting a UI or behavior change done. It drives the app with the project's verification skill or documented method when one exists, otherwise with a browser automation tool. The proof is shown in the conversation and attached to the PR body when a PR exists (GitHub attachments need `gh` 2.99 or later). Evidence files stay outside the repository.

## council

Convene three models, by default GPT-6.3 Astra and the latest Gemini Neon and Claude Fable at high reasoning effort, to weigh in read-only and in parallel on a code review or a design, architecture, or UI question. Each member returns findings and a score out of 10. The agent checks findings as they arrive and summarizes agreements, disagreements, and next steps, keeping scope to the request.

```sh
npx skills add https://github.com/klaemo/skills --skill council
```

Invoke with `/council` in Claude Code or `$council` in Codex, or ask for a council. Name members to replace the defaults. A fresh round after fixes runs only when you ask for one or ask to raise the score. Results go in a table in the PR body when the work has a PR, otherwise in the reply.

```text
/council review this branch
/council should the sync queue live in the worker or the database?
/council with Claude Opus and Gemini Neon, get the score to 9
```

## api-design

Design or audit an API, module boundary, or codebase structure using six overlapping lenses (single source of truth, functional core / imperative shell, making illegal states unrepresentable, declarative replace over incremental mutation, orthogonality, and encapsulation) and real call-site ergonomics. Adapted from Kit Langton's `api-design` skill.

```sh
npx skills add https://github.com/klaemo/skills --skill api-design
```

Invoke with `/api-design` in Claude Code or `$api-design` in Codex, or ask to design an API/module boundary or audit codebase structure. Design sessions settle real call sites before implementing anything; codebase audits stay read-only by default and require disproof before reporting findings.

```text
/api-design design the webhook delivery API
/api-design audit src/billing
```

## simplify

Simplify code by deleting unnecessary concepts, state, indirection, and work while preserving real features, public interfaces, error behavior, and lifecycle guarantees. Runs directly in-context across six lenses — including an inversion lens (*"how do we delete 40–50% of this while keeping the exact same behavior?"*) — without multi-agent overhead on normal scopes. Adapted from Kit Langton's `simplify` skill.

```sh
npx skills add https://github.com/klaemo/skills --skill simplify
```

Invoke with `/simplify` in Claude Code or `$simplify` in Codex, or ask to simplify code, a PR, or a subsystem. Note that installing this skill in Claude Code overrides the bundled `/simplify` skill.

```text
/simplify
/simplify src/sync
/simplify the changes on this branch compared with main
```

## slop-audit

Run a read-only whole-codebase slop audit using exhaustive file readers, cross-cutting sweeps, adversarial defenders, and line-level deduplication.

```sh
npx skills add https://github.com/klaemo/skills --skill slop-audit
```

This skill runs only when you explicitly invoke it:

- Claude Code: `/slop-audit`
- Codex: `$slop-audit`

It leaves the repository untouched and reports removable slop by type, net line savings (each line counted once), risk per group, owner-decision items, and verified bugs found along the way. Uses the bundled [`CATALOG.md`](skills/slop-audit/CATALOG.md) by default; ask to refresh the catalog if you want live web research for a specific stack.

```text
/slop-audit
/slop-audit only packages/core and apps/web
/slop-audit refresh the catalog for Rust first
```

## Install from a local checkout

From the repository root, replace `<skill-name>` with any skill listed above:

```sh
npx skills add . --skill <skill-name>
```
