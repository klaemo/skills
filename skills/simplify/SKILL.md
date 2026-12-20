---
name: simplify
description: Simplify code by deleting unnecessary concepts, state, indirection, and work while preserving real features and public contracts. Use when asked to simplify code, a PR, or a subsystem.
---

# Simplify

Reduce concepts, state, indirection, and work — not just line count. Preserve real capabilities, public interfaces, error behavior, and lifecycle guarantees (removing a feature is a human product call, never a cleanup).

## Lenses

Read current files and real callers fresh (not just the last diff, so fixes that exposed new redundancy get caught) and examine the scope through six lenses:

- **Dead code & single-use wrappers**: unreachable branches, unused exports, pass-through helpers, and fake seams.
- **Derivable or duplicate state & flags**: stored values that can be computed, redundant collections, and overlapping boolean guards.
- **Reimplemented primitives**: custom code duplicating existing repo, language, or framework utilities.
- **Leaky APIs & parameter sprawl**: redundant arguments, parallel types/unions, and caller-side plumbing that belongs behind one boundary.
- **Hot-path wasted work**: repeated scans (e.g. linear lookups that belong in a `Set`/`Map`), unnecessary allocations/copies, and nested branching replaceable with early returns.
- **Inversion**: *"How do we delete 40–50% of this while keeping the exact same behavior?"*

On whole-codebase or large multi-module sweeps that exceed a single pass, fan out read-only subagents by lens or area first, then verify every candidate against real callers and tests before editing.

## Guardrails and verification

- **Reject complexity-shifting churn**: Skip cosmetic rewrites and edits that just push complexity into a neighboring file. A clean pass with zero edits is a great result.
- **Preserve runtime contracts**: Verify `null`/`undefined` tolerance, write order, and error behavior against callers before removing guards.
- **Keep tests lean**: Preserve behavioral coverage; delete tests only when removed dead code or seams made them obsolete, and avoid adding low-value permanent tests as part of cleanup.
- **Verify after each batch**: Run affected tests and typechecks; fix regressions before continuing. Report the scope covered, simplifications made (concepts, state, indirection, and work removed), notable candidates deferred with reasons, and exact verification commands with outcomes.
