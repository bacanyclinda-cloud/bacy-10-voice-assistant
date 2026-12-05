#!/usr/bin/env python3
"""Local/self-hosted BACY-10 agent launcher. No cloud creation or quota rotation.

Run from a host you control after the existing source builder and uv lock/sync.
Credentials must be injected via the host's secret store or environment.
"""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
from urllib.parse import urlsplit

REQUIRED = ("LIVEKIT_URL", "LIVEKIT_API_KEY", "LIVEKIT_API_SECRET", "GOOGLE_API_KEY")

def validate_config(env, expected_url):
    missing = [name for name in REQUIRED if not env.get(name, "").strip()]
    if missing:
        raise ValueError("Missing configuration: " + ", ".join(missing))
    actual = env["LIVEKIT_URL"]
    for url in (actual, expected_url):
        parsed = urlsplit(url)
        if (parsed.scheme != "wss" or not parsed.hostname or parsed.username
                or parsed.password or parsed.query or parsed.fragment
                or parsed.path not in ("", "/")):
            raise ValueError("LiveKit URL must be a secure WebSocket origin")
    if actual.rstrip("/") != expected_url.rstrip("/"):
        raise ValueError("LiveKit project mismatch; refusing to start")
    return True

def self_test():
    env = dict(LIVEKIT_URL="wss://example.test", LIVEKIT_API_KEY="test",
               LIVEKIT_API_SECRET="test", GOOGLE_API_KEY="test")
    assert validate_config(env, "wss://example.test")
    for change, expected in [
        ({"LIVEKIT_URL": "wss://other.test"}, "wss://example.test"),
        ({"LIVEKIT_URL": "ws://example.test"}, "ws://example.test"),
        ({"LIVEKIT_URL": "wss://user:pass@example.test"}, "wss://user:pass@example.test"),
        ({"GOOGLE_API_KEY": ""}, "wss://example.test"),
    ]:
        try:
            validate_config(dict(env, **change), expected)
        except ValueError:
            continue
        raise AssertionError("Invalid configuration was accepted")
    print("5 configuration checks passed (no network or real credentials)")

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project-url", help="Independently verified LiveKit origin")
    parser.add_argument("--source", default="build/BACY10-LIVEKIT-FULL-SOURCE/agent")
    parser.add_argument("--start", action="store_true", help="Explicitly start the agent; may consume provider usage")
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    if args.self_test:
        self_test()
        return
    if not args.project_url:
        parser.error("--project-url is required")
    try:
        validate_config(os.environ, args.project_url)
    except ValueError as exc:
        parser.exit(2, str(exc) + "\n")
    source = Path(args.source).resolve()
    for name in ("src/agent.py", "pyproject.toml", "uv.lock"):
        if not (source / name).is_file():
            parser.exit(2, "Generated agent missing " + name + "\n")
    if not shutil.which("uv"):
        parser.exit(2, "uv is not installed\n")
    print("Local configuration passed; remote authentication, quota and model access are NOT verified.")
    if not args.start:
        return
    # Keep the existing agent, prompts, memory integration and Gemini configuration.
    # Do not create or deploy a managed LiveKit agent. No automatic account switching.
    raise SystemExit(subprocess.call(
        ["uv", "run", "--locked", "python", "src/agent.py", "start"],
        cwd=source, env=os.environ.copy(),
    ))

if __name__ == "__main__":
    main()
