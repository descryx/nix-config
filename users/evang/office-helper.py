#!/usr/bin/env python3
"""Restricted LibreOffice conversion helper for evang's OpenCode workspace."""

from __future__ import annotations

import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ALLOWED_FORMATS = {
    "docx": "docx:MS Word 2007 XML",
    "odt": "odt:writer8",
    "xlsx": "xlsx:Calc MS Excel 2007 XML",
    "ods": "ods:calc8",
    "pptx": "pptx:Impress MS PowerPoint 2007 XML",
    "odp": "odp:impress8",
    "pdf": "pdf",
    "html": "html",
    "txt": "txt",
}

USAGE = """Usage:
  opencode-office convert <input> <format> [output] [--force]
  opencode-office --help

Formats: docx, odt, xlsx, ods, pptx, odp, pdf, html, txt

Paths are relative to the workspace. Existing outputs are not overwritten
unless --force is given, and files open in LibreOffice are refused.
"""


class HelperError(Exception):
    pass


def is_within(path: Path, root: Path) -> bool:
    try:
        return os.path.commonpath([str(path), str(root)]) == str(root)
    except ValueError:
        return False


def display(path: Path, workspace: Path) -> str:
    try:
        return str(path.relative_to(workspace))
    except ValueError:
        return str(path)


def resolve_input(raw: str, workspace: Path) -> Path:
    candidate = Path(raw)
    if not candidate.is_absolute():
        candidate = workspace / candidate
    lexical = Path(os.path.normpath(str(candidate)))
    if not is_within(lexical, workspace):
        raise HelperError("input path is outside the workspace")
    try:
        resolved = candidate.resolve(strict=True)
    except FileNotFoundError:
        raise HelperError(f"input file does not exist: {raw}")
    except OSError as exc:
        raise HelperError(f"cannot resolve input path: {exc}")
    if not is_within(resolved, workspace):
        raise HelperError("input path escapes the workspace through a symlink")
    if not resolved.is_file():
        raise HelperError(f"input is not a regular file: {raw}")
    return resolved


def resolve_output(
    raw: str | None,
    fmt: str,
    input_path: Path,
    workspace: Path,
    force: bool,
) -> Path:
    if raw is None:
        candidate = input_path.with_suffix(f".{fmt}")
    else:
        candidate = Path(raw)
        if not candidate.is_absolute():
            candidate = workspace / candidate
    lexical = Path(os.path.normpath(str(candidate)))
    if not is_within(lexical, workspace):
        raise HelperError("output path is outside the workspace")
    if is_within(lexical, workspace / "eingang"):
        raise HelperError("eingang is read-only; write results to fertig")
    if lexical.suffix.lower() != f".{fmt}":
        raise HelperError(f"output filename must end in .{fmt}")
    try:
        parent = lexical.parent.resolve(strict=True)
    except FileNotFoundError:
        raise HelperError(
            f"output directory does not exist: {display(lexical.parent, workspace)}"
        )
    except OSError as exc:
        raise HelperError(f"cannot resolve output directory: {exc}")
    if not is_within(parent, workspace):
        raise HelperError("output directory escapes the workspace through a symlink")
    if not parent.is_dir():
        raise HelperError("output parent is not a directory")
    target = parent / lexical.name
    if is_within(target, workspace / "eingang"):
        raise HelperError("eingang is read-only; write results to fertig")
    if target == workspace:
        raise HelperError("refusing to write over the workspace directory")
    if target.is_symlink():
        raise HelperError("refusing to overwrite a symlink")
    if target.exists():
        if not target.is_file():
            raise HelperError("output path exists and is not a regular file")
        resolved_target = target.resolve(strict=True)
        if not is_within(resolved_target, workspace):
            raise HelperError("output path escapes the workspace")
        if not force:
            raise HelperError(
                "output already exists; choose another name or pass --force"
            )
    return target


def check_locks(paths: list[Path], workspace: Path) -> None:
    for path in paths:
        lock = path.parent / f".~lock.{path.name}#"
        if lock.exists():
            raise HelperError(
                f"{display(path, workspace)} looks open in LibreOffice "
                f"({lock.name} exists); close it and try again"
            )


def run_convert(
    input_arg: str,
    fmt: str,
    output_arg: str | None,
    force: bool,
    workspace: Path,
    soffice: str,
) -> int:
    input_path = resolve_input(input_arg, workspace)
    output_path = resolve_output(output_arg, fmt, input_path, workspace, force)
    if input_path == output_path:
        raise HelperError("input and output paths are the same file")
    check_locks([input_path, output_path], workspace)

    tools = workspace / ".tools"
    if tools.is_symlink():
        raise HelperError(".tools must not be a symlink")
    tools.mkdir(parents=True, exist_ok=True)
    if not is_within(tools.resolve(strict=True), workspace):
        raise HelperError(".tools escapes the workspace")

    temp_root = Path(tempfile.mkdtemp(prefix="convert-", dir=tools))
    try:
        profile = temp_root / "profile"
        outdir = temp_root / "out"
        home = temp_root / "home"
        for directory in (profile, outdir, home):
            directory.mkdir(parents=True, exist_ok=True)

        env = os.environ.copy()
        env["HOME"] = str(home)
        env["XDG_CONFIG_HOME"] = str(home / ".config")
        env["XDG_CACHE_HOME"] = str(home / ".cache")
        env["XDG_DATA_HOME"] = str(home / ".local/share")
        env["SAL_USE_VCLPLUGIN"] = "gen"

        command = [
            soffice,
            f"-env:UserInstallation={profile.as_uri()}",
            "--headless",
            "--nologo",
            "--nodefault",
            "--nofirststartwizard",
        ]
        suffix = input_path.suffix.lower()
        if suffix == ".csv":
            command.append("--infilter=CSV:44,34,76,1")
        elif suffix in (".html", ".htm"):
            # Load HTML as a normal Writer document, not Writer/Web, so ODT
            # and DOCX exports are regular text documents.
            command.append("--infilter=HTML (StarWriter)")
        command.extend(
            [
                "--convert-to",
                ALLOWED_FORMATS[fmt],
                "--outdir",
                str(outdir),
                str(input_path),
            ]
        )
        try:
            result = subprocess.run(
                command,
                cwd=str(workspace),
                env=env,
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
                text=True,
                timeout=120,
                check=False,
            )
        except subprocess.TimeoutExpired:
            raise HelperError("LibreOffice timed out after 120 seconds")
        except OSError as exc:
            raise HelperError(f"could not start LibreOffice: {exc}")

        produced = outdir / f"{input_path.stem}.{fmt}"
        if not produced.is_file():
            candidates = sorted(p for p in outdir.iterdir() if p.is_file())
            if len(candidates) == 1:
                produced = candidates[0]
            else:
                detail = (result.stderr or result.stdout or "").strip()
                if len(detail) > 1200:
                    detail = detail[-1200:]
                suffix = f": {detail}" if detail else ""
                raise HelperError(
                    f"LibreOffice did not create a .{fmt} file{suffix}"
                )
        if result.returncode != 0 and produced.stat().st_size == 0:
            detail = (result.stderr or result.stdout or "").strip()
            raise HelperError(f"LibreOffice conversion failed: {detail}")
        if produced.stat().st_size == 0:
            raise HelperError("LibreOffice created an empty output file")

        os.replace(produced, output_path)
        print(
            f"OK: converted {display(input_path, workspace)} -> "
            f"{display(output_path, workspace)} ({fmt})"
        )
        print(f"Output: {output_path}")
        print(
            f"Verified: {display(output_path, workspace)} exists, "
            f"{output_path.stat().st_size} bytes"
        )
        return 0
    finally:
        shutil.rmtree(temp_root, ignore_errors=True)


def main() -> int:
    if len(sys.argv) < 4:
        print(USAGE, file=sys.stderr)
        return 2
    workspace = Path(sys.argv[1]).resolve(strict=True)
    soffice = sys.argv[2]
    args = sys.argv[3:]

    if args == ["--help"] or args == ["-h"]:
        print(USAGE)
        return 0
    if not args or args[0] != "convert":
        print(USAGE, file=sys.stderr)
        return 2

    force = False
    positional: list[str] = []
    for arg in args[1:]:
        if arg in ("--help", "-h"):
            print(USAGE)
            return 0
        if arg == "--force":
            force = True
        elif arg.startswith("-"):
            print(f"Unknown option: {arg}\n{USAGE}", file=sys.stderr)
            return 2
        else:
            positional.append(arg)
    if len(positional) not in (2, 3):
        print(USAGE, file=sys.stderr)
        return 2

    input_arg, fmt_arg = positional[0], positional[1].lower().lstrip(".")
    output_arg = positional[2] if len(positional) == 3 else None
    if fmt_arg not in ALLOWED_FORMATS:
        print(
            f"Unsupported format: {fmt_arg}\n"
            f"Supported: {', '.join(sorted(ALLOWED_FORMATS))}",
            file=sys.stderr,
        )
        return 2

    try:
        return run_convert(input_arg, fmt_arg, output_arg, force, workspace, soffice)
    except HelperError as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
