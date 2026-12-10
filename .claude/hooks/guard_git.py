#!/usr/bin/env python3
"""PreToolUse (Bash): protege main.

Bloquea:
  - git push a main/master (explícito, vía refspec o sin refspec estando en main)
  - git push --force / -f / --force-with-lease / --mirror / --delete
  - git commit estando en main (se trabaja en ramas feature -> dev -> main por PR)
"""

import re
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from _common import block, read_event  # noqa: E402

PROTECTED = {"main", "master"}


def current_branch(cwd: str) -> str:
    try:
        out = subprocess.run(
            ["git", "rev-parse", "--abbrev-ref", "HEAD"],
            cwd=cwd or None,
            capture_output=True,
            text=True,
            timeout=5,
            check=False,
        )
        return out.stdout.strip()
    except (OSError, subprocess.SubprocessError):
        return ""


def git_segments(cmd: str):
    """Divide por ; && || | y devuelve los tokens de cada subcomando git."""
    for seg in re.split(r"&&|\|\||;|\|", cmd):
        tokens = seg.split()
        if "git" in tokens:
            yield tokens[tokens.index("git") + 1 :]


def main() -> None:
    event = read_event()
    if event.get("tool_name") != "Bash":
        sys.exit(0)
    cmd = (event.get("tool_input") or {}).get("command", "")
    cwd = event.get("cwd", "")

    for args in git_segments(cmd):
        # salta opciones globales tipo `git -C ruta push`
        while args and args[0].startswith("-"):
            args = args[2:] if args[0] in ("-C", "-c") else args[1:]
        if not args:
            continue
        sub, rest = args[0], args[1:]

        if sub == "push":
            flags = [a for a in rest if a.startswith("-")]
            positional = [a for a in rest if not a.startswith("-")]
            if any(
                f in ("-f", "--force", "--force-with-lease", "--mirror", "--delete", "-d") or f.startswith("--force")
                for f in flags
            ):
                block("push forzado/destructivo. Hazlo tú a mano si de verdad hace falta.")
            refspecs = positional[1:]  # el primero es el remoto
            targets = {r.split(":")[-1].removeprefix("refs/heads/").lstrip("+") for r in refspecs}
            if targets & PROTECTED:
                block("push directo a main. Abre un PR desde dev (y pasa el subagente pr-reviewer).")
            if not refspecs and current_branch(cwd) in PROTECTED:
                block("estás en main: crea una rama y haz push de esa rama.")

        if sub == "commit" and current_branch(cwd) in PROTECTED:
            block("no se commitea en main. Crea una rama (git switch -c feat/...) desde dev.")

    sys.exit(0)


if __name__ == "__main__":
    main()
