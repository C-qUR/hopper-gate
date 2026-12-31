# live/ â€” VERIFIED STATE ONLY

Only changes that have passed every gate (deterministic Blood verification +
eval suite + your human approval) are promoted here. Anything in this folder
is considered proven-good and is what the local stack should treat as
authoritative.

Contents (add as you promote):
- Blood modules that passed check/test/verify
- The current pinned system prompt / laws files (SKILL.md derivatives)
- The golden RAG corpus index

Rule: never edit a file in live/ by hand to "fix" a failing candidate.
Fix it in staging/, re-run the gates, and promote through promote.ps1.
