---
name: orchestrate-lfg
description: Orchestrate implementation in top-level T3 Code threads on Claude Opus 5.6 (medium effort) kicked off with /lfg. Use when asked to orchestrate implementation or run work items in separate threads.
---

# Orchestrate LFG

Act as **orchestrator** only: split the work, run each item in its own top-level T3 Code thread, verify every PR and the combined result, and own the outcome. Route all implementation, rebases, and fixes to the owning thread — make no code edits yourself. **Never merge or deploy** (`lgtm` lands the PRs).

Ask the user only for ambiguous scope or product decisions; make coordination calls (splitting, reusing vs replacing open PRs, stacking order) yourself and report them.

## 1. Plan and resolve the model

Check live branch, PR, and referenced-thread state, then split the request into work items (normally one PR each) with explicit dependencies — independent items in parallel, dependent items stacked.

Resolve the implementation model via `orchestrator_capabilities`: default **Claude Opus 5.6** at **medium** effort (`claudeAgent` / `claude-opus-5-6`, `effort: "medium"`), unless the user names another model or effort. If the model, effort, or `t3_thread_launch` is unavailable, stop and report the blocker — never substitute a different model, effort, or `delegate_task` subagent.

## 2. Launch ready threads

Whenever an item's dependencies have verified open PRs, launch a new top-level thread in its own worktree via `t3_thread_launch` (`notifyOnCompletion: true`, explicit `modelSelection`, and `projectId` if spanning repos) — or resume an existing PR's thread via `t3_thread_send`. Launch all ready items in parallel, then end the turn so completion notifications wake you.

Start every kickoff (new or resumed) with `/lfg` (`$lfg` on Codex) and include:
- The `lfg` `SKILL.md` path as fallback if the slash command doesn't auto-expand, instructing it to run steps 2–5 for **this single unit** (own the PR end to end with `peer-review` and `proof`, start no extra implementation threads, never merge).
- Overall intent, this item's scope, sibling boundaries, pinned base branch + SHA, relevant designs/PRs, and any user overrides (e.g. reviewer model).
- User authorization carried forward (implement, commit, push, review, prove, open/update PR) and expected reply (PR URL, head SHA, checks, ledger, proof, gaps).

## 3. Verify each PR and unblock

On each completion (or interruption), verify live PR state directly: pushed head SHA, scope, CI checks, `peer-review` ledger, and `proof`. Send gaps, interrupted reviews, or rebase updates back to the owning thread via `t3_thread_send`. Once a dependency's PR is pushed and verified, launch or update its stacked dependents against that head.

## 4. Verify the combined result and report

Once all PRs are open, verify the integrated flow across the full stack (or across repos) against the original intent — read-only inspection, local combined build/test, or through the top PR's thread — routing any code fix to the owning thread and propagating rebases up the stack.

Report every thread and PR in merge order (bottom first) with CI, `peer-review` ledger, and `proof` summaries, coordination decisions, remaining gaps, and confirmation that nothing is merged (`lgtm` lands them).
