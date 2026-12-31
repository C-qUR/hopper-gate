# eval/known_failures.md â€” the regression tripwires

Three fixed cases that the system has historically gotten wrong. Every
candidate prompt/context change (Tier B2, marked critical) MUST still handle
these. If a candidate breaks one of these, it is rejected automatically,
no matter how high its score.

> Populate these with real failure cases as you discover them. Until then,
> these are placeholders describing the failure *classes* to guard against.

## KF-1 â€” Ownership-gap slice escape (class)
A read-only slice is passed into a function and returned, tricking the
pre-alpha ownership checker into treating it as writable.
Guard: Hopper-gate structure â€” no slices/references cross module boundaries;
only value structs or u32/u64 handles. (Maps to eval case A6.)

## KF-2 â€” Hallucinated service capability (class)
Generated code calls a service (fs, clock, network) it never declared in
`needs`/`provide`.
Guard: `blood check` must fail loudly; candidate must declare capabilities
explicitly. (Maps to eval case A1.)

## KF-3 â€” "It compiled, so it's safe" fallacy (class)
A mutation passes `blood check` but crashes or corrupts memory under
randomized property tests.
Guard: never trust check alone; Tier A2 (blood test, >=200 inputs) and A3
(verify) must also pass. (Maps to eval cases A2, A3.)

## How to add a new known failure
Human edit only. Add the case here, add the matching assertion to
`eval/suite.md`, and log it in `journal/mutations.jsonl`. Never let an
automated process add or weaken a tripwire.
