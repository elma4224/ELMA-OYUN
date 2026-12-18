#!/usr/bin/env python3
"""MCP duman testi: sarmalayici -> run_project -> take_screenshot -> stop_project.

Kullanim (repo kokunden): python3 -I tools/mcp_smoke.py
"""
import json
import os
import queue
import re
import signal
import subprocess
import sys
import threading
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WRAPPER = os.path.join(ROOT, "tools", "godot-mcp.sh")
OVERALL_TIMEOUT = 180  # saniye; takilan sunucu CI'i kilitlemesin
CALL_TIMEOUT = 90
SETTLE_SECONDS = 4


def fail(msg):
    print("FAIL: " + msg, file=sys.stderr)
    return 1


def main():
    if not os.path.isfile(WRAPPER):
        return fail("sarmalayici bulunamadi: " + WRAPPER)

    deadline = time.monotonic() + OVERALL_TIMEOUT
    proc = subprocess.Popen(
        ["bash", WRAPPER],
        cwd=ROOT,
        stdin=subprocess.PIPE,
        stdout=subprocess.PIPE,
        stderr=subprocess.DEVNULL,
        text=True,
        start_new_session=True,  # sunucu + oyun ayni surec grubunda
    )
    lines = queue.Queue()

    def reader():
        for line in proc.stdout:
            lines.put(line)
        lines.put(None)

    threading.Thread(target=reader, daemon=True).start()
    next_id = [0]

    def send(msg):
        proc.stdin.write(json.dumps(msg) + "\n")
        proc.stdin.flush()

    def request(method, params, timeout=CALL_TIMEOUT):
        next_id[0] += 1
        rid = next_id[0]
        send({"jsonrpc": "2.0", "id": rid, "method": method, "params": params})
        limit = min(deadline, time.monotonic() + timeout)
        while True:
            remaining = limit - time.monotonic()
            if remaining <= 0:
                raise TimeoutError(method + " zaman asimi")
            try:
                line = lines.get(timeout=remaining)
            except queue.Empty:
                raise TimeoutError(method + " zaman asimi")
            if line is None:
                raise RuntimeError("sunucu kapandi")
            try:
                msg = json.loads(line)
            except ValueError:
                continue
            if msg.get("id") == rid:
                return msg

    def call(name, args):
        resp = request("tools/call", {"name": name, "arguments": args})
        if "error" in resp:
            raise RuntimeError("%s: %s" % (name, resp["error"]))
        result = resp["result"]
        if result.get("isError"):
            raise RuntimeError("%s isError: %s" % (name, json.dumps(result)[:500]))
        return result

    try:
        init = request("initialize", {
            "protocolVersion": "2025-06-18",
            "capabilities": {},
            "clientInfo": {"name": "mcp_smoke", "version": "1"},
        }, timeout=120)
        if "error" in init:
            return fail("initialize: %s" % init["error"])
        send({"jsonrpc": "2.0", "method": "notifications/initialized"})
        print("server:", init["result"].get("serverInfo"))

        call("run_project", {"projectPath": ROOT})
        print("run_project ok")
        time.sleep(SETTLE_SECONDS)

        shot = call("take_screenshot", {})
        texts = [c.get("text", "") for c in shot.get("content", []) if c.get("type") == "text"]
        blob = "\n".join(texts)
        if '"likelyBlank": false' not in re.sub(r'"likelyBlank"\s*:\s*', '"likelyBlank": ', blob):
            return fail("likelyBlank false degil: " + blob[:800])
        paths = re.findall(r'[^\s"\']+\.png', blob)
        print("screenshot:", paths[0] if paths else "(yol bulunamadi)")

        call("stop_project", {})
        print("stop_project ok")
        print("OK")
        return 0
    except Exception as exc:  # noqa: BLE001
        return fail(str(exc))
    finally:
        try:
            os.killpg(proc.pid, signal.SIGTERM)
        except OSError:
            pass
        try:
            proc.wait(timeout=5)
        except subprocess.TimeoutExpired:
            try:
                os.killpg(proc.pid, signal.SIGKILL)
            except OSError:
                pass


if __name__ == "__main__":
    sys.exit(main())
