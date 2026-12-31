# H3 — Thermal Priority Specification

**Author:** C-qUR

## Runtime Invariants (T1–T6)
- **T1:** `heat` remains in `[0, 100]` via `clamp_heat` (`u64 -> u8`).
- **T2:** Decay is monotonic and floored at `0`.
- **T3:** Conduction never overshoots hotter neighbor (`delta >= 0`, clamped `<= 100`).
- **T4:** Traversal is bounded by explicit step budget (`if used >= budget { break }`).
- **T5:** Feedback is bounded (`+/- 10`) and contained by `item_id`.
- **T6:** Pure code holds no clock capability (`now: u64` injected via single function seam).
