#!/usr/bin/env python3
"""Consent-gated, look-only screenshot helper for evang's OpenCode workspace."""

from __future__ import annotations

import json
import os
import re
import subprocess
import sys
import time
from pathlib import Path

USAGE = """Usage:
  opencode-look                         capture the whole screen
  opencode-look list                    list open windows
  opencode-look window <app or title>   capture one matching window
  opencode-look window-id <exact-id>    capture one window by ID
  opencode-look --help

Every call asks for confirmation first; Nein is the default.
Screenshots are saved only to .tools/look/screen.png in the workspace.
"""

WINDOW_ID_RE = re.compile(
    r"^\{?[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-"
    r"[0-9a-fA-F]{4}-[0-9a-fA-F]{12}\}?$"
)

LIST_WINDOWS_SCRIPT = r"""
var result = [];
var windows = workspace.windowList();
for (var i = 0; i < windows.length; i++) {
    var w = windows[i];
    var caption = "";
    var app = "";
    var name = "";
    try { caption = String(w.caption || ""); } catch (e) {}
    try { app = String(w.resourceClass || ""); } catch (e) {}
    try { name = String(w.resourceName || ""); } catch (e) {}
    if (!caption && !app && !name) {
        continue;
    }
    result.push({
        id: String(w.internalId),
        app: app,
        name: name,
        caption: caption,
        minimized: !!w.minimized
    });
}
output_result(JSON.stringify(result));
"""


class HelperError(Exception):
    pass


class UsageError(Exception):
    pass


def clean(value: object) -> str:
    return " ".join(str(value or "").split())


def format_window(window: dict) -> str:
    parts = [f"id={window['id']}"]
    if window.get("app"):
        parts.append(f"app={clean(window['app'])}")
    if window.get("name") and window.get("name") != window.get("app"):
        parts.append(f"name={clean(window['name'])}")
    if window.get("caption"):
        parts.append(f'title="{clean(window["caption"])}"')
    if window.get("minimized"):
        parts.append("minimized")
    return "- " + " ".join(parts)


def print_windows(windows: list[dict], heading: str) -> None:
    print(heading)
    if not windows:
        print("  (none)")
        return
    for window in windows[:100]:
        print("  " + format_window(window))
    if len(windows) > 100:
        print(f"  ... and {len(windows) - 100} more")


def parse_args(args: list[str]) -> tuple[str, str | None]:
    if not args:
        return ("full", None)
    if args in (["--help"], ["-h"]):
        return ("help", None)
    if args == ["list"]:
        return ("list", None)
    if args[0] == "window":
        pattern = " ".join(args[1:]).strip()
        if not pattern:
            raise UsageError("window needs an app name or window title")
        if len(pattern) > 200:
            raise UsageError("window search text is too long")
        return ("window", pattern)
    if len(args) == 2 and args[0] == "window-id":
        window_id = args[1]
        if not WINDOW_ID_RE.fullmatch(window_id):
            raise UsageError("window-id needs one exact window ID from list")
        return ("window-id", window_id)
    raise UsageError("unknown arguments")


def setup(workspace_arg: str) -> tuple[Path, Path]:
    workspace = Path(workspace_arg)
    if (
        not workspace.is_absolute()
        or workspace.is_symlink()
        or not workspace.is_dir()
        or Path(os.path.realpath(workspace)) != workspace
    ):
        raise HelperError("workspace is unavailable")

    tools = workspace / ".tools"
    look_dir = tools / "look"
    for path in (tools, look_dir):
        if path.is_symlink():
            raise HelperError("refusing symlinked .tools/look")
        if path.exists() and not path.is_dir():
            raise HelperError(".tools/look is not a directory")

    os.umask(0o077)
    look_dir.mkdir(parents=True, exist_ok=True)
    os.chmod(tools, 0o700)
    os.chmod(look_dir, 0o700)

    shot = look_dir / "screen.png"
    if shot.is_symlink() or shot.exists():
        if shot.is_dir() and not shot.is_symlink():
            raise HelperError("screen.png is a directory")
        shot.unlink()
    return workspace, shot


def ask_permission(confirm: str) -> None:
    try:
        result = subprocess.run([confirm], timeout=120, check=False)
    except subprocess.TimeoutExpired:
        raise HelperError("permission denied or timed out; no screenshot was taken")
    except OSError as exc:
        raise HelperError(f"confirmation dialog could not start: {exc}")
    if result.returncode != 0:
        raise HelperError("permission denied; no screenshot was taken")


def run_kdotool(kdotool: str, script: str, quiet: bool = False) -> list[str]:
    try:
        result = subprocess.run(
            [kdotool, "kwinscript", "--inline", script],
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
            timeout=10,
            check=False,
        )
    except subprocess.TimeoutExpired:
        raise HelperError("KWin window query timed out")
    except OSError as exc:
        raise HelperError(f"could not run kdotool: {exc}")
    if result.returncode != 0:
        if quiet:
            return []
        detail = clean(result.stderr or result.stdout)
        if len(detail) > 300:
            detail = detail[-300:]
        suffix = f": {detail}" if detail else ""
        raise HelperError(f"KWin window query failed{suffix}")
    return [line for line in result.stdout.splitlines() if line.strip()]


def list_windows(kdotool: str) -> list[dict]:
    lines = run_kdotool(kdotool, LIST_WINDOWS_SCRIPT)
    if not lines:
        raise HelperError("KWin returned no window list")
    try:
        windows = json.loads(lines[-1])
    except json.JSONDecodeError:
        raise HelperError("KWin returned an invalid window list")
    if not isinstance(windows, list):
        raise HelperError("KWin returned an invalid window list")
    clean_windows = []
    for window in windows:
        if not isinstance(window, dict):
            continue
        window_id = str(window.get("id", ""))
        if not WINDOW_ID_RE.fullmatch(window_id):
            continue
        clean_windows.append(
            {
                "id": window_id,
                "app": clean(window.get("app")),
                "name": clean(window.get("name")),
                "caption": clean(window.get("caption")),
                "minimized": bool(window.get("minimized")),
            }
        )
    return clean_windows


def activation_script(window_id: str) -> str:
    return f"""
var target = {json.dumps(window_id)};
var previous = workspace.activeWindow
    ? String(workspace.activeWindow.internalId)
    : "";
var found = false;
var windows = workspace.windowList();
for (var i = 0; i < windows.length; i++) {{
    var w = windows[i];
    if (String(w.internalId) === target) {{
        if (w.minimized) {{
            w.minimized = false;
        }}
        workspace.raiseWindow(w);
        workspace.activeWindow = w;
        found = true;
        break;
    }}
}}
if (!found) {{
    output_error("window not found");
}} else {{
    output_result(previous);
}}
"""


def activate_window(kdotool: str, window_id: str, quiet: bool = False) -> str:
    lines = run_kdotool(kdotool, activation_script(window_id), quiet=quiet)
    if not lines:
        return ""
    return lines[-1].strip()


def screenshot(
    spectacle: str,
    shot: Path,
    *,
    active_window: bool,
    kdotool: str | None = None,
    window_id: str | None = None,
) -> None:
    previous = ""
    if active_window and kdotool and window_id:
        previous = activate_window(kdotool, window_id)
        time.sleep(0.35)

    try:
        command = [spectacle, "--background", "--nonotify"]
        command.append("--activewindow" if active_window else "--fullscreen")
        command.extend(["--output", str(shot)])
        try:
            result = subprocess.run(
                command,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                timeout=30,
                check=False,
            )
        except subprocess.TimeoutExpired:
            raise HelperError("screenshot timed out")
        except OSError as exc:
            raise HelperError(f"could not run Spectacle: {exc}")
        if result.returncode != 0:
            raise HelperError("screenshot failed")

        for _ in range(50):
            if shot.exists():
                break
            time.sleep(0.2)

        if shot.is_symlink() or not shot.is_file() or shot.stat().st_size == 0:
            raise HelperError("screenshot was not created")
        with shot.open("rb") as handle:
            signature = handle.read(8)
        if signature != b"\x89PNG\r\n\x1a\n":
            raise HelperError("screenshot is not a PNG file")
        os.chmod(shot, 0o600)
    except HelperError:
        if shot.is_symlink() or shot.is_file():
            shot.unlink(missing_ok=True)
        raise
    finally:
        if previous and previous != window_id:
            try:
                time.sleep(0.1)
                activate_window(kdotool or "", previous, quiet=True)
            except Exception:
                pass


def main() -> int:
    if len(sys.argv) < 5:
        print("opencode-look: helper configuration is missing", file=sys.stderr)
        return 2

    workspace_arg, confirm, spectacle, kdotool = sys.argv[1:5]
    args = sys.argv[5:]

    try:
        mode, value = parse_args(args)
    except UsageError as exc:
        print(f"opencode-look: {exc}\n{USAGE}", file=sys.stderr)
        return 2

    if mode == "help":
        print(USAGE)
        return 0

    try:
        workspace, shot = setup(workspace_arg)
        ask_permission(confirm)

        if mode == "full":
            screenshot(spectacle, shot, active_window=False)
        elif mode == "list":
            windows = list_windows(kdotool)
            print_windows(windows, "Open windows:")
            print("No screenshot taken.")
            return 0
        elif mode == "window":
            assert value is not None
            windows = list_windows(kdotool)
            tokens = value.lower().split()
            matches = [
                window
                for window in windows
                if all(
                    token
                    in " ".join(
                        [window["app"], window["name"], window["caption"]]
                    ).lower()
                    for token in tokens
                )
            ]
            if not matches:
                print_windows(windows, f'No window matches "{clean(value)}". Open windows:')
                print("No screenshot taken.")
                return 0
            if len(matches) > 1:
                print_windows(matches, f'Multiple windows match "{clean(value)}":')
                print("Choose one with: opencode-look window-id <id>")
                print("No screenshot taken.")
                return 0
            target = matches[0]
            screenshot(
                spectacle,
                shot,
                active_window=True,
                kdotool=kdotool,
                window_id=target["id"],
            )
            print(f"Captured window: {format_window(target).removeprefix('- ')}")
        else:
            assert value is not None
            windows = list_windows(kdotool)
            target = next((window for window in windows if window["id"] == value), None)
            if target is None:
                print(
                    f'Window id {value} was not found. No screenshot taken. '
                    "Use opencode-look list to see open windows."
                )
                return 0
            screenshot(
                spectacle,
                shot,
                active_window=True,
                kdotool=kdotool,
                window_id=target["id"],
            )
            print(f"Captured window: {format_window(target).removeprefix('- ')}")

        print("Screenshot saved: .tools/look/screen.png")
        return 0
    except HelperError as exc:
        print(f"opencode-look: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
