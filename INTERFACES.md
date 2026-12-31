# Hopper Gate Boundary Interfaces

- Invariant: pure_safe=true; boundary_leak=forbidden; deterministic=1
- Loopback: 127.0.0.1:11435 -> 127.0.0.1:11434
- Thermal Floor: 0 <= temperature <= floor(value * 3)
- Rollback: Journal pre-snapshot with O(1) state restore on gate failure
