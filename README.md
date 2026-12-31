[![Hopper Gate & Integrity Check](https://github.com/C-qUR/hopper-gate/actions/workflows/verify.yml/badge.svg)](https://github.com/C-qUR/hopper-gate/actions/workflows/verify.yml)
![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)
# Hopper Gate & Logic Gate Lab

**Author:** C-qUR  
**Upstream Language:** [Blood](https://github.com/anomalyco/blood) (`0.0.25â€“0.28` alpha toolchain, by AnomalyCo)  
**License:** MIT

Internal developer and AI-agent verification infrastructure built on the Blood programming languageâ€”enforcing static boundary invariants (`H1â€“H10`), thermal graded-confidence routing (`heat: u8`, `T1â€“T6`), and frozen-rubric staging-to-live promotion gates so untrusted code cannot corrupt live builds.

## Core Architecture & Documentation
- **[Hopper Gate Boundary Rules (H1â€“H10)](docs/HOPPER_GATE_RULES.md)** â€” Structural invariants, source-only integrity constraints, and opaque handle isolation (`u32`).
- **[Thermal Priority Specification (T1â€“T6)](docs/THERMAL_PRIORITY.md)** â€” Graded-confidence state routing (`heat: u8`), decay tiers, and promotion thresholds.
- **[Design Philosophy](docs/DESIGN_PHILOSOPHY.md)** â€” First-principles rationale: *mise en place* pre-flight discipline, modular contracts, and computational temperature.
- **[Lab Core Specification](lab/CORE_SPEC.md)** â€” Evaluation harness architecture, tier B/C regression gates, and journal audit schema.

## Supply-Chain & Environment Hygiene
- **Cryptographic Provenance:** Ed25519 SSH-signed commit history paired with private `noreply` author metadata and zero local paths or network identifiers.
- **Zero-Binary & Offline Guarantees:** Source-only plain-text distribution enforced by GitHub Actions (`verify.yml`), with scripts operating strictly offline or against local loopback (`127.0.0.1`).
- **Static Containment (`H1â€“H10`):** Automated CI rejection of `unsafe {}`, `allow_ffi`, raw pointer casts, undeclared capabilities, and cross-boundary slices.
- **Coordinated Disclosure:** Standard [`SECURITY.md`](SECURITY.md) policy and RFC 9116 [`.well-known/security.txt`](.well-known/security.txt).

## Repository Layout
```text
â”œâ”€â”€ .github/workflows/verify.yml   # Zero-binary CI, AST/syntax checks & H1/H10 boundary scan
â”œâ”€â”€ docs/                          # H1â€“H10 rules, T1â€“T6 thermal spec & design philosophy
â”œâ”€â”€ hello/                         # Reference Blood package (knowledge.blood, main.blood)
â”œâ”€â”€ lab/                           # Staging-to-live promotion pipeline, eval scoring & journals
â”‚   â””â”€â”€ live/                      # Promoted Blood artifacts (ledger.blood, package.blood)
â”œâ”€â”€ blood_core.py                  # Core Python verification & execution harness
â”œâ”€â”€ hopper_gateway.py              # Boundary-enforced gateway interface
â””â”€â”€ test_*.py                      # Unit & boundary regression suites (core, gateway, LAN, style)
```

## Quickstart & Verification
Run the PowerShell verification pipeline and Python test suite locally:
```powershell
.\lab\parse-all.ps1
.\lab\eval-score.ps1
.\lab\auto-promote.ps1 -DryRun
python test_blood_core.py`npython test_hopper_gateway.py
```

---

## Release Audit Snapshot (v0.1.0)
- **Signed Baseline Commit:** `3db20e4` (Ed25519 SSH-verified)
- **CI Verification Gate:** `verify.yml` passing (PowerShell AST, Python syntax, zero-binary check, and `H1â€“H10` static boundary scan)
- **Upstream Attribution:** Built downstream of AnomalyCo Blood (`0.0.25â€“0.28`) under MIT License
