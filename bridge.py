#!/usr/bin/env python3
"""
bridge.py - the Director <-> local LLM bridge.

your local models - and, through the AnythingLLM agent, have them really
run terminal commands:

  Lane 1 - "local":  the raw inference engine at http://127.0.0.1:8080/v1
                     (OpenAI-compatible, no auth - your Qwen model)

  Lane 2 - "agent":  the AnythingLLM agent at http://127.0.0.1:3001/api/v1
                     (workspace "blender-1" - its @agent carries the 25
                      desktop-commander tools, so commands asked of it are
                      genuinely executed here and real output comes back)

Usage:
  python bridge.py --status
  python bridge.py "summarize notes.txt"
  python bridge.py "run whoami and show the raw output" --via agent

Every exchange is appended to bridge-log.txt beside this script.
"""

import json
import os
import re
import sys
import urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
LOG_FILE = os.path.join(HERE, "bridge-log.txt")

LOCAL_API = "http://127.0.0.1:8080/v1"
AL_API = "http://127.0.0.1:3001/api/v1"
WORKSPACE = os.environ.get("BRIDGE_WORKSPACE", "blender-1")
STRATA_KEY_FILE = os.path.expanduser(r"~\.strata_api_key")


def _strata_headers():
    """Return Authorization header for the local Strata server if configured."""
    key = os.environ.get("STRATA_API_KEY", "").strip()
    if not key and os.path.exists(STRATA_KEY_FILE):
        try:
            with open(STRATA_KEY_FILE, "r", encoding="utf-8") as _f:
                key = _f.read().strip()
        except OSError:
            pass
    return {"Authorization": f"Bearer {key}"} if key else {}

# API key: never hardcoded. Resolution order:
#   1. BRIDGE_API_KEY environment variable
#   2. bridge-key.txt in this folder (gitignored, local-only)
KEY_FILE = os.path.join(HERE, "bridge-key.txt")
API_KEY = os.environ.get("BRIDGE_API_KEY")
if not API_KEY and os.path.exists(KEY_FILE):
    with open(KEY_FILE, "r", encoding="utf-8") as _f:
        API_KEY = _f.read().strip()
if not API_KEY:
    print("ERROR: no API key. Set BRIDGE_API_KEY or create bridge-key.txt "
          "beside this script. See README.")
    sys.exit(1)


def log(lane, prompt, result):
    try:
        with open(LOG_FILE, "a", encoding="utf-8") as f:
            f.write("=" * 60 + "\n")
            f.write(f"lane : {lane}\n")
            f.write(f"prompt: {prompt}\n")
            f.write(f"result: {result}\n\n")
    except OSError:
        pass


def strip_think(text):
    """Remove <think>...</think> blocks the local model likes to emit."""
    return re.sub(r"<think>.*?</think>\s*", "", text, flags=re.S).strip()


def _post(url, body_dict, headers=None, timeout=600):
    data = json.dumps(body_dict).encode("utf-8")
    req = urllib.request.Request(url, data=data, method="POST")
    req.add_header("Content-Type", "application/json")
    if headers:
        for k, v in headers.items():
            req.add_header(k, v)
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return json.load(r)


def chat_local(prompt, system=None, timeout=600):
    """Raw inference engine lane (port 8080, OpenAI-compatible)."""
    hdrs = _strata_headers()
    models_req = urllib.request.Request(LOCAL_API + "/models", headers=hdrs)
    models = json.load(urllib.request.urlopen(models_req, timeout=15)).get("data", [])
    if not models:
        return "ERROR: local engine (8080) is up but listed no models."
    model = models[0]["id"]
    messages = []
    if system:
        messages.append({"role": "system", "content": system})
    messages.append({"role": "user", "content": prompt})
    out = _post(LOCAL_API + "/chat/completions",
                {"model": model, "messages": messages, "stream": False},
                headers=hdrs,
                timeout=timeout)
    text = out["choices"][0]["message"]["content"]
    log("local", prompt, text)
    return f"[model: {model}]\n{text}"


def chat_agent(prompt, timeout=600):
    """
    AnythingLLM agent lane (port 3001). The @agent in this workspace has
    the desktop-commander tools, so a command you ask for is really run
    on this machine and the genuine output is returned.
    """
    out = _post(f"{AL_API}/workspace/{WORKSPACE}/chat",
                {"message": prompt, "mode": "chat"},
                headers={"Authorization": f"Bearer {API_KEY}"},
                timeout=timeout)
    text = strip_think(out.get("textResponse", ""))
    log("agent", prompt, text)
    return text


def status():
    print("=== bridge status ===")
    try:
        models_req = urllib.request.Request(LOCAL_API + "/models", headers=_strata_headers())
        models = json.load(urllib.request.urlopen(models_req, timeout=10)).get("data", [])
        print(f"local engine (8080): UP  - models: {[m.get('id') for m in models]}")
    except Exception as e:
        print(f"local engine (8080): DOWN - {e}")
    try:
        req = urllib.request.Request(
            AL_API + "/workspaces",
            headers={"Authorization": f"Bearer {API_KEY}"})
        with urllib.request.urlopen(req, timeout=10) as r:
            data = json.load(r)
        names = [w.get("name") for w in data.get("workspaces", [])]
        print(f"anythingllm  (3001): UP  - workspaces: {names}")
    except Exception as e:
        print(f"anythingllm  (3001): probe failed - {e}")
    print(f"agent target workspace: {WORKSPACE}")


if __name__ == "__main__":
    args = sys.argv[1:]
    if args == ["--status"]:
        status()
        sys.exit(0)
    via = "local"
    if "--via" in args:
        i = args.index("--via")
        via = args[i + 1].lower()
        args = args[:i] + args[i + 2:]
    prompt = " ".join(args).strip()
    if not prompt:
        print('usage: python bridge.py "your prompt" [--via local|agent]')
        print('       python bridge.py --status')
        sys.exit(1)
    try:
        if via == "agent":
            print(chat_agent(prompt))
        else:
            print(chat_local(prompt))
    except Exception as e:
        print(f"ERROR ({via} lane): {e}")
        sys.exit(1)
