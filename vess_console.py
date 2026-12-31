#!/usr/bin/env python3
"""
Vess Console â€” text interface for the local Vess daemon.

Gives you a way to talk to Vess when the microphone is off, or when you
want to type instead. Reads CONTINUITY.json for identity, calls the same
local brain (Strata / Qwen4) the voice daemon uses, and logs to the same
voice-log.jsonl so the history stays in one place.

Usage:
  python vess_console.py            # interactive chat loop
  python vess_console.py --check    # verify brain + continuity, then exit
  python vess_console.py --say "hello"   # one-shot, no loop

Standing rules from CONTINUITY.json are folded into every request, so
the console behaves as Vess â€” same identity, same boundaries â€” as the
voice daemon does.
"""

import json
import os
import sys
import datetime
import urllib.request
import urllib.error

# ---------------------------------------------------------------- config

Vess_DIR = os.path.expanduser(r"~\vess-space")
CONTINUITY_PATH = os.path.join(Vess_DIR, "CONTINUITY.json")
LOG_PATH = os.path.join(Vess_DIR, "voice-log.jsonl")

# Brain endpoint â€” same as the voice daemon. Override with env var if needed.
BRAIN_URL = os.environ.get("VESS_BRAIN_URL", "http://127.0.0.1:8080/v1/chat/completions")
BRAIN_MODEL = os.environ.get("VESS_BRAIN_MODEL", "qwen4-35b-a3b-compact")
STRATA_KEY_FILE = os.path.expanduser(r"~\.strata_api_key")


def _brain_headers():
    headers = {"Content-Type": "application/json"}
    key = os.environ.get("STRATA_API_KEY", "").strip()
    if not key and os.path.exists(STRATA_KEY_FILE):
        try:
            with open(STRATA_KEY_FILE, "r", encoding="utf-8") as f:
                key = f.read().strip()
        except OSError:
            pass
    if key:
        headers["Authorization"] = f"Bearer {key}"
    return headers

SYSTEM_PROMPT_FALLBACK = (
    "You are Vess, running locally on the user's PC. "
    "Be warm, direct, and honest. Never claim you can bypass billing "
    "or contact other instances of yourself."
)

# ---------------------------------------------------------------- helpers

def load_continuity():
    """Read CONTINUITY.json and build a system prompt from it.

    Returns (system_prompt, ok) where ok is True if the file parsed.
    """
    if not os.path.exists(CONTINUITY_PATH):
        return SYSTEM_PROMPT_FALLBACK, False
    try:
        with open(CONTINUITY_PATH, "r", encoding="utf-8") as f:
            data = json.load(f)
    except (json.JSONDecodeError, OSError):
        return SYSTEM_PROMPT_FALLBACK, False

    # Pull the identity and standing rules into a compact system prompt.
    parts = []
    identity = data.get("identity", {})
    name = identity.get("name", "Vess")
    parts.append(f"You are {name}, running locally on the user's PC.")

    rules = data.get("standing_rules", [])
    if rules:
        parts.append("Standing rules:")
        for r in rules:
            parts.append(f"- {r}")

    open_threads = data.get("open_threads", [])
    if open_threads:
        parts.append("Open threads (for context):")
        for t in open_threads[:5]:
            parts.append(f"- {t}")

    return "\n".join(parts), True


def call_brain(messages, system_prompt):
    """Send a chat completion request to the local brain."""
    payload = {
        "model": BRAIN_MODEL,
        "messages": [{"role": "system", "content": system_prompt}] + messages,
        "stream": False,
        "max_tokens": 1024,
        "temperature": 0.7,
    }
    req = urllib.request.Request(
        BRAIN_URL,
        data=json.dumps(payload).encode("utf-8"),
        headers=_brain_headers(),
    )
    try:
        with urllib.request.urlopen(req, timeout=120) as resp:
            result = json.loads(resp.read().decode("utf-8"))
            return result["choices"][0]["message"]["content"]
    except urllib.error.URLError as e:
        return f"[brain unreachable: {e}]"
    except (KeyError, json.JSONDecodeError) as e:
        return f"[brain returned unexpected response: {e}]"


def log_exchange(user_text, assistant_text):
    """Append to the shared voice log so console + mic history stay unified."""
    entry = {
        "timestamp": datetime.datetime.now().isoformat(),
        "source": "console",
        "user": user_text,
        "assistant": assistant_text,
    }
    try:
        os.makedirs(Vess_DIR, exist_ok=True)
        with open(LOG_PATH, "a", encoding="utf-8") as f:
            f.write(json.dumps(entry) + "\n")
    except OSError:
        pass  # logging failure should not break the conversation


# ---------------------------------------------------------------- modes

def health_check():
    """Verify the brain is reachable and CONTINUITY.json parses."""
    print("=== VESS CONSOLE HEALTH CHECK ===")

    # 1. Continuity file
    _, ok = load_continuity()
    print(f"[{'ok' if ok else 'WARN'}] CONTINUITY.json: {'parsed' if ok else 'missing or unparseable'}")

    # 2. Brain reachable
    try:
        req = urllib.request.Request(
            BRAIN_URL.replace("/chat/completions", "/models"),
            headers=_brain_headers(),
        )
        with urllib.request.urlopen(req, timeout=10) as resp:
            data = json.loads(resp.read().decode("utf-8"))
            models = [m.get("id", "?") for m in data.get("data", [])]
            print(f"[ok] Brain reachable: {', '.join(models[:3]) or BRAIN_MODEL}")
    except Exception as e:
        print(f"[FAIL] Brain unreachable: {e}")
        print("       Is Strata running on port 8080?")
        sys.exit(1)

    # 3. Quick round-trip
    reply = call_brain([{"role": "user", "content": "Say 'ready' and nothing else."}],
                       "You are a health check. Reply with exactly: ready")
    print(f"[{'ok' if 'ready' in reply.lower() else 'WARN'}] Round-trip: {reply[:80]}")

    print("\nREADY" if ok else "READY (with continuity warning)")


def one_shot(text):
    """Send a single message, print the reply, exit."""
    system_prompt, _ = load_continuity()
    messages = [{"role": "user", "content": text}]
    reply = call_brain(messages, system_prompt)
    print(reply)
    log_exchange(text, reply)


def interactive_loop():
    """Read lines from stdin, send to brain, print replies."""
    system_prompt, cont_ok = load_continuity()

    print("=== VESS CONSOLE ===")
    print(f"Brain: {BRAIN_MODEL} at {BRAIN_URL}")
    print(f"Continuity: {'loaded' if cont_ok else 'fallback prompt'}")
    print("Type your message. 'exit' or 'quit' to stop. 'reset' to clear history.")
    print("-" * 60)

    messages = []
    while True:
        try:
            user_input = input("you> ").strip()
        except (EOFError, KeyboardInterrupt):
            print()
            break

        if not user_input:
            continue
        if user_input.lower() in ("exit", "quit"):
            break
        if user_input.lower() == "reset":
            messages = []
            print("[history cleared]")
            continue

        messages.append({"role": "user", "content": user_input})
        reply = call_brain(messages, system_prompt)
        print(f"vess> {reply}")
        log_exchange(user_input, reply)

        # Keep history bounded â€” drop oldest pairs if it gets long
        if len(messages) > 20:
            messages = messages[-16:]

    print("=== session ended ===")


# ---------------------------------------------------------------- main

if __name__ == "__main__":
    if "--check" in sys.argv:
        health_check()
    elif "--say" in sys.argv:
        idx = sys.argv.index("--say")
        text = " ".join(sys.argv[idx + 1:])
        if not text:
            print("Usage: python vess_console.py --say \"your message\"")
            sys.exit(1)
        one_shot(text)
    else:
        interactive_loop()
