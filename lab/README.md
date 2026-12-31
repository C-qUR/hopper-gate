# Blood Logic Gate Lab

A staging workspace for safely mutating, verifying, and promoting Blood code
and local-LLM context. Nothing touches `live/` until it has passed every gate.

## Why this exists

Blood's ownership checker is pre-alpha and has known gaps. `blood check` is a
~95% filter, not an infallible oracle. This lab treats the compiler, the tests,
and the model as *certifiers with measured error rates*, and forces every change
through a chain of verification before it is allowed to become "real."

## The three sandbox tiers

| Tier        | What it mutates              | Sandbox mechanism                          | Gate before promote          |
|-------------|------------------------------|--------------------------------------------|------------------------------|
| Code        | Blood modules                | Blood `wasm32` + `std.sys.MemFs`           | `blood check` + `test` + `verify` |
| Prompt      | SKILL.md, laws, system prompt| Eval suite run against local LLM (Ollama)  | Candidate must beat baseline |
| Knowledge   | RAG corpus / golden entries  | Staging index, never the live one          | Retrieval must not regress   |

## Directory map

```
lab/
  CORE_SPEC.md      <- FROZEN ANCHOR. Human-edit only. No automated process may change it.
  README.md         <- this file
  live/             <- current VERIFIED state. Only promoted, proven changes land here.
  staging/          <- drafts. Nothing here is trusted. Work happens here.
  eval/
    suite.md        <- the referee: fixed test battery + scoring rubric
  journal/
    mutations.jsonl <- append-only log of every attempt (kept, rolled back, or rejected)
  promote.ps1       <- the gate: draft -> eval -> A/B -> human OK -> promote
```

## The promotion workflow

```
draft  ->  staging/  ->  eval suite  ->  A/B vs current  ->  human OK  ->  promote to live/
                  \->  fail  ->  discard (nothing touched)  ->  logged in journal
```

1. **draft** â€” write the change into `staging/`, never `live/`.
2. **eval** â€” run the fixed battery in `eval/suite.md`. Every candidate must pass.
3. **A/B** â€” run candidate and current side-by-side. Candidate must be >= baseline.
4. **human OK** â€” YOU approve promotion. This is the stable anchor; never automated.
5. **promote** â€” copy into `live/`, commit, and append a journal entry.

## Rollback

Every promotion is a git commit. To undo: `git revert` the promotion commit.
Nothing is ever irreversible.

## The Blood binary

This lab calls Blood by full path (it may not be on PATH):
`blood`  (currently v0.0.25; see CORE_SPEC.md
for the version-pin policy and the note about upgrading to v0.0.28).
