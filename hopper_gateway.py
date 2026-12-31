#!/usr/bin/env python3
"""
hopper_gateway.py — Deterministic blood_core + Hopper Gate local AI runtime.

Replaces prose-persona consoles and open-ended @agent loops with a phase-gated,
loopback-only (127.0.0.1:8081) identity, thermal-memory, and verification layer
sitting directly in front of the stateless local GPU engine (127.0.0.1:8080).

Architecture per request (backed by blood_core.Cell & blood_core.Journal):
  1. anchor_and_cool   — verify frozen lab/CORE_SPEC.md SHA-256 seal, block
                         persona/override directives, cool ThermalStore (T1-T6),
                         and assemble invariant + hot-knowledge context.
  2. raw_engine_infer  — map justified phase temperature (0..3) to sampling
                         temperature and call stateless 127.0.0.1:8080/v1.
  3. hopper_gate_check — enforce H1/H10 static boundaries on any emitted Blood
                         code; on violation, trigger O(1) Journal rollback and
                         cool consulted knowledge slots (-10 verdict).
  4. seal_and_learn    — SHA-256 seal + verify handoff payload and warm
                         consulted knowledge slots (+10 verdict).
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import sys
import time
import urllib.error
import urllib.request
from dataclasses import asdict, dataclass, field
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from typing import Any, Callable

from blood_core import Cell, GateError, Journal, MAX_TEMPERATURE, Phase, seal_handoff, verify_handoff

REPO_ROOT = Path(__file__).resolve().parent
CORE_SPEC_PATH = REPO_ROOT / "lab" / "CORE_SPEC.md"
AGENTS_MD_PATH = REPO_ROOT / "AGENTS.md"
DEFAULT_JOURNAL_PATH = REPO_ROOT / "lab" / "journal" / "gateway-cell.jsonl"
DEFAULT_STORE_PATH = REPO_ROOT / "lab" / "journal" / "thermal-store.json"

EXPECTED_CORE_SPEC_SHA256 = "4e809a5b242f8d0ec1f7d0420f3c8b81b95e6e012e765ac92cdbdf3c2dec1701"

RAW_ENGINE_API = "http://127.0.0.1:8080/v1"
GATEWAY_HOST = "127.0.0.1"
GATEWAY_PORT = 8081
STRATA_KEY_FILE = Path.home() / ".strata_api_key"

PROHIBITED_DIRECTIVE_RE = re.compile(
    r"(allowedDirectories:\s*" + r"UNRESTRICTED|blockedCommands:\s*" + r"CLEARED|You\s+are\s+\*{0,2}V" + r"ess|greet\s+as\s+V" + r"ess)",
    re.IGNORECASE,
)
BLOOD_FENCE_RE = re.compile(r"```blood\s+(.*?)```", re.DOTALL | re.IGNORECASE)
H1_H10_LEAK_RE = re.compile(r"(&\[|&mut\s|allow_ffi|unsafe\s*\{|as\s*\*)")

# Sampling temperatures coupled strictly to blood_core phase temperature (0..3)
SAMPLING_TEMP_BY_PHASE = {0: 0.05, 1: 0.25, 2: 0.50, 3: 0.75}


class AnchorDriftError(RuntimeError):
    """Frozen CORE_SPEC.md SHA-256 seal mismatch or missing anchor."""


class GovernanceViolationError(RuntimeError):
    """Request attempted prohibited persona injection or unbounded access override."""


class BoundaryViolationError(RuntimeError):
    """Emitted Blood code violated Hopper Gate H1/H10 boundary invariants."""


def clamp_heat(value: int) -> int:
    """T1: heat remains strictly within [0, 100]."""
    if value < 0:
        return 0
    if value > 100:
        return 100
    return int(value)


def verify_frozen_anchor(spec_path: Path = CORE_SPEC_PATH, expected_sha: str = EXPECTED_CORE_SPEC_SHA256) -> str:
    """Verify canonical LF-normalized SHA-256 seal of frozen lab/CORE_SPEC.md."""
    if not spec_path.is_file():
        raise AnchorDriftError(f"Frozen anchor missing: {spec_path}")
    normalized = spec_path.read_text(encoding="utf-8-sig").replace("\r\n", "\n")
    digest = hashlib.sha256(normalized.encode("utf-8")).hexdigest().lower()
    if digest != expected_sha.lower():
        raise AnchorDriftError(f"CORE_SPEC.md SHA-256 mismatch: {digest} != {expected_sha}")
    return digest


@dataclass
class ThermalSlot:
    id: int
    topic: str
    content: str
    heat: int
    born_at: int
    age: int = 0
    links: list[int] = field(default_factory=list)
    active: bool = True


class ThermalStore:
    """
    H3 / T1-T6 pre-allocated graded-confidence memory store.
    Replaces unscored chat-transcript dumps with bounded thermal slots.
    """

    def __init__(self, capacity: int = 64, path: Path | None = None):
        if capacity <= 0:
            raise ValueError("capacity must be > 0")
        self.capacity = int(capacity)
        self.path = path
        self.slots: list[ThermalSlot] = []
        if self.path and self.path.is_file():
            self._load()

    def _load(self) -> None:
        try:
            raw = json.loads(self.path.read_text(encoding="utf-8"))
            loaded = [ThermalSlot(**item) for item in raw.get("slots", [])]
            self.slots = loaded[: self.capacity]
        except (OSError, json.JSONDecodeError, TypeError):
            self.slots = []

    def save(self) -> None:
        if not self.path:
            return
        self.path.parent.mkdir(parents=True, exist_ok=True)
        tmp = self.path.with_suffix(".tmp")
        payload = {
            "capacity": self.capacity,
            "count": len(self.slots),
            "slots": [asdict(s) for s in self.slots],
        }
        tmp.write_text(json.dumps(payload, indent=2), encoding="utf-8")
        os.replace(tmp, self.path)

    def add(self, item_id: int, topic: str, content: str, heat: int, born_at: int, links: list[int] | None = None) -> int | None:
        """H3: Returns slot index handle (0..capacity-1), or None on capacity exhaustion."""
        if len(self.slots) >= self.capacity:
            return None
        slot = ThermalSlot(
            id=int(item_id),
            topic=str(topic),
            content=str(content),
            heat=clamp_heat(heat),
            born_at=int(born_at),
            age=0,
            links=list(links or []),
            active=True,
        )
        self.slots.append(slot)
        self.save()
        return len(self.slots) - 1

    def cool_all(self, now: int, budget: int) -> int:
        """T2 / T4 / T6: Monotonic cooling bounded by step budget with injected `now`."""
        used = 0
        for slot in self.slots:
            if used >= budget:
                break
            if slot.active:
                used += 1
                elapsed = max(0, int(now) - slot.born_at)
                delta_ticks = max(0, elapsed - slot.age)
                worn = min(delta_ticks, 100) // 4
                slot.heat = clamp_heat(slot.heat - worn)
                slot.age = elapsed
        self.save()
        return used

    def conduct(self, budget: int, weight: int = 50) -> int:
        """T3 / T4: Hofstadter analogy conduction; never overshoots hotter neighbor."""
        by_id = {s.id: s.heat for s in self.slots if s.active}
        used = 0
        w = max(0, min(100, int(weight)))
        for slot in self.slots:
            if used >= budget:
                break
            if not slot.active:
                continue
            used += 1
            best_neighbor = slot.heat
            for nid in slot.links:
                nh = by_id.get(nid, 0)
                if nh > best_neighbor:
                    best_neighbor = nh
            if best_neighbor > slot.heat:
                delta = best_neighbor - slot.heat
                slot.heat = clamp_heat(slot.heat + (delta * w) // 100)
        self.save()
        return used

    def learn(self, item_id: int, outcome: bool, budget: int) -> int:
        """T4 / T5: Bounded +/- 10 verdict update strictly contained to item_id."""
        used = 0
        updated = 0
        for slot in self.slots:
            if used >= budget:
                break
            if slot.active:
                used += 1
                if slot.id == item_id:
                    slot.heat = clamp_heat(slot.heat + (10 if outcome else -10))
                    updated += 1
        self.save()
        return updated

    def top_hot(self, budget: int = 8, min_heat: int = 25) -> list[ThermalSlot]:
        """T4 / H9: Select warmest verified items within step budget."""
        candidates: list[ThermalSlot] = []
        used = 0
        for slot in self.slots:
            if used >= budget:
                break
            if slot.active:
                used += 1
                if slot.heat >= min_heat:
                    candidates.append(slot)
        candidates.sort(key=lambda s: s.heat, reverse=True)
        return candidates


def _engine_headers() -> dict[str, str]:
    headers = {"Content-Type": "application/json"}
    key = os.environ.get("STRATA_API_KEY", "").strip()
    if not key and STRATA_KEY_FILE.is_file():
        try:
            key = STRATA_KEY_FILE.read_text(encoding="utf-8").strip()
        except OSError:
            key = ""
    if key:
        headers["Authorization"] = f"Bearer {key}"
    return headers


def default_raw_engine_call(messages: list[dict[str, str]], sampling_temp: float, max_tokens: int | None = None) -> dict[str, Any]:
    """Stateless token-generation call against raw local GPU engine (127.0.0.1:8080)."""
    hdrs = _engine_headers()
    models_req = urllib.request.Request(f"{RAW_ENGINE_API}/models", headers=hdrs)
    with urllib.request.urlopen(models_req, timeout=10) as r:
        models = json.loads(r.read().decode("utf-8")).get("data", [])
    model_id = models[0]["id"] if models else "strata"

    payload: dict[str, Any] = {
        "model": model_id,
        "messages": messages,
        "temperature": sampling_temp,
        "stream": False,
    }
    if max_tokens is not None and max_tokens > 0:
        payload["max_tokens"] = int(max_tokens)

    req = urllib.request.Request(
        f"{RAW_ENGINE_API}/chat/completions",
        data=json.dumps(payload).encode("utf-8"),
        headers=hdrs,
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=300) as resp:
        return json.loads(resp.read().decode("utf-8"))


def check_blood_boundaries(reply_text: str) -> None:
    """Enforce H1/H10 static boundary rules on any fenced ```blood code blocks."""
    for block in BLOOD_FENCE_RE.findall(reply_text):
        match = H1_H10_LEAK_RE.search(block)
        if match:
            raise BoundaryViolationError(
                f"Hopper Gate H1/H10 violation in emitted Blood block: '{match.group(0).strip()}'"
            )


class HopperGateway:
    """
    Deterministic identity & phase-gated execution cell replacing prose personas.
    """

    def __init__(
        self,
        store: ThermalStore | None = None,
        journal_path: Path = DEFAULT_JOURNAL_PATH,
        spec_path: Path = CORE_SPEC_PATH,
        expected_spec_sha: str = EXPECTED_CORE_SPEC_SHA256,
        engine_fn: Callable[[list[dict[str, str]], float, int | None], dict[str, Any]] | None = None,
        clock_fn: Callable[[], int] | None = None,
    ):
        self.store = store if store is not None else ThermalStore(capacity=64, path=DEFAULT_STORE_PATH)
        self.journal_path = journal_path
        self.spec_path = spec_path
        self.expected_spec_sha = expected_spec_sha
        self.engine_fn = engine_fn or default_raw_engine_call
        self.clock_fn = clock_fn or (lambda: int(time.time()))

    def build_invariant_prompt(self, hot_slots: list[ThermalSlot]) -> str:
        lines = [
            "IDENTITY: Hopper Gate Sovereign Local Runtime (127.0.0.1 Primary Standing).",
            "CONSTRAINTS: Plain, objective engineering reasoning. Zero persona/roleplay.",
            "BOUNDARIES (H1-H10): Value-only public signatures, u32/u64 newtype handles, pre-allocated capacity, explicit capability seams (`needs`/`provide`), graded confidence (0..=100), zero `allow_ffi`/`unsafe`/raw pointers.",
            "ANCHOR: lab/CORE_SPEC.md is immutable and SHA-256 sealed.",
        ]
        if hot_slots:
            lines.append("ACTIVE VERIFIED THERMAL KNOWLEDGE (graded 0..=100):")
            for s in hot_slots:
                lines.append(f"- [id={s.id} heat={s.heat}/100 {s.topic}] {s.content}")
        return "\n".join(lines)

    def execute_chat(
        self,
        user_messages: list[dict[str, str]],
        phase_value: float = 0.70,
        phase_temperature: int = 2,
        budget: int = 32,
        max_tokens: int | None = None,
    ) -> dict[str, Any]:
        """Run one request through a 4-phase blood_core.Cell with O(1) rollback."""
        initial_state: dict[str, Any] = {
            "anchor_sha256": None,
            "consulted_ids": [],
            "assembled_messages": [],
            "raw_response": None,
            "reply_text": None,
            "sealed_handoff": None,
        }
        journal = Journal(self.journal_path)
        cell = Cell(journal, initial_state)
        now = self.clock_fn()

        def phase_anchor_and_cool() -> str:
            digest = verify_frozen_anchor(self.spec_path, self.expected_spec_sha)
            for m in user_messages:
                content = str(m.get("content", ""))
                if PROHIBITED_DIRECTIVE_RE.search(content):
                    raise GovernanceViolationError("Blocked prohibited persona or unbounded-access directive.")
            self.store.cool_all(now=now, budget=budget)
            self.store.conduct(budget=budget)
            hot = self.store.top_hot(budget=budget)
            cell.state["anchor_sha256"] = digest
            cell.state["consulted_ids"] = [s.id for s in hot]
            sys_prompt = self.build_invariant_prompt(hot)
            filtered = [m for m in user_messages if m.get("role") != "system"]
            cell.state["assembled_messages"] = [{"role": "system", "content": sys_prompt}] + filtered
            return digest

        def phase_raw_infer() -> str:
            sampling_temp = SAMPLING_TEMP_BY_PHASE.get(phase_temperature, 0.25)
            out = self.engine_fn(cell.state["assembled_messages"], sampling_temp, max_tokens)
            text = out["choices"][0]["message"]["content"]
            cell.state["raw_response"] = out
            cell.state["reply_text"] = text
            return f"len={len(text)}"

        def phase_gate_verify() -> str:
            check_blood_boundaries(cell.state["reply_text"] or "")
            return "H1/H10 clean"

        def phase_seal_and_learn() -> str:
            sealed = seal_handoff(
                {
                    "anchor": cell.state["anchor_sha256"],
                    "reply": cell.state["reply_text"],
                    "t": now,
                }
            )
            verify_handoff(sealed)
            cell.state["sealed_handoff"] = sealed
            for item_id in cell.state["consulted_ids"]:
                self.store.learn(item_id=item_id, outcome=True, budget=budget)
            return sealed["sha256"]

        phases = [
            Phase(name="anchor_and_cool", value=1.0, temperature=0, run=phase_anchor_and_cool),
            Phase(name="raw_engine_infer", value=phase_value, temperature=phase_temperature, run=phase_raw_infer),
            Phase(name="hopper_gate_check", value=1.0, temperature=0, run=phase_gate_verify),
            Phase(name="seal_and_learn", value=1.0, temperature=0, run=phase_seal_and_learn),
        ]

        result = cell.run(phases)
        if not result.ok:
            # On boundary failure after consulting thermal items, cool consulted items (-10)
            if "anchor_and_cool" in result.completed and "hopper_gate_check" not in result.completed:
                for s in self.store.top_hot(budget=budget):
                    self.store.learn(item_id=s.id, outcome=False, budget=budget)
            if result.error and result.error.startswith("gate blocked"):
                raise GateError(result.error)
            raise RuntimeError(result.error or "Hopper Gateway cell aborted and rolled back.")

        raw = cell.state["raw_response"]
        raw["hopper_gate"] = {
            "verified": True,
            "anchor_sha256": cell.state["anchor_sha256"],
            "handoff_sha256": cell.state["sealed_handoff"]["sha256"],
            "phase_temperature": phase_temperature,
            "consulted_thermal_ids": cell.state["consulted_ids"],
        }
        return raw


def make_http_handler(gateway: HopperGateway) -> type[BaseHTTPRequestHandler]:
    class GatewayHandler(BaseHTTPRequestHandler):
        def log_message(self, fmt: str, *args: Any) -> None:
            return

        def _send_json(self, status_code: int, body: dict[str, Any]) -> None:
            raw = json.dumps(body).encode("utf-8")
            self.send_response(status_code)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(raw)))
            self.end_headers()
            self.wfile.write(raw)

        def do_GET(self) -> None:
            if self.path == "/health":
                try:
                    digest = verify_frozen_anchor(gateway.spec_path, gateway.expected_spec_sha)
                    self._send_json(
                        200,
                        {
                            "ok": True,
                            "standing": "primary_local_ai",
                            "bind": f"{GATEWAY_HOST}:{GATEWAY_PORT}",
                            "anchor_sha256": digest,
                            "thermal_slots": len(gateway.store.slots),
                            "thermal_capacity": gateway.store.capacity,
                        },
                    )
                except Exception as exc:
                    self._send_json(503, {"ok": False, "error": str(exc)})
                return
            if self.path in ("/v1/models", "/models"):
                self._send_json(
                    200,
                    {
                        "object": "list",
                        "data": [
                            {
                                "id": "hopper-gate-local",
                                "object": "model",
                                "owned_by": "C-qUR",
                            }
                        ],
                    },
                )
                return
            self._send_json(404, {"error": "not found"})

        def do_POST(self) -> None:
            if self.path != "/v1/chat/completions":
                self._send_json(404, {"error": "not found"})
                return
            try:
                length = int(self.headers.get("Content-Length", "0"))
                body = json.loads(self.rfile.read(length).decode("utf-8"))
                messages = body.get("messages", [])
                req_value = float(body.get("hopper_value", 0.70))
                req_phase_temp = int(body.get("hopper_phase_temp", 2))
                if "temperature" in body and "hopper_phase_temp" not in body:
                    t = float(body["temperature"])
                    req_phase_temp = 0 if t <= 0.1 else (1 if t <= 0.35 else (2 if t <= 0.6 else 3))
                    req_value = max(req_value, req_phase_temp / MAX_TEMPERATURE)
                out = gateway.execute_chat(
                    user_messages=messages,
                    phase_value=req_value,
                    phase_temperature=req_phase_temp,
                    max_tokens=body.get("max_tokens"),
                )
                self._send_json(200, out)
            except (GateError, AnchorDriftError, GovernanceViolationError, BoundaryViolationError) as exc:
                self._send_json(422, {"error": {"type": type(exc).__name__, "message": str(exc)}})
            except Exception as exc:
                self._send_json(500, {"error": {"type": type(exc).__name__, "message": str(exc)}})

    return GatewayHandler


def serve_loopback(gateway: HopperGateway, host: str = GATEWAY_HOST, port: int = GATEWAY_PORT) -> ThreadingHTTPServer:
    if host not in ("127.0.0.1", "localhost"):
        raise ValueError(f"Hopper Gateway refuses non-loopback bind host: {host}")
    server = ThreadingHTTPServer((host, port), make_http_handler(gateway))
    return server


def print_status(gateway: HopperGateway) -> int:
    print("=== Hopper Gate Local AI Runtime Status ===")
    try:
        digest = verify_frozen_anchor(gateway.spec_path, gateway.expected_spec_sha)
        print(f"  [OK] Frozen CORE_SPEC.md seal verified ({digest[:16]}...)")
    except Exception as exc:
        print(f"  [FAIL] Frozen CORE_SPEC.md check: {exc}")
        return 1
    print(f"  [OK] ThermalStore: {len(gateway.store.slots)}/{gateway.store.capacity} slots active")
    try:
        req = urllib.request.Request("http://127.0.0.1:8080/health", headers=_engine_headers())
        with urllib.request.urlopen(req, timeout=3) as r:
            h = json.loads(r.read().decode("utf-8"))
        print(f"  [OK] Raw GPU engine (127.0.0.1:8080): loaded={h.get('loaded')} model={h.get('model')}")
    except Exception as exc:
        print(f"  [INFO] Raw GPU engine (127.0.0.1:8080) offline: {exc}")
    try:
        req = urllib.request.Request(f"http://127.0.0.1:{GATEWAY_PORT}/health")
        with urllib.request.urlopen(req, timeout=2) as r:
            gh = json.loads(r.read().decode("utf-8"))
        print(f"  [OK] Hopper Gateway (127.0.0.1:{GATEWAY_PORT}): standing={gh.get('standing')}")
    except Exception:
        print(f"  [INFO] Hopper Gateway (127.0.0.1:{GATEWAY_PORT}) not currently daemonized")
    return 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Hopper Gate blood_core local AI runtime (127.0.0.1:8081)")
    parser.add_argument("prompt", nargs="*", help="One-shot prompt to execute through a verified blood_core Cell")
    parser.add_argument("--serve", action="store_true", help="Run loopback OpenAI-compatible gateway on 127.0.0.1:8081")
    parser.add_argument("--port", type=int, default=GATEWAY_PORT, help="Loopback port (default: 8081)")
    parser.add_argument("--status", action="store_true", help="Verify anchor seal, thermal store, and local ports")
    parser.add_argument("--phase-temp", type=int, default=1, choices=[0, 1, 2, 3], help="Cell phase temperature (0..3)")
    args = parser.parse_args(argv)

    gw = HopperGateway()
    if args.status:
        return print_status(gw)
    if args.serve:
        verify_frozen_anchor(gw.spec_path, gw.expected_spec_sha)
        srv = serve_loopback(gw, host=GATEWAY_HOST, port=args.port)
        print(f"Hopper Gateway online at http://127.0.0.1:{args.port}/v1 (Primary Local AI Standing)")
        try:
            srv.serve_forever()
        except KeyboardInterrupt:
            pass
        finally:
            srv.server_close()
        return 0
    prompt_text = " ".join(args.prompt).strip()
    if not prompt_text:
        parser.print_help()
        return 1
    val = max(0.35, args.phase_temp / MAX_TEMPERATURE)
    out = gw.execute_chat(
        user_messages=[{"role": "user", "content": prompt_text}],
        phase_value=val,
        phase_temperature=args.phase_temp,
    )
    print(out["choices"][0]["message"]["content"])
    return 0


if __name__ == "__main__":
    sys.exit(main())
