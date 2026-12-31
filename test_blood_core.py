"""
Value-gate tests for blood_core.py â€” roadmap step 5 (pure software, safe).

Each test prints real numbers (gate limits, journal ids, checksums) so the
run output is itself the evidence. Run:  python test_blood_core.py
"""

import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))

from blood_core import Cell, Journal, Phase, GateError, HandoffError, seal_handoff, verify_handoff

PASS = 0
FAIL = 0

def check(name, cond, detail=""):
    global PASS, FAIL
    if cond:
        PASS += 1
        print(f"  PASS  {name}  {detail}")
    else:
        FAIL += 1
        print(f"  FAIL  {name}  {detail}")
    return cond


def fresh_journal():
    return Journal(path=Path(tempfile.mkdtemp()) / "journal.jsonl")


def test_gate_blocks_hot_phase():
    print("[1] gate: a phase never runs hotter than its value justifies")
    p = Phase(name="risky", value=0.2, temperature=3, run=lambda: "done")
    check("max allowed temp for value 0.2 is 0", p.max_allowed_temperature() == 0,
          f"(got {p.max_allowed_temperature()})")
    check("hot phase is not justified", not p.justified())
    cell = Cell(fresh_journal(), {"step": 0})
    res = cell.run([p])
    check("cell refused to run hot phase", not res.ok)
    check("error names the gate", "gate blocked" in (res.error or ""), f"error={res.error!r}")


def test_value_earns_temperature():
    print("[2] gate: value earns temperature (floor rule)")
    for value, expected_max in [(0.0, 0), (0.24, 0), (0.25, 0), (0.33, 0), (0.34, 1),
                                (0.5, 1), (0.66, 1), (0.67, 2), (0.99, 2), (1.0, 3)]:
        p = Phase(name="t", value=value, temperature=0, run=lambda: None)
        check(f"value {value:.2f} -> max temp {expected_max}", p.max_allowed_temperature() == expected_max,
              f"(got {p.max_allowed_temperature()})")


def test_rollback_is_o1_and_complete():
    print("[3] rollback: failure restores pre-phase state, O(1) re-point")
    journal = fresh_journal()
    state = {"engine": "qwen4", "phase": 0, "log": []}
    cell = Cell(journal, state)

    def ok_phase():
        cell.state["phase"] += 1
        cell.state["log"].append("ran")
        return "ok"

    def bad_phase():
        cell.state["log"].append("half-written")   # mutate BEFORE failing
        raise RuntimeError("engine died mid-phase")

    before_phase = cell.state["phase"]
    res = cell.run([Phase("p1", 1.0, 1, ok_phase), Phase("p2", 1.0, 1, bad_phase)])
    check("cell stopped on failure", not res.ok)
    check("completed phases reported", res.completed == ["p1"], f"(got {res.completed})")
    # Rollback semantics: per-phase. p1 SUCCEEDED and was boundary-verified,
    # so its work is kept; failure of p2 rolls back only to p2's pre-snapshot
    # (the state at the p1->p2 boundary), not to the pre-cell state.
    check("state rolled back to pre-p2 boundary (p1's verified work kept)",
          cell.state["phase"] == before_phase + 1,
          f"(phase={cell.state['phase']}, expected {before_phase + 1})")
    check("mutation from failed phase erased", cell.state["log"] == ["ran"],
          f"(log={cell.state['log']})")
    check("journal recorded both phases", len(journal.entries) == 2,
          f"(entries={len(journal.entries)})")
    check("failed entry marked not ok", journal.entries[1]["ok"] is False)
    check("rollback target is p1's pre-snapshot", res.rolled_back_to == journal.entries[1]["pre_snapshot"])


def test_snapshot_isolation():
    print("[4] journal: snapshots are deep copies (in-place mutation can't corrupt rollback)")
    journal = fresh_journal()
    state = {"items": [1, 2, 3]}
    snap = journal.snapshot("s", state)
    state["items"].append(4)  # mutate live state after snapshot
    check("snapshot untouched by later mutation", journal.state_of(snap)["items"] == [1, 2, 3],
          f"(got {journal.state_of(snap)['items']})")


def test_handoff_boundary():
    print("[5] handoff: boundary verification (checksum)")
    sealed = seal_handoff({"worker": "1", "vram_gb": 16, "temp": 0.4})
    check("handoff carries sha256", len(sealed["sha256"]) == 64, f"(len={len(sealed['sha256'])})")
    check("handoff verifies", verify_handoff(sealed) == {"worker": "1", "vram_gb": 16, "temp": 0.4})
    tampered = dict(sealed); tampered["payload"] = tampered["payload"].replace("16", "99")
    try:
        verify_handoff(tampered)
        check("tampered handoff rejected", False)
    except HandoffError:
        check("tampered handoff rejected", True)


def test_full_cell_run():
    print("[6] full cell: justified phases run, journal persists to disk")
    journal = fresh_journal()
    log = []
    phases = [
        Phase("plan",   0.9, 2, lambda: log.append("plan")),
        Phase("execute", 0.5, 1, lambda: log.append("execute")),
        Phase("verify",  0.4, 1, lambda: log.append("verify")),
    ]
    cell = Cell(journal, {"cell": "A", "done": 0})
    res = cell.run(phases)
    check("all phases completed", res.ok and res.completed == ["plan", "execute", "verify"],
          f"(got {res.completed})")
    check("effects applied in order", log == ["plan", "execute", "verify"], f"(log={log})")
    check("journal file written", journal.path.exists())
    lines = journal.path.read_text(encoding="utf-8").strip().splitlines()
    # The on-disk journal records one entry per PHASE EXECUTION (3 phases).
    # The pre-cell snapshot is held in memory (referenced by each entry's
    # pre_snapshot id) â€” it is the rollback target, not a phase event.
    check("journal has 3 entries (one per phase)", len(lines) == 3, f"(lines={len(lines)})")
    check("every entry has a pre_snapshot id", all("pre_snapshot" in __import__("json").loads(l) for l in lines))


def main():
    print("Blood core â€” value-gate test run")
    print("=" * 60)
    for fn in (test_gate_blocks_hot_phase, test_value_earns_temperature,
               test_rollback_is_o1_and_complete, test_snapshot_isolation,
               test_handoff_boundary, test_full_cell_run):
        fn()
    print("=" * 60)
    print(f"RESULT: {PASS} passed, {FAIL} failed")
    return 0 if FAIL == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
