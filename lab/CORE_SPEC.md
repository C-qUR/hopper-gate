# CORE_SPEC.md â€” FROZEN ANCHOR

> **STATUS: FROZEN.** This file may ONLY be edited by a human, explicitly,
> by hand. No automated process â€” not the local LLM, not `promote.ps1`,
> not any staged mutation â€” is permitted to write to this file. It is the
> fixed point the whole loop is measured against. If this file ever changes
> without your deliberate action, the loop has drifted and you must stop.

## 1. Purpose of this lab

To run a local, offline, single-user research loop that uses the Blood
programming language as a deterministic verification layer ("logic gate") for
AI-generated code mutations, and to improve that loop safely over time without
ever allowing a self-modification to corrupt the system that performs it.

## 2. Non-negotiable guardrails (invariant rules)

These rules are absolute. A candidate change that would violate any of them
is rejected at Gate 3 regardless of its eval score.

1. **Offline / localhost only.** No Blood binary is exposed to untrusted
   network traffic, and no real cryptographic secrets are used, while Blood
   is in 0.x pre-alpha.
2. **`allow_ffi` stays OFF.** LLM-generated mutations must remain inside
   Blood's capability boundaries (`needs` / `provide`). Native C/FFI execution
   is not granted.
3. **Sandbox untrusted experiments.** Compile to `wasm32` (flat linear memory)
   or restrict to in-memory capabilities (`std.sys.MemFs`). Never run
   unreviewed mutations against real disk or network.
4. **Never trust `blood check` alone.** Every candidate must also pass
   `blood test` (property-based, randomized, shrinking) and `verify`
   (finite state-space model checker). A green compile is necessary, never
   sufficient.
5. **Human approval is required for promotion.** Gates 1â€“3 may be automated;
   the final promote-to-`live/` step always requires explicit human sign-off.
6. **This file is immutable by automation.** See STATUS above.

## 3. Version pin policy

- **Blood:** pinned at **v0.0.25** (installed at
  `blood`).
  - NOTE: conversation context referenced v0.0.28. Before any work that
    modifies Blood's own compiler/stdlib, re-run the installer to pull 0.0.28
    and update this pin deliberately (human edit).
- **Model runner:** Ollama (local model server). Strata is the orchestration
  layer on top; Blood is the deterministic verifier. These three roles are
  distinct and must not be conflated.
- **Inputs:** every input file consumed by a gate is hashed and recorded in
  the journal, so a "pass" today means the same thing next month.

## 4. The observer contract (why this file exists)

This lab is a self-improving loop, and in such a loop the observer is inside
the loop â€” a self-reference hazard. The stable outer anchor is: **you**, plus
this frozen spec. Every mutation is measured against the rules here, and this
file can only change by your hand. That is what makes "improve yourself"
safe: there is always a fixed point to improve toward, and it cannot be
silently rewritten.

## 5. Change log (human edits only)

| Date       | Change | Reason |
|------------|--------|--------|
| 2026-12-30 | Initial spec created. | Lab scaffolded. |
