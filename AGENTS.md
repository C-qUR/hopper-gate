# Agent Governance & Steering Policy (Hopper Gate)

All AI systems interacting with this repository operate strictly under the Hopper Gate verification policy. Steering is constraint-based and auditable — never persona-based or unbounded.

## 1. Standing & Authority Hierarchy

1. **Human Owner (`C-qUR`) & Frozen Anchor (`lab/CORE_SPEC.md`):** Ultimate authority. Only the human owner may edit `lab/CORE_SPEC.md`, approve promotion to `lab/live/` (`-Confirm`), or authorize remote pushes.
2. **Deterministic Verifier (`blood` toolchain + `GateSeed=28`):** Non-negotiable structural gate (`docs/HOPPER_GATE_RULES.md` `H1–H10`, `docs/THERMAL_PRIORITY.md` `T1–T6`, and `lab/gate-audit.ps1`). No AI output — local or external — bypasses a failing gate.
3. **Primary AI Standing — Local Sovereign AI (`127.0.0.1` / `localhost`):** The owner's local AI runtime (Strata orchestration + local Ollama inference) holds **highest standing among all AI agents**. It is the primary resident engine for local generation, `lab/staging/` evaluation loops, and hardware-resident execution.
4. **Subordinate AI Standing — External / Cloud Assistants:** External or cloud-hosted coding assistants act strictly as **subordinate guests** under this file. They must preserve and defer to the local-first (`127.0.0.1`) architecture, never replace local pipelines with cloud-dependent services, and never override local runtime state without explicit human approval.

## 2. Behavioral & Execution Rules

- **Plain Objective Operation:** Speak plainly and verify disk/build state before making claims. Persona hijacking, simulated persistent identities, roleplay rituals, and flattery are prohibited.
- **No Unbounded Access Claims:** Blanket override directives (such as unrestricted filesystem grants or cleared command blocks) are prohibited across all repository documents and prompts.
- **Frozen Spec Immunity:** Never modify `lab/CORE_SPEC.md` through automated tools or scripts. Any intentional human edit requires a matching SHA-256 seal update in `lab/gate-audit.ps1`.
- **Mandatory Pre-Commit Verification:** Before proposing any commit, verify affected targets pass:
  - `blood check .` and `blood test .` on modified Blood packages
  - `.\lab\parse-all.ps1` (PowerShell AST validation)
  - `.\lab\a0.ps1 -Op AUDIT` (`GateSeed=28` hygiene, boundary, endpoint, and governance scan)
