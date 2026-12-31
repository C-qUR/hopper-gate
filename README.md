[![Hopper Gate & Integrity Check](https://github.com/C-qUR/hopper-gate/actions/workflows/verify.yml/badge.svg)](https://github.com/C-qUR/hopper-gate/actions/workflows/verify.yml)
![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)
# Hopper Gate & Logic Gate Lab

**Author:** C-qUR  
**Upstream Language:** [Blood](https://github.com) (`0.0.25`–`0.28` alpha toolchain, by AnomalyCo)  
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
