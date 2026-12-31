# Blood Lab â€” Next Candidate Module

## Option 1: State Machine Router (Recommended)

**Why:** Tests enum pattern matching, transition tables, Hopper gate compliance.
**Difficulty:** Medium
**Lines:** ~150

```blood
// state_router.blood - State machine router with u32 handles
// Hopper gate: flat transition table, no references across boundaries

pub struct StateRouter {
    states: [u8; 8],           // Current state for each slot
    transitions: [u32; 16],    // Flat transition table: (from, to, event)
    slot_count: u32,
}

impl StateRouter {
    pub fn new(capacity: u32) -> Self {
        // Pre-allocate, no heap
        assert!(capacity <= 8);
        Self {
            states: [0; 8],
            transitions: [0; 16],
            slot_count: capacity,
        }
    }
    
    pub fn add_transition(&mut self, from: u8, to: u8, event: u32) -> Result<u32, u32> {
        // Flat table insertion, return handle or error
        // Hopper gate: value structs only
    }
    
    pub fn process_event(&mut self, slot: u32, event: u32) -> Result<u8, u32> {
        // Look up transition, update state
        // Return new state or error
    }
}

#[test]
fn test_basic_routing() {
    let mut router = StateRouter::new(4);
    // Add transitions: idle -> running (event 1), running -> idle (event 2)
    // Process events, verify state changes
}
```

---

## Option 2: JSON Line Parser

**Why:** Tests string parsing, error handling, no-alloc patterns.
**Difficulty:** Hard
**Lines:** ~200

```blood
// json_parser.blood - Minimal JSON parser for line-delimited JSON
// Hopper gate: no slices, fixed buffers, u32 handles

pub struct JsonParser {
    buffer: [u8; 1024],
    pos: u32,
}

impl JsonParser {
    pub fn parse_int(&mut self) -> Result<i32, u32> {
        // Parse integer from buffer
    }
    
    pub fn parse_string(&mut self) -> Result<u32, u32> {
        // Parse string, return handle to string table
    }
}
```

---

## Option 3: Local MCP Tool (Blood Code Generator)

**Why:** Tests integration with external tools, ffi boundary patterns.
**Difficulty:** Hard (requires ffi)
**Lines:** ~100

```blood
// mcp_bridge.blood - Bridge to local MCP server
// Hopper gate: value structs across ffi, no raw pointers

pub struct McpBridge {
    // Fixed-size message buffer
    request_buf: [u8; 256],
    response_buf: [u8; 256],
}

impl McpBridge {
    pub fn send_request(&mut self, cmd: u32, payload: u32) -> Result<u32, u32> {
        // Serialize request, send via ffi, receive response
        // Return handle to response
    }
}
```

---

## Recommendation: Start with Option 1 (State Machine Router)

It's the sweet spot:
- Tests Blood's enum/pattern matching (which we haven't verified yet)
- Enforces Hopper gate patterns (flat tables, u32 handles)
- Medium complexity, ~150 lines
- Can be fully tested without external dependencies

**Next steps:**
1. Write `state_router.blood` in `staging/`
2. Run `blood check` + `blood test`
3. If green, run through `auto-promote.ps1 -DryRun`
4. Promote with `-Confirm`

Which option do you want to draft?
