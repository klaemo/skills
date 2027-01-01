# Slop audit catalog

Reference for file-batch readers and cross-cutting sweeps. Judge the code, not its origin.

## The bar

A `findings` entry must name exact lines (`file:start-end`) that can be removed, or replaced with strictly fewer lines (`removed - replacementLines > 0`), with no loss of behaviour, safety, or debuggability anybody relies on. Reachable defects, unsafe boundaries, or broken test/CI gates that require adding or rewriting code belong in `bugs`, not `findings`; omit non-shrinking repairs that are not concrete defects.

- **A pattern match is a prompt to look, not a verdict.** Mature codebases trigger lint-style rules legitimately; verify callers, producers, and tests before flagging.
- **No taste or style churn.** Skip formatting, renames, and rewrites that save nothing or push complexity elsewhere.
- **Leave alone unless proven wrong**: auth, tenancy, webhook/signature checks, persisted-data decoders, `assertNever`, idempotency guards, documented degraded modes, and applied DB migrations.
- **Universal checks before flagging**:
  - Search the whole repo for bare symbol names used as strings (templates, routers, config, CI, Docker, dynamic imports, sibling repos, docs).
  - Trace runtime value producers (HTTP/webhooks, env, storage, DB rows, untyped JS, casts) — static types at boundaries are claims, not guarantees.
  - Check `git log -S` / `git blame` and ADRs before calling odd code pointless.
  - Report recurring patterns once with all locations, or group trivial same-file instances into one finding.

---

## TEST: tests that prove little or duplicate others

Strongest check: which concrete production edit turns this test red, and does another surviving test already catch it?

### TEST-1 Always-true or weak oracle
Assertions pass for a constant stub (`toBeDefined`, `toBeTruthy`, `typeof`, `length > 0`, `not.toThrow`, or no assertion).
- **Bad**: `expect(typeof hashString(s)).toBe("string"); expect(hashString(s).length).toBeGreaterThan(0)`
- **Detect**: every matcher checks existence/type/non-empty; a throwing action has no `expect`; weak assertion sits right above a stricter one (only the weak line goes).
- **Keep when**: no-throw is the contract (parser/crash regression/smoke test), output is non-deterministic, a custom helper asserts, or a throwing locator (`getBy*`) is the check.

### TEST-2 Checks its own input or mirrors production
Expected value comes from a literal, a mock, the source's own table, or logic pasted into the test.
- **Bad**: test reimplements template replacement inline with no production import, or `expect(mock()).toBe(cannedValue)`.
- **Detect**: trace each expected value to its origin; look for tests not importing the module they name, or `"mirrors logic in X"`. If the behaviour has no other coverage, do not propose bare deletion — report a broken/missing gate in `bugs` (`BUG-5`) or omit unless a real replacement is strictly shorter.
- **Keep when**: stub supplies boundary data that real code transforms, or a naive oracle checks an optimized algorithm.

### TEST-3 Mock-call echo
Only asserts that a mock of a first-party module received the arguments just passed in.
- **Bad**: `await handle(slug); expect(mockLoad).toHaveBeenCalledWith(slug)` when no behaviour is checked.
- **Detect**: `toHaveBeenCalledWith` / `mock.calls` is the only check; test titles mirror internal method names.
- **Keep when**: the call is the side effect at a system boundary (email, payment, event publish) or proves a call happens zero or once.

### TEST-4 Restates constants, exports, types, or a library
Pins a literal copied from source or tests what the type checker, bundler, or a dependency guarantees.
- **Bad**: `expect(ErrorCode.Unknown).toBe("unknown")`; `expect(Component).toBeDefined()`; testing Zod's own string validation.
- **Detect**: fails only if someone edits the constant or `node_modules` breaks.
- **Keep when**: external contract fixes the value (wire/protocol/persisted key, security allowlist, billing/legal rule), complex generic type test (`expectTypeOf`), or pins a dependency regression or your own schema refinements.

### TEST-5 Reads source/config text or pins brittle copy/prompts
Matches regexes against source, CSS, or YAML instead of running behaviour, or asserts exact prose/prompt wording.
- **Bad**: `expect(readFileSync("styles.css", "utf8")).toMatch(/z-index:\s*-1/)`; `expect(prompt).toContain("Be concise")`.
- **Detect**: `readFileSync` / `?raw` on source/config; assertions on styling classes; prompt wording assertions.
- **Keep when**: text is the artifact (codegen/serialized output), cheap independent architecture/migration guard, prompt assembly logic (order/interpolation/escaping), or accessible locator names.

### TEST-6 Duplicate or overlapping test cases
Multiple tests hit the same branch differing only in a literal, or repeat assertions already covered by another test at an equal or stronger layer.
- **Bad**: separate tests for 1 item vs 2 items when the rule is `length > 0`; unit, route, and e2e tests asserting identical validation rules.
- **Detect**: ignore literals and compare branches/assertions; name the exact surviving test (`file:line`) and confirm it catches the same regression.
- **Keep when**: boundaries/counts matter (pagination, plurals, rounding, auth matrices), each pins a distinct regression, or layers test distinct contracts (domain rule vs protocol wiring).

### TEST-7 Skips, excuses, or hides assertions
Conditional assertions, swallowed test errors, un-awaited async expects, bare `return`, `.skip`/`.todo`, or fixed sleeps.
- **Bad**: `if (await modal.isVisible().catch(() => false)) { await expect(...).toBeVisible() }`; `try { await fn() } catch (e) { expect(e)... }`.
- **Detect**: `expect` inside `if`/`try`/possibly-empty loop; un-awaited `resolves`/`rejects`; `.skip`/`.fixme`; `waitForTimeout` before auto-retrying assertions. Report broken guards that silently hide real failures in `bugs` (`BUG-5`) rather than proposing to delete a real contract.
- **Keep when**: `expect.assertions(n)` or `expect.unreachable()` guards it, skip cites platform/credentials/open issue, or sleep proves non-occurrence within a window.

### TEST-8 Pins private internals, live counts, or retired tombstones
Asserts private fields/call order, hard-coded registry lengths, or that a deleted symbol stays absent.
- **Bad**: `expect(Object.keys(registry)).toHaveLength(27)`; `expect(html).not.toContain("old-panel-id")`.
- **Detect**: negated string exists nowhere in repo; one-line count bumps in git history; spying on private methods.
- **Keep when**: security/privacy absence check (no secrets logged, private field stripped, retired route returns 404/410) or invariant over registry entries.

### TEST-9 Oversized scaffolding or fixture doing production's job
Single-use test builders/fakes, test suites testing test fakes, unused fixture fields, or fixtures inserting rows that production should create.
- **Bad**: 500-line fake API with its own test file; test seeds the output record the flow under test is supposed to write (report the hidden bug too).
- **Detect**: test files importing only test helpers; helpers with one caller or unused options; oversized unreviewed snapshots (>50 lines).
- **Keep when**: shared harness covers hard boundaries (containers, clock, SSE), contract test runs against both fake and real, or snapshot is the sole guard of serialized output.

---

## WRAP: needless indirection

Ask what the layer adds (validation, boundary, policy, error translation, domain meaning) and compare the call site after inlining.

### WRAP-1 Pass-through function, hook, class, or component
Forwards unchanged arguments to one project symbol and adds nothing.
- **Bad**: `export function getUser(id: string) { return loadUser(id) }`
- **Detect**: one-statement body with same args in same order; class whose methods all delegate; component only forwarding props.
- **Keep when**: narrows/validates/binds dependencies, wraps vendor/IO, bridges two frameworks, enforces a module boundary, or is framework-required.

### WRAP-2 Single-use helper or constant restating its body
Tiny unexported helper or constant with one caller whose name teaches nothing beyond the expression.
- **Bad**: `const AUTONAMING = "autonaming"`; one-line private helper called once.
- **Detect**: 1–3 lines, one caller, trivial name. Report clusters rather than isolated lines.
- **Keep when**: names a domain rule, unit, magic number, or long step, or inlining hurts readability.

### WRAP-3 One-implementation abstraction
Interface, factory, registry, adapter, or union with a single concrete member or no-op lifecycle hooks.
- **Bad**: `type Location = { kind: "local" }`; `registry.register("only", handler)`; `createX = (a) => new X(a)`.
- **Detect**: count implementers and `register()` calls; stateless class instantiated once; comments citing "future extensibility".
- **Keep when**: plain data shape, test double uses it as a second implementation, async/fallible construction, per-request wiring, or framework contract.

### WRAP-4 Option, prop, or parameter nobody varies
Optional param, prop, or config key never passed, always given one constant, or whose default every caller overrides.
- **Bad**: `fetchList(url, { retries = 3, mapper = identity } = {})` always called as `fetchList(url)`.
- **Detect**: tabulate values across all production call sites (including spreads and templates); include unread return fields.
- **Keep when**: callers vary it, accessibility/vendored UI kit prop, test seam used by real tests, or framework-fixed arity.

### WRAP-5 Flag-driven shared abstraction
One merged helper branches on per-caller boolean/mode flags and shares little core logic.
- **Bad**: `renderRow(item, { isAdmin, isCompact, forExport, skipHeader })`.
- **Detect**: 2+ mode/boolean params where each caller passes a fixed literal combination.
- **Keep when**: callers share a single rule that must change together, or flags vary at runtime.

### WRAP-6 Internal barrels and generic status envelopes
Pure re-export barrel files inside a repo giving one symbol two paths, or `{ success, error }` wrappers every caller immediately unwraps and throws.
- **Bad**: `export * from "./a"; export * from "./b"` inside an internal folder; `try { ... return { ok: true } } catch (e) { return { ok: false, error: e } }` unwrapped on the next line.
- **Detect**: pure re-export files; generic envelopes with no caller handling the error branch differently.
- **Keep when**: package public entry point / `exports` map, API/form-action contract, or discriminated union with distinct handled outcomes.

---

## COMMENT: narration and stale docs

Priority: false > tombstone/history > ticket-only > restating. Preserve real constraints as a short present-tense sentence.

### COMMENT-1 Restates code, signature, or step banners
Repeats what the identifier, types, or next line already say (`// Fetch user`, `// Step 1`, JSDoc repeating TS types).
- **Detect**: delete mentally — nothing is lost.
- **Keep when**: explains WHY, units, defaults, ordering invariants, workarounds, tool directives (`@ts-expect-error`, `eslint-disable`), JSDoc types in plain JS, or schema/tool descriptions read by machines/models.

### COMMENT-2 Tombstone, history narration, or ticket-only note
Narrates what code used to do (`previously`, `no longer`, `removed X`, `moved from`, `Review round 2`, bare `#123`).
- **Detect**: references deleted symbols or past diffs without stating a current rule.
- **Keep when**: links an upstream bug/RFC for an active workaround, names a removal date, lives in an ADR/changelog, or prevents repeating a known mistake (rewrite as present-tense rule).

### COMMENT-3 False or stale comment or doc (highest priority)
Comment or doc contradicts the code, or names a deleted file, symbol, script, or env var.
- **Detect**: treat comments and docs as claims; resolve every named path, symbol, and command. Confirm which side is right before proposing edits.
- **Keep when**: historical ADRs/changelogs describing the past on purpose.

### COMMENT-4 Commented-out code or essay comments
Disabled code blocks left in comments, or multi-paragraph design essays over small functions.
- **Detect**: comment lines parsing as statements; comment longer than the code it describes (condense to the WHY).
- **Keep when**: usage examples, sample configs, or non-obvious `SAFETY:` / protocol invariants.

---

## LEGACY: compatibility nobody needs

Before flagging, check five consumers: importers, stored data, in-flight jobs/queues, separately deployed/cached clients, and published APIs. Unknown external/data consumer → `needed` or `owner-decision`.

### LEGACY-1 In-repo compatibility shim or deprecated alias
Re-export stub or deprecated name whose callers all live in the same repo and deploy together.
- **Bad**: `/** @deprecated */ export * from "./new-path"`; `export type OldName = NewName`.
- **Detect**: search `@deprecated`, `legacy`, `compat`, `alias`; verify zero external callers.
- **Keep when**: published package/API/CLI, framework entry file, or active expand/contract window.

### LEGACY-2 Reader for a shape nothing can produce
Fallback for an old/imagined format (`a.new ?? a.old`, `Array.isArray(x) ? x : x.items` on your own endpoint, dual header/field parsing).
- **Detect**: trace all producers and `git log -S oldName` to check whether the old shape ever shipped or was migrated away.
- **Keep when**: stored DB rows, JSON columns, `localStorage`, bookmarks, queued jobs, backups, or overlapping deploys can still hold the old shape.

### LEGACY-3 Constant flag or half-removed feature
Feature flag fixed to one value everywhere, retired enum branch, or leftover prop/else after feature removal.
- **Detect**: no env/config/caller produces the other branch; string comparisons outside current unions/columns.
- **Keep when**: operator kill switch, per-tenant entitlement, active rollback window, or externally set runtime flag.

### LEGACY-4 Finished one-off scripts, spikes, and summary docs
Completed migration/backfill/codemod scripts, finished spikes, or task-summary markdown (`IMPLEMENTATION_SUMMARY.md`, `AUDIT_REPORT.md`) with no ongoing caller or reader.
- **Detect**: unlinked dated/summary docs; scripts unreferenced by `package.json`, CI, or runbooks.
- **Keep when**: replayable DB migrations, runbooks (including rare restore drills), ADRs, or documented operator scripts.

---

## IMPOSSIBLE: guards for unreachable states and swallowed errors

Always verify runtime provenance first — static types lie at boundaries.

### IMPOSSIBLE-1 Guard or optional chain on a guaranteed value
`?.`, `??`, `|| []`, early return, or `typeof` check already ruled out by a truthful type, schema, or caller.
- **Bad**: `if (!items || items.length === 0)` on `items: Item[]`; `typeof window` in browser-only code; `a?.b` next to `a.c`.
- **Detect**: trace value origin; check if `noUncheckedIndexedAccess`, `find()`, refs, partial API data, or untyped JS makes the type optimistic. If the type lies, keep the guard (and report an unsafe boundary bug under `BUG-3` if reachable, not slop).
- **Keep when**: real boundary, optimistic type/cast, nullable join/aggregate, authorization/ownership check, or conditional spread preserving key-omission semantics (`{ ...(x ? { a: x } : {}) }` differs from `{ a: undefined }`).

### IMPOSSIBLE-2 Silent default or invalid input treated as absent
`?? ""` / `?? 0` on a required field, or invalid query/input silently coerced to `undefined` (returning unfiltered/wrong data).
- **Bad**: `organizationId: booking.organizationId ?? ""`; invalid `?owner=` parsed as no filter.
- **Detect**: ask who notices in production if the fallback fires, and whether invalid and absent hit the same branch. Often a **behaviour** change or bug.
- **Keep when**: true documented optional default, display copy, or tolerant public URL pagination.

### IMPOSSIBLE-3 Swallowed failure
Errors turned into `null`, `[]`, `false`, a log line, or dropped loop items so callers cannot distinguish failure from empty.
- **Bad**: `fetchConfig().catch(() => null)`; `catch { /* failed */ }`; `for (...) try { ... } catch (e) { console.error(e) }`.
- **Detect**: empty catch, `.catch(() => {})`, catch returning sentinel values; check what handles the error if removed.
- **Keep when**: best-effort side work (analytics, shutdown cleanup, abort, prefetch) with clear intent, or batch isolation that reports failures.

### IMPOSSIBLE-4 Pointless `try/catch` or lost error cause
`try` body cannot throw, `catch` only rethrows, logs the same error at multiple layers, or drops `{ cause }`.
- **Bad**: `catch (e) { throw e }`; `throw new Error("Failed: " + e.message)` deep in a service.
- **Detect**: name the throwing statement; check duplicate logging across layers and framework async error handling.
- **Keep when**: the `try` body can genuinely throw (`JSON.parse`, `new URL`, I/O, storage, third-party calls) **and** the `catch` translates status, cleans up, adds context, or is the sole log site. Never move a throwing call outside an enclosing `try/catch`.

### IMPOSSIBLE-5 Re-validation, own-shape probing, or unexplained retries
Re-parsing already-validated data, `typeof`/`in` probing on internally constructed objects, `safeX` wrappers that silently skip work, or retries/fallbacks without a known transient failure.
- **Detect**: trace back to the boundary parse; grep `safe*`/`ensure*`/fallback functions hiding ordering bugs.
- **Keep when**: new trust boundary (DB JSON, queue, cross-service), layered auth, real unorderable race, or bounded retry on documented transient I/O.

---

## DUP: duplication

Merge only when copies share the same contract, edge cases, and reason to change. Never merge into a flag-driven abstraction.

### DUP-1 Reinvented repo, platform, or library helper
Small guards (`isRecord`), parsers, formatters, or utilities rewritten per file instead of using an existing repo helper, stdlib, or installed dependency.
- **Detect**: grep by operation/body shape, not function name; compare private helpers against shared packages and `package.json`.
- **Keep when**: runtime lacks the API, bundle/layer boundary forbids the import, edge cases differ, or a few lines avoid a heavy dependency.

### DUP-2 Copied logic blocks or parallel versions
Identical or near-identical functions, handlers, or `if`/`switch` ladders, or `-v2`/`-new` files sitting beside the old version.
- **Detect**: start from clone detector output, then compare sibling modules semantically. **Diff near-duplicates first** — drifted copies often expose a live bug.
- **Keep when**: only two short copies whose sharing needs flags/callbacks, independent domains that change separately, or active migration.

### DUP-3 Duplicate type, union, or schema-mirroring interface
Hand-written interface/union repeating fields already yielded by a schema, ORM table, or shared type.
- **Bad**: `interface User { id: string; ... }` copied beside `userSchema` or a Drizzle table; union restated beside `z.enum(...)`.
- **Detect**: search distinctive field sets or literals; check for schemas never used to parse.
- **Keep when**: deliberate wire/public DTO hiding private fields, transform/date serialization differences, or cross-boundary isolation.

### DUP-4 Copied test fakes and fixture boilerplate
Identical mock builders or large fixture literals repeated across many test files.
- **Detect**: grep repeated `createMock*`/`make*` helpers and multi-line setup blocks.
- **Keep when**: keeping assertion-relevant values visible inline makes the test clearer (extract framing, never the scenario).

---

## DEAD: unused code and leftovers

### DEAD-1 Unreferenced file, export, route, field, or placeholder subsystem
Files, exports, methods, endpoints, selected columns, response fields, or stubbed features with no production caller or reader.
- **Detect**: triage static dead-code output + search string/convention callers; drop `export` if used only in-file.
- **Keep when**: dynamic/convention-loaded entry points, external webhooks/healthchecks/probes, DB columns requiring migrations, or tracked dark launches.

### DEAD-2 Production code kept alive only by tests
Exports, branches (`NODE_ENV === "test"`), or injection seams referenced only by tests and serving no real production boundary.
- **Detect**: exclude test files when counting callers; look for `_reset`, `__testing`, mock-survival checks.
- **Keep when**: intentional boundary injection (clock, network, DB, randomness) or real fault-injection seam for concurrency/race tests.

### DEAD-3 No-op plumbing, steps doing nothing, or `_unused` parameters
Empty functions wired through callers, written-never-read fields, redundant empty-checks before loops (`if (arr.length) arr.forEach(...)`), `const r = await f(); return r`, or unused `_param` arguments still built by callers.
- **Detect**: trace side effects and reads; check `return await` outside `try`.
- **Keep when**: interface/callback/framework fixes signature, early exit avoids expensive work or invalid queries (e.g. empty SQL `IN ()`), or `return await` sits inside `try`.

### DEAD-4 Debug logging leftovers
Stray `console.log("DEBUG...")` or entry/exit trace prints in production code.
- **Keep when**: intentional CLI output, structured operational logs, or real error/startup logs.

---

## TYPE: type noise and false safety

### TYPE-1 Unnecessary cast, `any`, `!`, or suppression
`as any`, `as unknown as`, `!`, `@ts-ignore`, or redundant annotations where inference works or a small fix resolves the type.
- **Detect**: check declared types on both sides; verify with the type checker in a scratch copy when unsure.
- **Keep when**: `as const`, `satisfies`, wrong/missing library types with a reason, partial test stubs, or compiler-invisible invariant.

### TYPE-2 Unparsed boundary cast or redundant coercion
Casting external data (`(await res.json()) as T`) without parsing (often a real bug), or coercing a value already of that type (`String(id)` on `string`).
- **Detect**: trace cast back to boundary parse; compare `String`/`Number`/`Boolean`/`!!` against true runtime type.
- **Keep when**: for casts, the boundary is already validated upstream (unparsed external/JSON data cast with `as T` belongs in `BUG-3`, not kept); for coercions, the runtime input is genuinely a union, untyped form, or external payload.

---

## UI: frontend state, memoisation, and styling

### UI-1 Derived state in effects or mirrored state
`useState` + `useEffect` computing values render could derive, effects notifying parents on user events, or stores mirroring query/loader state.
- **Detect**: effect body only calls setters from props/state or invokes `onX` callbacks; two states always written together.
- **Keep when**: editable drafts seeded from props, DOM measurements, external subscriptions/timers, or optimistic/cached projections.

### UI-2 Useless memoisation
`useMemo` / `useCallback` whose output reaches no memoised child, hook dependency, or expensive computation, or whose dependencies change every render.
- **Keep when**: expensive work, `memo` child prop, hook dependency, context value, or library requiring stable references.

### UI-3 Dead or inert CSS, templates, assets, and i18n keys
Unreferenced selectors/classes, custom properties never read/set, duplicate/overridden/inert declarations (`width` on `inline`), or unused templates, icons, and locale keys.
- **Detect**: cross-check classes (including dynamic prefixes and template files), tokens, assets, and translation keys with scripts, then verify by hand.
- **Keep when**: third-party/CMS markup, dynamic class/key construction, browser fallbacks, specificity overrides, or print/email templates.

---

## CONFIG: build, dependencies, and CI

### CONFIG-1 Unused dependency, env var, service, or default-repeating config
Packages with no import/script/config use, env vars nobody sets or reads, unused Compose services, or tsconfig/linter/Docker keys repeating defaults.
- **Keep when**: peer deps, `@types`, CLI/editor/CI tools, security pins/overrides, platform/SDK-read env vars, explicit security settings (workflow `permissions`, pinned action SHAs), or background workers/cron services.

### CONFIG-2 Redundant CI step or check that cannot fail
Duplicate commands on the same trigger, unread artifacts/outputs, or `|| true` / `continue-on-error` / empty loops letting broken gates pass green.
- **Detect**: list all workflow commands per trigger; inspect error-swallowing shell patterns. A broken gate is usually a **bug**, not mere slop.
- **Keep when**: different OS/runtime/merge-vs-branch matrix, required branch-protection check, documented advisory job, or intentional flake check.

---

## BUG: real defects to report separately

Report these in `bugs`, never in `findings`. Trace a concrete reachable trigger to a wrong result; confident unverified claims are often false.

- **BUG-1 Seam / serialization mismatch**: each side looks valid alone, but the boundary drops/corrupts state (e.g. `undefined` stripped by `JSON.stringify` during partial update, client/server contract drift).
- **BUG-2 Drifted copy or transcription error**: near-duplicate helpers disagreeing on rounding/null/timezone, or control-flow changed during a move (`break` → `continue`).
- **BUG-3 Missing boundary check or corner case**: unparsed webhook/request/env input, missing auth/tenancy guard, unhandled empty input, or race condition.
- **BUG-4 Unasked behaviour or hidden side effect**: silent sorting/filtering nobody asked for, getter/checker mutating state, or unsafe create-then-fix instead of atomic creation.
- **BUG-5 N+1 / unbounded query or gamed gate**: awaited DB queries in loops, unbounded select filtered in memory, or a weakened test/CI check hiding a real failure.
