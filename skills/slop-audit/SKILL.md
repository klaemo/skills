---
name: slop-audit
description: Run a read-only whole-codebase slop audit using exhaustive file readers, cross-cutting sweeps, adversarial defenders, and line-level deduplication.
disable-model-invocation: true
---

# Slop audit

Exhaustive, **read-only** audit of a codebase for removable code, redundant tests, needless indirection, dead compatibility, and real bugs found along the way. Leave the repository untouched: keep all scratch files, detector reports, cached results, and verification copies in a temporary scratch directory outside the repo. Default scope is the full repository (honor narrower paths or sibling repos if named). Zero findings is a valid result — there is no deletion quota.

Use [`CATALOG.md`](CATALOG.md) as the shared pattern reference for all reader and sweep agents. Only run a live web-research pass (generic queries with no repo/owner details, opened primary sources, detection hint + `Keep when` guard) if the caller explicitly asks to refresh or extend the catalog for an unfamiliar stack.

## 1. Survey, partition, and gather static leads

1. **Snapshot baseline & read repo context**: record `git status --porcelain` (so Step 6 verifies the audit touched nothing, even in a dirty checkout). Read `AGENTS.md`, ADRs, architecture/testing guides, package/build/deploy/CI configs, and open issues (if accessible) so subagents know intentional conventions, applied migrations, and vendored trees (where readers flag only unused files or local edits, not upstream internals).
2. **Inventory every auditable file**: list tracked files with line counts (`git ls-files`) and split into:
   - **Full-read batch inventory**: tracked source, test, and config files.
   - **Sweep-only surfaces**: docs, templates, i18n files, static assets, and text snapshots (audited by the cross-cutting sweeps rather than full-read batches).
   Exclude binaries, lockfiles, build outputs, non-text/generated machine artifacts, and applied migrations; record exclusions explicitly.
3. **Partition into reading batches**: group every file in the full-read inventory into deterministic batches of ~1,000–2,000 lines, keeping a module's source alongside its tests so tautology and overlap checks see both. Assert that the union of all batches equals 100% of the full-read inventory.
4. **Collect static leads into scratch**: run fast mechanical detectors relevant to the stack (e.g. unused-code/dependency scanner like `knip`, clone detector like `jscpd`, unused CSS/i18n script) with outputs and cache directories directed to scratch (or against an isolated scratch copy for tools that write inside the working tree). Treat output strictly as **leads, not proof**.

**Done when**: baseline `git status` is recorded, every full-read file sits in exactly one batch, sweep-only surfaces and exclusions are listed, repo conventions/vendored trees are summarized for subagents, and static leads are saved outside the repo.

## 2. Exhaustive reads and cross-cutting sweeps

Prefer the harness's workflow runtime (`Workflow` / `run_workflow`) to **pipeline** `Read/Sweep → Defend` per job with bounded concurrency and per-job scratch caching (so interrupted runs resume without repeating finished work), then **barrier** before Step 4; fall back to parallel read-only subagents when no workflow runtime exists.

Keep every audit subagent self-contained and lightweight: read files, search with `rg`/`grep`, inspect git history, and run only fast scripts in the scratch directory — no nested subagents, whole test suites, builds, installs, or outside network calls. Pass each reader and sweep agent: the read-only rule, repo conventions and vendored-tree exclusions, the absolute path to [`CATALOG.md`](CATALOG.md), and the scratch path for static leads.

Both readers and sweeps return the same structured schema:
- `findings`: unique `id` (e.g. `<job>-<n>`), `catalogId`, `title`, exact inclusive `ranges` (`file:start-end`) to delete or replace (for duplicates, list only the redundant copies and name the survivor), honest `replacementLines` (`0` for pure deletion), optional `alsoRemove` (coupled imports, exports, tests, or docs), `why`, `fix`, `risk` (`low|medium|high`).
- `bugs`: separately report concrete suspected bugs (`file`, `line`, `summary`, reachable `trigger -> wrong result`, `severity`, matching open issue if known).

Dispatch two agent groups:
- **File-batch readers** (one per batch): read `CATALOG.md` in full, then read **every assigned file from first line to last** (paging long files — no sampling, no grep-only skimming). Check callers and types elsewhere as needed. Also return `filesReadInFull` (only files truly read to the last line).
- **Cross-cutting sweeps** (one per lens relevant to the repo's stack): cover what single-file readers cannot see and inspect sweep-only surfaces:
  1. Dead exports, test-only production exports, unused files/deps/scripts/env vars/config defaults (triaging static leads + searching what static tools miss).
  2. Exact and semantic duplication (within packages, across client/server/shared boundaries; rank drifted copies first).
  3. Test-layer overlap, copied test fixtures/helpers, and oversized text snapshots (name the surviving test for every proposed cut).
  4. Legacy/compat leftovers, constant flags, retired options, finished one-off scripts/plans/docs.
  5. Cross-layer impossible-case guards, repeated validation, and swallowed errors along primary write paths.
  6. Unused API surface (routes, params, response fields), dead CSS/templates/i18n/assets when applicable.

**Coverage gate**: re-dispatch any file omitted from `filesReadInFull`. When reader transcripts or tool logs are accessible, verify actual line coverage against the full-read inventory and re-read any uncovered file before reporting; when the harness does not expose subagent logs, note in the report that coverage is self-reported rather than transcript-verified.

## 3. Adversarial defense

Send every finding from every reader and sweep to a fresh **defender** agent (default ~10–15 findings per defender; never the agent that raised them).

The defender's job is to **prove the code is needed**. Assume the code stays until every check fails:

1. **Search callers beyond imports**: config files, package exports/scripts/bins, framework route and entry-point conventions, dynamic imports, string-built names, templates, CSS/data-attribute selectors, CI/Docker/deploy/infra configs, sibling repos, webhooks/healthchecks/external consumers, published/forked surfaces, and docs/runbooks/skills telling humans or agents to run it.
2. **Check history and runtime truth**: `git log -S`, `git blame`, ADRs, stored production data from older versions, cached clients during deploy overlap, untyped/external boundaries, and races.
3. **Challenge test and duplicate claims**: for tests, name the concrete production mutation only this test catches (or verify the cited surviving test really catches it); for duplicates, diff the copies for intentional differences.
4. **Verify numbers**: open every cited file and correct `ranges`, `replacementLines`, `risk`, and `alsoRemove`.

Verdicts (one per finding `id`, no omissions): `needed`, `partly` (with corrected `ranges` and `replacementLines`), `removable`, `owner-decision` (technically unused code whose removal is a product, roadmap, design-system, or retention choice), or `unsure` (unresolved evidence; counts as `needed`). Defenders also report any newly noticed real bugs.

**Done when**: every finding `id` has a defender verdict backed by checked `file:line` evidence (re-dispatching any omitted IDs).

## 4. Bug refutation and reproduction

Deduplicate suspected bugs from readers, sweeps, and defenders by `file` + nearby line (and link any matching open issue). Send chunks (default ~5–7 bugs per agent) to independent verifiers whose job is to **refute** each bug: trace callers, schemas, validation, framework behaviour, and ADRs end-to-end. Where cheap, reproduce with a minimal script or single test file in an isolated scratch copy outside the repo.

Verdicts: `reproduced` (ran and observed wrong output), `confirmed_by_reading` (concrete traced reachable path), `plausible`, `refuted`.

**Done when**: every deduplicated bug lead has a verdict with trace or reproduction output.

## 5. Line-level merge and adjudication

1. **Merge line by line**: collapse surviving findings (`removable` / `partly`) and `owner-decision` findings into separate deduplicated pools of `(file, line)` entries so **each line is counted once** and every merged group has **one coherent fix** with a recalculated `replacementLines` count. Drop behaviour-preserving proposals whose net saving (`removed - replacementLines`) is zero or negative, or that merely shift complexity.
2. **Adjudicate when needed**: run a focused second-pass judge workflow (giving each judge an index of **all** merged groups) whenever defenders accept >80% of findings (overall or in any defender chunk), overlapping findings conflict (accepted vs rejected, or competing accepted fixes touching the same lines), or duplicate-test cuts risk **mutual coverage** (cutting test A citing test B while B is also proposed for deletion). Judges decide `cut`, `trim`, `keep`, or `owner-decision`, resolve conflicts explicitly, and tighten final `ranges` and `replacementLines`.
3. **Optional smoke-check**: when cheap and decisive, apply pure deletions in an isolated scratch copy and run typecheck, lint, and affected tests to expose hidden callers.

**Done when**: every surviving line belongs to one group with one coherent fix, `owner-decision` items are kept separate, mutual-coverage and overlapping conflicts are resolved, and net line counts reconcile against current file ranges.

## 6. Report

Confirm `git status --porcelain` matches the Step 1 baseline (zero repository modifications made by the audit). For large audits, write the full itemized report to the scratch directory and link it; in chat, deliver:

1. **Scope & coverage**: files and lines read, sweep-only surfaces and exclusions, verified transcript coverage % (or self-reported coverage if logs are unavailable), net removable lines (`removed - replacement`, each line counted once), separate `owner-decision` line count, and verified bug count.
2. **Slop by type** (table): type/category, group count, net lines, risk breakdown (`low`/`medium`/`high`), primary locations.
3. **Risky cuts & owner decisions**: call out every `medium`/`high`-risk group and separate `owner-decision` items with why they need a human call.
4. **Verified bugs**: ranked by severity (`high` → `low`), noting `reproduced` vs `confirmed_by_reading`, `file:line`, concrete trigger, and whether an open issue already tracks it.
