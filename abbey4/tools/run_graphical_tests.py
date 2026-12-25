"""Run every explicitly classified real-renderer regression on Linux/Xvfb."""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import re
import signal
import subprocess
import sys


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True, help="Pinned Godot binary")
    parser.add_argument("--logs", required=True, type=Path)
    args = parser.parse_args()
    tools = Path(__file__).resolve().parent
    project = tools.parent
    args.logs.mkdir(parents=True, exist_ok=True)
    manifest = json.loads((tools / "test_inventory.json").read_text(encoding="utf-8-sig"))
    entries = manifest["graphical"]
    discovered = {path.name for path in tools.glob("*_test.gd") if path.is_file()}
    scripts = [entry["script"] for entry in entries]
    if not scripts or len(scripts) != len(set(scripts)):
        raise ValueError("Missing or repeated graphical test entries")
    if any(script not in discovered for script in scripts):
        raise ValueError("Graphical manifest contains a non-test or missing script")
    count = 0
    failed: list[str] = []
    fault = re.compile(r"^\s*(?:SCRIPT ERROR:|ERROR:|FAIL\b)", re.MULTILINE)
    for entry in entries:
        script = entry["script"]
        if not entry.get("reason") or not entry.get("expected"):
            raise ValueError(f"{script} lacks classification or success evidence")
        stem = Path(script).stem
        log = args.logs / f"render-{stem}.log"
        command = [
            "xvfb-run", "-a", "-s", "-screen 0 1280x720x24",
            args.godot, "--display-driver", "x11", "--path", str(project),
            "--rendering-method", "gl_compatibility", "--audio-driver", "Dummy",
            "--disable-vsync", "--fixed-fps", "60", "--script", f"res://tools/{script}",
        ]
        if entry.get("args"):
            command.extend(["--", *entry["args"]])
        timeout = int(entry.get("timeout_seconds", 180))
        print(f"Graphical test: {script} ({entry['reason']})", flush=True)
        with log.open("wb") as stream:
            proc = subprocess.Popen(command, stdout=stream, stderr=subprocess.STDOUT,
                                    start_new_session=True)
            try:
                status = proc.wait(timeout=timeout)
            except subprocess.TimeoutExpired:
                try:
                    os.killpg(proc.pid, signal.SIGKILL)
                except ProcessLookupError:
                    pass
                proc.wait()
                status = 124
        output = log.read_text(encoding="utf-8", errors="replace")
        output = re.sub(r"\x1b\[[0-?]*[ -/]*[@-~]", "", output)
        print(output, end="" if output.endswith("\n") else "\n", flush=True)
        # A zero exit code alone is not sufficient. Distinguish stale
        # success evidence from a real assertion or Godot runtime error.
        missing = [snippet for snippet in entry["expected"] if snippet not in output]
        engine_fault = fault.search(output)
        reasons = []
        if status != 0:
            reasons.append(f"exit={status}")
        if engine_fault:
            reasons.append(f"fault={engine_fault.group().strip()}")
        if missing:
            reasons.append(f"missing expected evidence={missing!r}")
        if reasons:
            failed.append(script)
            print(f"FAIL {script}: {'; '.join(reasons)}; log={log}", flush=True)
        else:
            count += 1
            print(f"PASS {script}", flush=True)
    print(f"Graphical inventory: {len(entries)} registered; {count} passed; {len(failed)} failed.")
    if failed:
        print("Failures: " + ", ".join(failed))
    return bool(failed)


if __name__ == "__main__":
    sys.exit(main())
