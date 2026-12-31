[![Hopper Gate & Integrity Check](https://github.com/C-qUR/hopper-gate/actions/workflows/verify.yml/badge.svg)](https://github.com/C-qUR/hopper-gate/actions/workflows/verify.yml)
![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)
# Hopper Gate & Logic Gate Lab

**Author:** C-qUR  
**Upstream Language:** [Blood](https://github.com/anomalyco/blood) (`0.0.25`–`0.28` alpha toolchain, by AnomalyCo)  
**License:** MIT

Independent downstream verification harness, boundary-enforced architectural pattern set (`H1–H10`), and thermal graded-confidence model (`heat: u8`, `T1–T6`) built on the Blood programming language.

## Documentation
- **[Hopper Gate Boundary Rules (H1–H10)](docs/HOPPER_GATE_RULES.md)**
- **[H3 Thermal Priority Specification (T1–T6)](docs/THERMAL_PRIORITY.md)**

## Quickstart
```powershell
.\lab\parse-all.ps1
.\lab\eval-score.ps1
.\lab\auto-promote.ps1 -DryRun
```

---

## Release Verification Audit (v0.1.0)
- **Verified Commit:** `3db20e4` (Ed25519 SSH-signed)
- **CI Integrity Gate:** `success` (GitHub Actions `verify.yml` — zero binaries, PowerShell AST valid, Python syntax valid, `H1`/`H10` boundary scan clean)
- **Privacy & Provenance:** Source-only distribution; zero local paths or network identifiers; upstream attribution to AnomalyCo Blood (`0.0.25`–`0.28`) under MIT License