#!/usr/bin/env python3
"""Convert text typed with the wrong keyboard layout between German and Russian.

The maps are physical-key based: they were generated from xkeyboard-config 2.47
via libxkbcommon 1.13.1, mapping the character each key produces in the German
layout to the character the same key produces in the Russian layout (the
"winkeys" default of xkeyboard-config) and back, for the normal and shift level.

Usage without arguments: convert the clipboard (press Ctrl+C first) and leave
the result there for Ctrl+V.

With --paste (the Plasma hotkey): copy the focused app's current selection with
a synthetic Ctrl+C, convert it, and paste the result in place. That works the
same for mouse selections and keyboard selections such as Ctrl+A, because it
does not rely on the Wayland PRIMARY selection. A short debounce stops a held
shortcut from pasting repeatedly.

Only the standard de/ru layouts are covered. Variants (ru phonetic, de
nodeadkeys, ...) would need a regenerated table.
"""

import argparse
import os
import subprocess
import sys
import time

# German character -> Russian character on the same physical key.
DE_TO_RU = {
    '#': '\\', '$': ';', '&': ':', "'": '/', '(': '*', ')': '(', '*': 'Ъ', '+': 'ъ', ',': 'б',
    '-': '.', '.': 'ю', '/': '?', ':': 'Ю', ';': 'Б', '<': '/', '=': ')', '>': '|', '?': '_',
    'A': 'Ф', 'B': 'И', 'C': 'С', 'D': 'В', 'E': 'У', 'F': 'А', 'G': 'П', 'H': 'Р', 'I': 'Ш',
    'J': 'О', 'K': 'Л', 'L': 'Д', 'M': 'Ь', 'N': 'Т', 'O': 'Щ', 'P': 'З', 'Q': 'Й', 'R': 'К',
    'S': 'Ы', 'T': 'Е', 'U': 'Г', 'V': 'М', 'W': 'Ц', 'X': 'Ч', 'Y': 'Я', 'Z': 'Н', '_': ',',
    'a': 'ф', 'b': 'и', 'c': 'с', 'd': 'в', 'e': 'у', 'f': 'а', 'g': 'п', 'h': 'р', 'i': 'ш',
    'j': 'о', 'k': 'л', 'l': 'д', 'm': 'ь', 'n': 'т', 'o': 'щ', 'p': 'з', 'q': 'й', 'r': 'к',
    's': 'ы', 't': 'е', 'u': 'г', 'v': 'м', 'w': 'ц', 'x': 'ч', 'y': 'я', 'z': 'н', '§': '№',
    '°': 'Ё', 'Ä': 'Э', 'Ö': 'Ж', 'Ü': 'Х', 'ß': '-', 'ä': 'э', 'ö': 'ж', 'ü': 'х',
}

# Russian character -> German character on the same physical key.
RU_TO_DE = {
    '(': ')', ')': '=', '*': '(', ',': '_', '-': 'ß', '.': '-', '/': '<', ':': '&', ';': '$',
    '?': '/', '\\': '#', '_': '?', '|': '>', 'Ё': '°', 'А': 'F', 'Б': ';', 'В': 'D', 'Г': 'U',
    'Д': 'L', 'Е': 'T', 'Ж': 'Ö', 'З': 'P', 'И': 'B', 'Й': 'Q', 'К': 'R', 'Л': 'K', 'М': 'V',
    'Н': 'Z', 'О': 'J', 'П': 'G', 'Р': 'H', 'С': 'C', 'Т': 'N', 'У': 'E', 'Ф': 'A', 'Х': 'Ü',
    'Ц': 'W', 'Ч': 'X', 'Ш': 'I', 'Щ': 'O', 'Ъ': '*', 'Ы': 'S', 'Ь': 'M', 'Э': 'Ä', 'Ю': ':',
    'Я': 'Y', 'а': 'f', 'б': ',', 'в': 'd', 'г': 'u', 'д': 'l', 'е': 't', 'ж': 'ö', 'з': 'p',
    'и': 'b', 'й': 'q', 'к': 'r', 'л': 'k', 'м': 'v', 'н': 'z', 'о': 'j', 'п': 'g', 'р': 'h',
    'с': 'c', 'т': 'n', 'у': 'e', 'ф': 'a', 'х': 'ü', 'ц': 'w', 'ч': 'x', 'ш': 'i', 'щ': 'o',
    'ъ': '+', 'ы': 's', 'ь': 'm', 'э': 'ä', 'ю': '.', 'я': 'y', '№': '§',
}


def is_cyrillic(ch):
    return "Ѐ" <= ch <= "ӿ"


def is_latin(ch):
    return ("a" <= ch <= "z") or ("A" <= ch <= "Z")


def translate(text, mapping):
    return "".join(mapping.get(ch, ch) for ch in text)


def convert(text):
    """Return (converted_text, direction) where direction is None if nothing to do."""
    cyrillic = sum(1 for ch in text if is_cyrillic(ch))
    latin = sum(1 for ch in text if is_latin(ch))
    if cyrillic == 0 and latin == 0:
        return text, None
    if cyrillic >= latin:
        return translate(text, RU_TO_DE), "RU→DE"
    return translate(text, DE_TO_RU), "DE→RU"


def run(cmd, input_text=None):
    return subprocess.run(cmd, input=input_text, capture_output=True, text=True, check=False)


def write_clipboard(text):
    # wl-copy forks a background owner that inherits the pipes. With
    # capture_output=True subprocess waits for those pipes to close and blocks
    # until the clipboard is replaced, so detach it from our stdio instead.
    return subprocess.run(
        ["wl-copy"],
        input=text,
        text=True,
        check=False,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )


def runtime_file(name):
    return os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), name)


def get_layout():
    """Current KWin layout index, or None if the D-Bus interface is missing."""
    result = run(
        [
            "busctl",
            "--user",
            "call",
            "org.kde.keyboard",
            "/Layouts",
            "org.kde.KeyboardLayouts",
            "getLayout",
        ]
    )
    if result.returncode != 0:
        debug(f"getLayout failed: {result.stderr.strip()!r}")
        return None
    parts = result.stdout.split()
    if parts and parts[-1].isdigit():
        return int(parts[-1])
    return None


def set_layout(index):
    result = run(
        [
            "busctl",
            "--user",
            "call",
            "org.kde.keyboard",
            "/Layouts",
            "org.kde.KeyboardLayouts",
            "setLayout",
            "u",
            str(index),
        ]
    )
    if result.returncode != 0:
        debug(f"setLayout {index} failed: {result.stderr.strip()!r}")
        return False
    return True


def debug(message):
    now = time.time()
    stamp = time.strftime("%H:%M:%S", time.localtime(now)) + f".{int((now % 1) * 1000):03d}"
    try:
        with open(runtime_file("layout-fix.log"), "a", encoding="utf-8") as log:
            log.write(f"{stamp} {message}\n")
    except OSError:
        pass


def millis(start):
    return int((time.monotonic() - start) * 1000)


class Dotool:
    """One dotool process for copy and paste, so the virtual device is set up once."""

    KEY_LEFTCTRL = 29
    KEY_LEFTALT = 56
    KEY_LEFTSHIFT = 42
    KEY_C = 46
    KEY_V = 47

    def __init__(self):
        pipe = os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "dotool-pipe")
        env = os.environ.copy()
        env["DOTOOL_PIPE"] = pipe
        if os.path.exists(pipe):
            command = ["dotoolc"]
            self.backend = "dotoolc"
        else:
            command = ["dotool"]
            self.backend = "dotool"
        self.proc = subprocess.Popen(
            command,
            stdin=subprocess.PIPE,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.PIPE,
            text=True,
            bufsize=1,
            env=env,
        )

    def send(self, *actions):
        for action in actions:
            self.proc.stdin.write(action + "\n")
        self.proc.stdin.flush()

    def close(self):
        if self.proc.poll() is None:
            try:
                self.proc.stdin.close()
            except OSError:
                pass
            try:
                self.proc.wait(timeout=2)
            except subprocess.TimeoutExpired:
                self.proc.kill()
                self.proc.wait()
        error = ""
        if self.proc.stderr:
            error = self.proc.stderr.read().strip()
        return self.proc.returncode, error


def wait_for_clipboard_change(before, timeout=0.8):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        text = read_clipboard()
        if text and text != before:
            return text
        time.sleep(0.02)
    return None


def wait_for_clipboard(text, timeout=0.4):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        if read_clipboard() == text:
            return True
        time.sleep(0.02)
    return False


def read_clipboard():
    result = run(["wl-paste", "--no-newline"])
    if result.returncode != 0:
        return ""
    return result.stdout


def debounced():
    """True if a conversion ran less than 1.2 s ago (key repeat guard)."""
    path = runtime_file("layout-fix-last")
    now = time.time()
    try:
        with open(path, encoding="utf-8") as state:
            last = float(state.read())
    except (OSError, ValueError):
        last = 0.0
    if now - last < 1.2:
        return True
    try:
        with open(path, "w", encoding="utf-8") as state:
            state.write(str(now))
    except OSError:
        pass
    return False


def notify(message):
    run(["notify-send", "-a", "Layout-Fix", "-t", "2500", "Layout-Fix", message])


def preview(text):
    one_line = " ".join(text.split())
    return one_line if len(one_line) <= 60 else one_line[:57] + "..."


def clipboard_mode(paste_after):
    try:
        open(runtime_file("layout-fix.log"), "w", encoding="utf-8").close()
    except OSError:
        pass

    if not paste_after:
        text = read_clipboard()
        if not text:
            debug("clipboard empty")
            notify("Zwischenablage ist leer")
            return 0
        debug(f"clipboard {len(text)} chars: {preview(text)!r}")
        converted, direction = convert(text)
        if direction is None:
            debug("no letters to convert")
            notify("Kein Text zum Umwandeln")
            return 0
        debug(f"{direction} -> {preview(converted)!r}")
        if write_clipboard(converted).returncode != 0:
            notify("Konnte die Zwischenablage nicht schreiben")
            return 1
        debug(f"clipboard now {preview(read_clipboard())!r}")
        notify(f"{direction} in der Zwischenablage: {preview(converted)}")
        return 0

    if debounced():
        debug("debounced")
        return 0

    start = time.monotonic()
    dotool = Dotool()
    debug(f"injector {dotool.backend}")
    before = read_clipboard()

    # Apps match Ctrl+C/Ctrl+V by keysym, not keycode. With the Russian layout
    # active, physical C/V are с/м, so the app would not copy or paste. Do the
    # synthetic keys with the German layout and restore the original afterwards.
    layout = get_layout()
    debug(f"layout {layout}")
    switched = False
    if layout is not None and layout != 0:
        debug(f"layout {layout} -> 0 for copy/paste")
        switched = set_layout(0)

    pasted = False
    try:
        # Release the hotkey modifiers instead of sleeping for them, then copy.
        dotool.send(
            f"keyup k:{Dotool.KEY_LEFTALT}",
            f"keyup k:{Dotool.KEY_LEFTCTRL}",
            f"keyup k:{Dotool.KEY_LEFTSHIFT}",
            f"key ctrl+k:{Dotool.KEY_C}",
        )
        debug(f"copy sent at {millis(start)} ms")

        text = wait_for_clipboard_change(before)
        if text is None:
            debug(f"no new selection at {millis(start)} ms (layout {layout})")
            notify("Keine neue Auswahl kopiert")
            return 0
        debug(f"copied {len(text)} chars at {millis(start)} ms: {preview(text)!r}")

        converted, direction = convert(text)
        if direction is None:
            debug("no letters to convert")
            notify("Kein Text zum Umwandeln")
            return 0
        debug(f"{direction} -> {preview(converted)!r}")

        if write_clipboard(converted).returncode != 0:
            notify("Konnte die Zwischenablage nicht schreiben")
            return 1
        if not wait_for_clipboard(converted):
            debug(f"clipboard read-back failed at {millis(start)} ms")
            notify("Konnte die Zwischenablage nicht schreiben")
            return 1
        debug(f"clipboard ready at {millis(start)} ms")

        dotool.send(f"key ctrl+k:{Dotool.KEY_V}")
        # Let KWin and the app process the paste before the layout changes back,
        # otherwise the Ctrl+V keysym is translated with the restored layout.
        time.sleep(0.05)
        debug(f"paste sent at {millis(start)} ms")
        pasted = True
    finally:
        rc, err = dotool.close()
        if switched and layout is not None:
            set_layout(layout)
            debug(f"layout restored to {layout} at {millis(start)} ms")
        debug(f"dotool rc={rc} err={err!r}")

    if pasted:
        notify(f"{direction}: {preview(converted)}")
        debug(f"done at {millis(start)} ms")
    return 0


def selftest():
    cases = [
        ("RU→DE", "ысржт", "schön"),
        ("RU→DE", "руддщ", "hello"),
        ("RU→DE", "ьн", "mz"),
        ("RU→DE", "РУДДЩ", "HELLO"),
        ("DE→RU", "schön", "ысржт"),
        ("DE→RU", "ghbdtn", "привет"),
        ("DE→RU", "hello", "руддщ"),
        ("DE→RU", "z", "н"),
        ("DE→RU", "y", "я"),
    ]
    failed = 0
    for direction, source, expected in cases:
        mapping = RU_TO_DE if direction == "RU→DE" else DE_TO_RU
        got = translate(source, mapping)
        ok = got == expected
        if not ok:
            failed += 1
        print(f"{'ok  ' if ok else 'FAIL'} {direction} {source!r} -> {got!r} (want {expected!r})")

    detected, direction = convert("руддщ ьн тфьу шы ьфч")
    if (detected, direction) != ("hello mz name is max", "RU→DE"):
        failed += 1
        print(f"FAIL detection: {detected!r} {direction!r}")
    else:
        print("ok   detection Cyrillic -> German")

    detected, direction = convert("ghbdtn")
    if (detected, direction) != ("привет", "DE→RU"):
        failed += 1
        print(f"FAIL detection: {detected!r} {direction!r}")
    else:
        print("ok   detection Latin -> Russian")

    return 1 if failed else 0


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--stdin", action="store_true", help="read stdin, write stdout")
    parser.add_argument("--selftest", action="store_true", help="check the mapping tables")
    parser.add_argument(
        "--paste",
        action="store_true",
        help="copy the current selection, convert it and replace it in place",
    )
    args = parser.parse_args()

    if args.selftest:
        return selftest()
    if args.stdin:
        converted, _ = convert(sys.stdin.read())
        sys.stdout.write(converted)
        return 0
    return clipboard_mode(args.paste)


if __name__ == "__main__":
    sys.exit(main())
