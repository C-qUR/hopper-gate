# Security Policy

## Design & Transparency Guarantees
- **Source-Only Distribution:** This repository contains zero pre-compiled executables (`.exe`, `.dll`, `.so`). Every script and module is human-readable plain text.
- **Zero External Network Calls:** All verification scripts and Blood modules operate offline or strictly against local loopback endpoints (`127.0.0.1`).
- **Automated Verification:** Every commit is cryptographically signed (Ed25519) and validated via GitHub Actions (`verify.yml`) for syntax integrity and Hopper Gate boundary compliance (`H1–H10`).

## Reporting an Issue
If you discover a bug, boundary edge case, or security concern, please open an [Issue](../../issues) or post in [Discussions](../../discussions).
