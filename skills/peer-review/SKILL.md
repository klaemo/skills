---
name: peer-review
description: Run one read-only cross-lab code review pass, with the caller judging and fixing or declining each finding in a ledger. Use when asked for a peer review.
---

# Peer review

One read-only review pass of one change by a cross-lab reviewer. The reviewer reads and reports; you judge every finding and make fixes. When the reviewed branch has an open PR, or the caller asks for it, commit the fixes and push them to that branch; otherwise they stay in the working tree. Fixes are **not** re-reviewed — another pass requires a new invocation.

## 1. Prepare scope and checks

Pin the diff from a base SHA to the working tree plus in-scope untracked files (keep unrelated changes out via path filters; ask if they don't separate cleanly):
- Base: caller-supplied base/scope, `HEAD` for uncommitted-only, PR base merge-base, or remote default merge-base (after fetching).
- Run the checks that cover the change and fix failures it caused before reviewing (confirm remaining failures are pre-existing on the base). Reuse results already obtained on the same code.

## 2. Select and run the reviewer

Pick the cross-lab reviewer at **high** reasoning effort (unless the user names another model or effort):
- **Caller on OpenAI/GPT**: latest **Gemini Neon**.
- **Otherwise**: **GPT-6.1 Sol** for standard everyday changes; escalate to **GPT-6.3 Astra** for deep reviews touching complex business logic, authorization, concurrency, database transactions, or architectural changes.

Resolve the selected model and effort at runtime:
- **T3 Code**: `orchestrator_capabilities` (check `inheritedProviderInstanceId` / `inheritedModel` for the caller; call with `search` if the target is omitted), then `delegate_task` with `role: "review"`, the brief as `task`, model in `target`, effort in `target.options`.
- **Other harnesses**: subagent tool on that model.

If the selected model cannot be reached, stop and report the blocker — never fall back to another model. Leave scoped files untouched while the reviewer runs. A terminal error or empty reply is a failed pass (report failure, no ledger).

Give the reviewer a self-contained brief containing:
- **Read-only rule**: read files and run read-only commands only; leave files, git state, and any PR unchanged; start no subagents.
- **Context**: repo absolute path, base SHA, exact `git diff <base-sha> [-- <paths>]` command, in-scope untracked paths, 1–2 sentence intent, out-of-scope note, and check results.
- **Criteria**: path to the repo's own code-review skill/guide if one exists (the read-only rule and reply format outrank it); otherwise: read surrounding code and callers; report bugs, broken callers, intent mismatch, and unneeded code, guards, or low-value/redundant tests (name the fix: delete, trim, or fold); raise style only when hiding a bug. Do not ask for permanent tests on narrow fixes, UI polish, rare cases, or nits — ask for a test only when naming the realistic future regression and why existing checks miss it. Severity: `blocker` (intended case wrong), `should` (real bug callers will hit within intent), `nit` (else, including other paths, rare cases, small perf, extra compat, and bare test asks).
- **Reply format**: `VERDICT: APPROVE|CHANGES`, then one line per finding: `R1 [blocker|should|nit] <file>:<line> <claim>. Fix: <suggestion>`.

## 3. Judge findings and report the ledger

Verify every finding against the code (reproduce when possible) and grade severity yourself by demonstrated impact within the intent (a bare "add a test" ask that does not clear the repo's testing bar is a `nit`, whatever label it came with):
- **fixed**: smallest fix (prefer deleting/narrowing over new abstractions) and prove it (repro, throwaway test, or runtime check); commit a permanent test only if it clears the repo's testing bar (delete throwaway repro tests after verifying; never add tests to satisfy a nit).
- **declined**: cite evidence (`file:line`, test, command output, or the repo's testing bar), or note out-of-scope/nit items as follow-ups.

Keep fixes minimal. Once they are all in, run the repo's full checks once. With an open PR, commit and push the fixes without asking, and correct the PR description where they made it wrong. Report (even when there are no findings):

```markdown
## Peer review

One pass by <model> (<effort>) on `<diff command>`. Verdict: <APPROVE|CHANGES>.

| ID | Severity | Outcome | Reason |
| --- | --- | --- | --- |
| R1 | should | fixed | <what changed> |
| R2 | nit | declined | <evidence> |

Checks after fixes: <command: result>. Fixes <pushed as <sha> | left uncommitted, no open PR> and not re-reviewed.
```

Use your graded severity (noting the reviewer's label if you changed it).
