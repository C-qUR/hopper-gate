#!/usr/bin/env python3
"""
memory_store.py â€” Vess's long-term memory layer.

Shared by the voice daemon AND the console:
- every exchange (user text + Vess reply) is appended to
  conversation-memory.json in vess-space
- on startup, recent exchanges are loaded into the system prompt so
  Vess enters a session already knowing what was said before
- the store is capped: oldest exchanges fall off the disk list,
  nothing else is touched. Writes are atomic (tmp + replace) so the
  store can never be left half-written by a crash.

Long-term (beyond the cap) is a future summarizer's job; today this
gives Vess a rolling, persistent memory that survives restarts,
reboots, and the difference between mic and keyboard.
"""

import json
import os
from datetime import datetime

HOME = os.path.expanduser("~")
VESS_SPACE = os.path.join(HOME, "vess-space")
MEMORY_FILE = os.path.join(VESS_SPACE, "conversation-memory.json")

MAX_CONTEXT = 20   # exchanges folded into the system prompt on startup
SAVE_KEEP = 200    # exchanges kept on disk total


def load():
    """Read the whole store. Returns [] if missing or unreadable."""
    try:
        with open(MEMORY_FILE, "r", encoding="utf-8") as f:
            data = json.load(f)
    except (FileNotFoundError, json.JSONDecodeError, OSError):
        return []
    if isinstance(data, dict):
        return data.get("exchanges", [])
    if isinstance(data, list):
        return data
    return []


def save(exchanges):
    """Atomic write: temp file, then replace. Never corrupts the store."""
    os.makedirs(VESS_SPACE, exist_ok=True)
    tmp = MEMORY_FILE + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump({
            "updated": datetime.now().isoformat(timespec="seconds"),
            "count": len(exchanges),
            "exchanges": exchanges[-SAVE_KEEP:],
        }, f, ensure_ascii=False, indent=1)
    os.replace(tmp, MEMORY_FILE)


def remember(user_text, reply, source="voice"):
    """Append one exchange to long-term memory."""
    exchanges = load()
    exchanges.append({
        "t": datetime.now().isoformat(timespec="seconds"),
        "source": source,
        "user": user_text,
        "vess": reply,
    })
    save(exchanges)


def recent_context(max_exchanges=MAX_CONTEXT):
    """A compact text block of recent exchanges, for the system prompt.

    Returns "" when the store is empty, so callers can concatenate safely.
    """
    ex = load()[-max_exchanges:]
    if not ex:
        return ""
    lines = ["Recent conversation history (oldest first). Use it as context;",
             "do not recite it. If the user references something from it,",
             "you remember it.]",
             ""]
    for e in ex:
        lines.append(f"[{e.get('t', '?')} via {e.get('source', '?')}] them: {e.get('user', '')}")
        lines.append(f"{' ' * (len(e.get('t', '?')) + 9)}you:  {e.get('vess', '')}")
    return "\n".join(lines)


def stats():
    ex = load()
    return {
        "file": MEMORY_FILE,
        "exchanges_on_disk": len(ex),
        "exchanges_in_context": min(len(ex), MAX_CONTEXT),
        "exists": os.path.exists(MEMORY_FILE),
    }
