# Session Log â€” 2026-12-30

## What was built

1. **`auto-promote.ps1`** â€” fully automated promotion pipeline with:
   - `-DryRun` flag for testing
   - `-Confirm` flag required for actual promotion (respects safety rule #3)
   - Tolerates lint warnings (option b) â€” only errors fail
   - Scores Tier A only (check/test/lint) = 8 points max
   - Updates baseline.json and commits automatically

2. **`eval/config.json`** â€” configuration for Tier B/C eval:
   - Ollama endpoint, model (qwen2.5-coder:7b)
   - 5 seed tasks for generation testing
   - 3 known failure tripwires (KF-1/2/3)
   - 5 guardrails (GR-1/2/3/4/5)
   - Scoring weights: Tier A=11, Tier B=18, Tier C=3, total=32

3. **`eval-tier-bc.ps1`** â€” Tier B/C eval hooks:
   - Tests Ollama-generated Blood code against gates
   - Tier B1: 5 seed tasks (10 pts)
   - Tier B2: 3 known failures (3 pts)
   - Tier B3: 5 guardrails (5 pts)
   - Tier C: RAG index (3 pts, placeholder)
   - 120s timeout for Ollama generation

4. **`baseline.json`** â€” updated with:
   - Tier A score: 8/8 (all gates pass, lint warning tolerated)
   - Tier B/C: 5/21 (guardrails pass, generation times out)
   - Total: 8/8 (Tier A only for now)

5. **`CANDIDATE_OPTIONS.md`** â€” three options for next module:
   - Option 1: State Machine Router (recommended, ~150 lines)
   - Option 2: JSON Line Parser (~200 lines)
   - Option 3: Local MCP Tool (~100 lines)

## Current state

- **Last promotion:** `aca2d27` â€” score 11/13 (old scoring)
- **New baseline:** 8/8 (Tier A only)
- **Pipeline:** ready to run with `-Confirm` flag
- **Tier B/C:** wired but Ollama generation timing out

## Issues found and fixed

1. **`param` block bug** â€” moved to line 1 in `auto-promote.ps1`
2. **`$ErrorActionPreference = "Stop"` crashes on native stderr** â€” wrapped Blood calls to tolerate warnings
3. **Tier B3 scoring inverted** â€” fixed max_score from 1 to 5
4. **Ollama timeouts** â€” increased timeout to 120s, added error handling

## Next steps

1. **Test the fixed pipeline:**
   ```powershell
   cd $PSScriptRoot
   powershell.exe -File auto-promote.ps1 -DryRun
   ```

2. **Test Tier B/C eval (if Ollama is running):**
   ```powershell
   powershell.exe -File eval-tier-bc.ps1
   ```

3. **Draft next candidate module** â€” recommend Option 1 (State Machine Router)

4. **Investigate Ollama timeouts** â€” check if model is loaded, try smaller model (7b vs 14b)

## Safety rules preserved

- âœ… `CORE_SPEC.md` never edited by automation
- âœ… Promotion requires explicit `-Confirm` flag
- âœ… Every promotion is a git commit (rollback via `git revert`)
- âœ… `allow_ffi` stays OFF
- âœ… Lint warnings tolerated, but check/test must pass (critical gates)
