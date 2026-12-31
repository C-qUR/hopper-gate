# BLOOD LAB HANDOFF â€” Logic-Gate Verification Pipeline (UPDATED 2026-12-30)

**Purpose:** boot a fresh thread with full context on the Blood Logic Gate lab so work
continues from **disk state**, not chat memory. This is SEPARATE from the repo-root
`HANDOFF-2026-12-28.md`; do not confuse the two.

**Boot sequence for a new thread (in this order):**
1. Read `lab/README.md` â€” how the pipeline works
2. Read this file â€” current state, open items, roadmap
3. Read `lab/CORE_SPEC.md` â€” the frozen anchor (never edit via automation)
4. Run `git -C . log --oneline -5` to confirm current HEAD

**Tooling note:** Desktop Commander (DC) is the primary execution layer. All shell
commands, file reads/writes, directory listings, and process management go through DC
natively â€” it is not optional. Strata plugs into it directly. Use DC first for every
terminal interaction; fall back to other tools only when DC cannot handle the task.

---

## 1. What this project is

**One sentence:** a staging â†’ promotion pipeline that uses the **Blood** compiler as a
deterministic "logic gate" to verify AI/local-LLM-generated code *before* it reaches the
live system, so that self-modification is always safe and reversible.

**The roles â€” keep these distinct, never conflate them:**

| Component | Role |
|---|---|
| **Blood** (anomalyco/blood, MIT licensed) | Deterministic verifier / "logic gate." Compiles, type-checks, tests, model-checks. |
| **Ollama** | Local model *server* (serves the Qwen model). |
| **Strata** | Orchestration/agent layer built on top of Ollama. |
| **This assistant** | Runs locally through Strata. Designs, reviews, and manages the loop. NOT a separate cloud service. |
| **Desktop Commander (DC)** | Primary tool for terminal, file I/O, process control, and search. Always the first tool reached for shell commands, file reads/writes, and directory operations. Strata plugs into it natively â€” it is not optional, it is the default execution layer. |

The local LLM (Strata/Qwen via Ollama) is the **generator**. Blood is the **verifier**.
This lab is the **referee**. The assistant is the **stable outer observer**.
Desktop Commander is the **hands** â€” every shell command, file edit, and process
interaction goes through DC first.

**IMPORTANT â€” Blood CLI verbs (CONFIRMED from README):**
- Real verbs: `check`, `test`, `lint`, `build`, `run`, `bench`, `profile`, `new`, `pkg`
- `verify` is NOT a CLI verb â€” it's a **library** (`pkg/verify/`) for model checking, used *inside* `test` blocks
- The old handoff said "verify verbs unverified" â€” this is RESOLVED

## 2. Why it is built this way (the philosophy)

- Blood's ownership checker is **pre-alpha with known gaps** â€” `blood check` is a ~95%
  filter, not an infallible oracle. So we never trust a green compile alone.
- A self-improving loop has an **observer problem**: the observer is inside the loop (a
  self-reference hazard). The fix is a **stable outer anchor** â€” you, plus this frozen
  `CORE_SPEC.md`, which no automation can rewrite. That is what makes "improve yourself"
  safe: there is always a fixed point to improve toward.
- The whole system is a **chain of certification** where every hop (compiler, tests, model,
  gates) is a certifier with a *measured error rate*. Design goal: minimize unverified hops
  and measure each hop's reliability.
- The real bottleneck is the **LLM, not the compiler** â€” so constraining generation matters
  more than adding more checks.

## 3. Architecture

**Three sandbox tiers** (each mutates a different thing):

| Tier | What it mutates | Sandbox mechanism | Gate before promote |
|---|---|---|---|
| Code | Blood modules | Blood `wasm32` + `std.sys.MemFs` | `blood check` + `test` + `lint` |
| Prompt | SKILL.md, laws, system prompt | Eval suite run against local LLM (Ollama) | Candidate must beat baseline |
| Knowledge | RAG corpus / golden entries | Staging index, never the live one | Retrieval must not regress |

**Promotion workflow (the gate that keeps you secure):**
```
draft  ->  staging/  ->  eval suite  ->  A/B vs current  ->  human OK (-Confirm)  ->  promote to live/
                  \->  fail  ->  discard (nothing touched)  ->  logged in journal
```
1. **draft** â€” write the change into `staging/`, never `live/`.
2. **eval** â€” run the fixed battery in `eval/suite.md`. Every candidate must pass.
3. **A/B** â€” run candidate and current side-by-side. Candidate must be >= baseline.
4. **human OK** â€” YOU approve promotion via `-Confirm` flag. This is the stable anchor; never automated.
5. **promote** â€” copy into `live/`, commit to git, append a journal entry.

**Rollback:** every promotion is a git commit. Undo = `git revert <hash>`. Nothing is ever
irreversible.

## 4. Current state (VERIFIED 2026-12-30)

- **`ledger.blood` is LIVE.** Promoted from `staging/` to `live/` and committed to git.
- **Current HEAD:** `9af60f3` (syntax fix commit â€” ledger.blood now passes all gates)
- It is a Hopper-gate-style flat table: pre-allocated records, u32 handles instead of
  references, value structs only across boundaries.
- Gates it passed: `blood check` (types/ownership), `blood test` (5 tests), `blood lint`
  (0 findings â€” unwired_export warning was fixed by wiring `ledger.get` into `main()`)
- **Pipeline scripts built:**
  - `lab/preflight.ps1` â€” validates Blood binary, git state, staging/live integrity
  - `lab/eval-score.ps1` â€” scores a candidate against eval/suite.md Tier A
  - `lab/auto-promote.ps1` â€” full pipeline: preflight â†’ score â†’ compare â†’ promote if better
  - `lab/eval-tier-bc.ps1` â€” Tier B/C eval hooks (Ollama generation + guardrails)
- **`auto-promote.ps1` requires `-Confirm` flag** for actual promotion (safety rule #3)
- **Baseline:** 8/8 (Tier A only) â€” all critical gates pass
- **Tier B/C status:** wired but Ollama generation times out (30s default too short for 7B model)
- **`journal/mutations.jsonl`** is the append-only log â€” promotions are recorded
- **`journal/baseline.json`** is populated with current score

## 5. Open items / loose ends (do these first)

1. **Ollama generation timeouts.** All Tier B1/B2 generation requests time out at 30s.
   - **RESOLVED (2026-12-30):** Added warm-up call + graceful degradation in `eval-tier-bc.ps1`
   - New script: `lab/check-ollama.ps1` â€” diagnostic with cold-start timing
   - Config already has `timeout_seconds: 120` (was correct, but no warm-up meant cold-start ate the budget)
   - Verify: `powershell.exe -File lab\check-ollama.ps1`
2. **Grammar-constrained decoding NOT IMPLEMENTED.** This is the real "less English, faster"
   lever â€” force Qwen to only emit syntactically valid Blood. Roadmap item 7.
3. **Blood 0.0.25 -> 0.0.28 upgrade pending** (needed before touching compiler/stdlib source).
4. **Tier C (RAG index) not built yet.** Medium-term roadmap item.
5. **Eval suite A3 case needs reframing.** `verify` is a library, not a CLI verb. The case
   should say "candidate includes a `verify.Model`-based test that runs under `blood test`."

## 6. Roadmap

**Immediate (next thread):**
1. ~~Fix Ollama timeouts~~ **DONE** â€” warm-up call added, graceful degradation implemented.
2. Draft the next candidate module in `staging/` (state-machine router recommended).
3. Implement grammar-constrained decoding on the generator.
4. Run the next candidate through `auto-promote.ps1 -Confirm`.

**Short-term:**
5. Build the golden-corpus RAG (index only verified code) + mutation-journal feedback loop.
6. Add mutation testing to the harness (validate the validators).

**Medium-term:**
7. Upgrade Blood to 0.0.28.
8. Full Tier B/C eval integration with Strata orchestration.

## 7. Design principles to carry forward

- **Hopper Gate** (Grace Hopper's Navy principles â€” neutralizes Blood's ownership gaps
  structurally): flat pre-allocated ledger; value structs / u32-u64 handles across module
  boundaries (NEVER slices or references); explicit effect capabilities; conformance harness.
- **1970sâ€“80s CS lenses** for the "idea filter": Hoare logic contracts, Dijkstra guarded
  commands, model checking (Clarke/Emerson/Lamport), linear types (Girard), CSP/actor
  concurrency (Hoare/Hewitt), symbolic execution (King 1976), abstract interpretation
  (Cousot 1977), mutation testing (DeMillo 1978), N-version programming (Knight & Leveson 1986).
- **Data-oriented design:** flat contiguous tables (SoA) are faster on modern CPUs than
  pointer-chasing graphs â€” this is Hopper's DATA DIVISION style, revived.

## 8. Safety rules (carry forward â€” non-negotiable)

- `CORE_SPEC.md` is the frozen anchor: **no automation may edit it**; only a human, explicitly.
- Nothing in `staging/` is trusted; nothing reaches `live/` until it passes the deterministic
  gates **and** the eval suite **and** a human "yes" (via `-Confirm` flag).
- Every promotion is a git commit; undo is always `git revert <hash>`.
- Keep experiments local/offline; Blood is pre-alpha (ownership checker has known gaps).
- `allow_ffi` stays OFF. Sandbox untrusted experiments to `wasm32` or `std.sys.MemFs`.
- Never trust `blood check` alone â€” always pair with `blood test` + `lint`.

## 9. Key paths & commands

- Lab root:        `$PSScriptRoot\`
- Frozen anchor:   `lab\CORE_SPEC.md`
- Promotion gate:  `lab\auto-promote.ps1` (requires `-Confirm` for actual promotion)
- Preflight:       `lab\preflight.ps1`
- Eval scoring:    `lab\eval-score.ps1`, `lab\eval-tier-bc.ps1`
- Eval referee:    `lab\eval\suite.md`, `lab\eval\known_failures.md`, `lab\eval\config.json`
- Log / baseline:  `lab\journal\mutations.jsonl`, `lab\journal\baseline.json`
- Live code:       `lab\live\`   Â·   Drafts: `lab\staging\`
- Blood binary:    `blood` (v0.0.25, MIT licensed)

**Common commands:**
```powershell
# Confirm Blood works and see the real verbs
blood --help

# Run the full pipeline (dry-run first)
powershell.exe -File $PSScriptRoot\auto-promote.ps1 -DryRun

# Actually promote (requires explicit human approval)
powershell.exe -File $PSScriptRoot\auto-promote.ps1 -Confirm

# Check current state / HEAD
git -C . log --oneline -5

# Check if Ollama is running + cold-start diagnostic
powershell.exe -File $PSScriptRoot\check-ollama.ps1

# Run Tier B/C eval (now with warm-up)
powershell.exe -File $PSScriptRoot\eval-tier-bc.ps1

# Undo a promotion
git -C . revert <hash>
```

## 10. Session log (2026-12-30)

**What was built:**
- `preflight.ps1` â€” validates Blood binary, git state, staging/live integrity
- `eval-score.ps1` â€” scores candidates against Tier A gates
- `auto-promote.ps1` â€” full automated pipeline with `-Confirm` safety gate
- `eval-tier-bc.ps1` â€” Tier B/C eval hooks for Ollama generation testing
- `eval/config.json` â€” Ollama endpoint, model, seed tasks, scoring weights
- `check-ollama.ps1` â€” diagnostic script with cold-start timing + warm latency test

**What was fixed:**
- `param` block syntax error in `auto-promote.ps1` (moved to line 1)
- Lint warning handling (warnings now score partial credit, don't crash the script)
- Tier B3 scoring weight (1 â†’ 5, one point per guardrail)
- `ledger.blood` syntax errors (`#[test]` â†’ `test "name"`, removed `let mut`, wired exports)
- **Ollama timeout fix:** added warm-up call before scoring, graceful degradation when Ollama is down
- **Encoding fix:** `check-ollama.ps1` had UTF-8 em-dashes without BOM, causing PowerShell 5.1
  parse errors. Replaced non-ASCII punctuation with ASCII, rewrote as UTF-8 with BOM + CRLF.
- **`--db` fix:** `eval-tier-bc.ps1` was calling `blood check` without `--db`, causing
  "no Blood workspace or package found" errors. Added `--db "$lab\staging"` to both B1
  and B2 check calls. Eval now runs clean: baseline 8/8.

**Current HEAD:** `9af60f3` (syntax fix commit â€” ledger.blood passes all gates)

**Next steps:**
1. ~~Fix Ollama timeouts~~ **DONE** â€” warm-up + graceful degradation in eval-tier-bc.ps1
2. Draft state-machine router candidate in `staging/`
3. Implement grammar-constrained decoding
