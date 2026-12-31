# BLOOD LAB HANDOFF â€” Logic-Gate Verification Pipeline

**Purpose:** boot a fresh thread with full context on the Blood Logic Gate lab so work
continues from **disk state**, not chat memory. This is SEPARATE from the repo-root
`HANDOFF-2026-12-28.md`; do not confuse the two.

**Boot sequence for a new thread (in this order):**
1. Read `lab/README.md` â€” how the pipeline works
2. Read this file â€” current state, open items, roadmap
3. Read `lab/CORE_SPEC.md` â€” the frozen anchor (never edit via automation)
4. Run `git -C . log --oneline -5` to confirm current HEAD

---

## 1. What this project is

**One sentence:** a staging â†’ promotion pipeline that uses the **Blood** compiler as a
deterministic "logic gate" to verify AI/local-LLM-generated code *before* it reaches the
live system, so that self-modification is always safe and reversible.

**The roles â€” keep these distinct, never conflate them:**

| Component | Role |
|---|---|
| **Blood** (anomalyco/blood) | Deterministic verifier / "logic gate." Compiles, type-checks, tests, model-checks. |
| **Ollama** | Local model *server* (serves the Qwen model on `127.0.0.1`). |
| **Strata (Local AI)** | Primary AI standing — local orchestration/agent layer on top of Ollama (`AGENTS.md`). |
| **External / Cloud assistant** | Subordinate advisory guest under `AGENTS.md`; defers to local AI architecture and human anchor. |

The human owner + frozen `lab/CORE_SPEC.md` is the **stable outer anchor**. Blood is the **deterministic verifier**.
The local AI (Strata/Qwen via Ollama) holds **highest AI standing** as primary resident orchestrator and generator.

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
| Code | Blood modules | Blood `wasm32` + `std.sys.MemFs` | `blood check` + `test` + `verify` |
| Prompt | SKILL.md, laws, system prompt | Eval suite run against local LLM (Ollama) | Candidate must beat baseline |
| Knowledge | RAG corpus / golden entries | Staging index, never the live one | Retrieval must not regress |

**Promotion workflow (the gate that keeps you secure):**
```
draft  ->  staging/  ->  eval suite  ->  A/B vs current  ->  human OK  ->  promote to live/
                  \->  fail  ->  discard (nothing touched)  ->  logged in journal
```
1. **draft** â€” write the change into `staging/`, never `live/`.
2. **eval** â€” run the fixed battery in `eval/suite.md`. Every candidate must pass.
3. **A/B** â€” run candidate and current side-by-side. Candidate must be >= baseline.
4. **human OK** â€” YOU approve promotion. This is the stable anchor; never automated.
5. **promote** â€” copy into `live/`, commit to git, append a journal entry.

**Rollback:** every promotion is a git commit. Undo = `git revert <hash>`. Nothing is ever
irreversible.

## 4. Current state

- **`ledger.blood` is LIVE.** Promoted from `staging/` to `live/` and committed to git
  (promotion commit `472a5a5` â€” VERIFY with `git log` before trusting this hash).
- It is a Hopper-gate-style flat table: pre-allocated records, u32 handles instead of
  references, value structs only across boundaries.
- Gates it passed: `blood check` (types/ownership), `blood test` (2 tests), `blood lint`
  (0 findings). Fuzz was informational-only (tests not seeded for it).
- `staging/`, `live/`, `journal/` folders exist. `journal/mutations.jsonl` is the
  append-only log. `journal/baseline.json` is a PLACEHOLDER â€” fill it on the first eval run.

## 5. Open items / loose ends (do these first)

1. **Blood CLI verbs UNVERIFIED.** `promote.ps1` calls `check` / `test` / `verify`, but we
   never confirmed these exist in your **v0.0.25**. Run:
   `blood --help`
   If verbs differ (e.g. `build` / `lint`), patch the `& $BloodExe` lines in `promote.ps1`.
   **This is the one thing that could break the pipeline.**
2. **Blood not confirmed on PATH.** Scripts use the full path; keep it that way until you
   deliberately add it to PATH.
3. **Eval suite Tier B/C hooks UNWIRED.** `eval/suite.md` has the rubric, but the automated
   hooks that run a candidate against the local Ollama/Strata model do not exist yet. This
   is the next real capability.
4. **Blood 0.0.25 -> 0.0.28 upgrade pending** (needed before touching compiler/stdlib source).
5. **Verify the promotion commit hash** â€” `472a5a5` came from an earlier promotion; confirm
   it is the actual current HEAD with `git log` before a new thread relies on it.

## 6. Roadmap

**Immediate (next thread):**
1. Run `blood.exe --help`; confirm/patch the verbs in `promote.ps1`.
2. Confirm current git HEAD matches what this handoff claims.
3. Wire eval Tier B/C hooks so a candidate is scored against the local model before promotion.
4. Fill `journal/baseline.json` with the current `live/` state's score.

**Short-term:**
5. Draft the next candidate module in `staging/` (log/JSON parser, state-machine router, or
   local MCP tool) â€” Hopper-gate style.
6. Run it through `promote.ps1`; promote only on green + an explicit human "yes".
7. Add grammar-constrained decoding to the generator (prevents invalid Blood existing at all).

**Medium-term:**
8. Upgrade Blood to 0.0.28.
9. Build the golden-corpus RAG (index only verified code) + mutation-journal feedback loop.
10. Add mutation testing to the harness (validate the validators).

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
  gates **and** the eval suite **and** a human "yes".
- Every promotion is a git commit; undo is always `git revert <hash>`.
- Keep experiments local/offline; Blood is pre-alpha (ownership checker has known gaps).
- `allow_ffi` stays OFF. Sandbox untrusted experiments to `wasm32` or `std.sys.MemFs`.
- Never trust `blood check` alone â€” always pair with `blood test` + `verify`.

## 9. Key paths & commands

- Lab root:        `$PSScriptRoot\`
- Frozen anchor:   `lab\CORE_SPEC.md`
- Promotion gate:  `lab\promote.ps1`
- Eval referee:    `lab\eval\suite.md`, `lab\eval\known_failures.md`
- Log / baseline:  `lab\journal\mutations.jsonl`, `lab\journal\baseline.json`
- Live code:       `lab\live\`   Â·   Drafts: `lab\staging\`
- Blood binary:    `blood` (v0.0.25)

**Common commands:**
```powershell
# Confirm Blood works and see the real verbs
blood --help

# Run the promotion gate on a candidate
pwsh -File $PSScriptRoot\promote.ps1 -Candidate <module>

# Check current state / HEAD
git -C . log --oneline -5

# Undo a promotion
git -C . revert <hash>
```
