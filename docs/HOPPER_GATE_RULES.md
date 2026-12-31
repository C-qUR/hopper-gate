# Hopper Gate Boundary Rules (H1–H10)

**Author:** C-qUR

| # | Rule | Prevents | Enforced by |
|---|---|---|---|
| **H1** | **Value-only boundaries.** No `&T`, `&mut T`, `&[T]`, or raw pointer in any `pub` signature or `pub struct` field. | Slice escape (KF-1), dangling views | A6 static scan |
| **H2** | **Handles, not pointers.** Identity across a boundary is a `u32`/`u64` index wrapped in a newtype (`RecordId`), never a bare integer or lifetime. | Alias confusion, use-after-free | Review + A6 |
| **H3** | **Capacity is declared, not grown.** Tables are pre-allocated; `add` returns `Option<Handle>` and `.None` on exhaustion. | Hang, OOM, unbounded traversal | A2 property test |
| **H4** | **Copy in, Copy out.** Public functions take owned values and return owned values. | Borrow-out-of-scope | A6 |
| **H5** | **Mutation is explicit and total.** Mutating public functions take `mut self` by value and return the updated value. | Silent shared mutation | Review |
| **H6** | **Capability seams are declared.** Clock/fs/net access declares `needs` and `fails`. Pure code declares nothing. | Hallucinated capability (KF-2) | A1 `blood check` |
| **H7** | **Time is a parameter, not a read.** `now: u64` is passed in; no public function reads the global clock. | Untestable nondeterminism | Review |
| **H8** | **Invalid states unrepresentable.** Ranges are enforced by type plus an explicit clamp at construction. | Negative heat, overflow wrap | A2 |
| **H9** | **Graded, never boolean.** Confidence is `u8` in `0..=100`. Decisions compare gradients, not flags. | Cliff-edge logic | Review |
| **H10** | **No FFI, no unsafe.** `allow_ffi` off, no `unsafe {}`, no `as *`. | Memory corruption (KF-3) | A5 + GR-1/2/3 |
