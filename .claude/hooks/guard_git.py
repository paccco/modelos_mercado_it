#!/usr/bin/env python3
"""PreToolUse (Bash): protege main.

Bloquea:
  - git push a main/master (explícito, vía refspec, o sin refspec o con HEAD estando en main)
  - git push forzado o destructivo (--force, --force-with-lease, --mirror, --delete, +rama, :rama)
  - git commit estando en main
"""

import os
import re
import shlex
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


def strip_heredocs(cmd: str) -> str:
    """Quita el cuerpo de los heredocs, que es texto, salvo si se lo come una shell."""

    def replace(match: re.Match) -> str:
        return match[0] if re.search(r"\b(ba|z)?sh\b", match["before"]) else match["before"] + match["after"]

    pattern = (
        r"(?P<before>[^\n]*(?<!<))<<(?!<)-?[ \t]*(?P<quote>['\"]?)(?P<tag>\w+)(?P=quote)"
        r"(?P<after>[^\n]*)\n(?:.*?\n)??[ \t]*(?P=tag)(?=[\s)]|$)"
    )
    return re.sub(pattern, replace, cmd, flags=re.S)


def segments(cmd: str):
    """Devuelve (palabras, cierra_subshell) de cada orden, respetando comillas y continuaciones de línea."""
    cmd = strip_heredocs(cmd.replace("\\\n", " ")).replace("$(pwd)", "$PWD")
    lexer = shlex.shlex(cmd, posix=True, punctuation_chars=";&|()<>\n")
    lexer.whitespace, lexer.whitespace_split, lexer.commenters = " \t\r", True, ""
    try:
        tokens = list(lexer)
    except ValueError:  # comillas sin cerrar: se analiza sin ellas, que es más estricto
        tokens = re.findall(r"[;&|()<>\n]+|[^\s;&|()<>]+", re.sub(r"[\"']", "", cmd))
    words: list[str] = []
    skip = False
    for token in tokens:
        if skip:  # destino de una redirección
            skip = False
        elif not token or token.strip(";&|()<>\n"):
            words.append(token)
        elif set(token) & set("<>") and not set(token) & set("()\n"):
            skip = True
            if words and words[-1].isdigit():  # el 2 de 2>&1
                words.pop()
        else:
            yield words, ")" in token
            words = []
    yield words, False


def resolve(path: str, base: str) -> str:
    """Carpeta a la que apunta path desde base. Si no se puede saber, base."""
    path = os.path.expandvars(re.sub(r"\$(PWD\b|\{PWD\})", lambda _: base or ".", path))
    result = os.path.join(base, os.path.expanduser(path))
    return result if os.path.isdir(result) else base


def git_commands(cmd: str, cwd: str):
    """Devuelve (argumentos, carpeta) de cada subcomando git."""
    current = cwd
    for words, closes_subshell in segments(cmd):
        if words[:1] == ["cd"] and len(words) > 1:
            current = resolve(words[1], current)
        elif "-c" in words and re.fullmatch(r"(.*/)?(ba|z)?sh", words[0]):
            yield from git_commands(" ".join(words[words.index("-c") + 1 :][:1]), current)
        elif "git" in words:
            args, directory = words[words.index("git") + 1 :], current
            # salta las opciones globales, tipo `git -C ruta push`
            while args and args[0].startswith("-"):
                if args[0] == "-C" and len(args) > 1:
                    directory = resolve(args[1], directory)
                args = args[2:] if args[0] in ("-C", "-c") else args[1:]
            if args:
                yield args, directory
        if closes_subshell:
            current = cwd


def check_push(args: list[str], cwd: str) -> None:
    flags = [a for a in args if a.startswith("-")]
    refspecs = [a for a in args if not a.startswith("-")][1:]  # el primero es el remoto
    if any(
        f in ("--mirror", "--delete") or f.startswith("--force") or re.fullmatch(r"-[a-zA-Z]*[fd][a-zA-Z]*", f)
        for f in flags
    ) or any(r.startswith(("+", ":")) for r in refspecs):
        block("push forzado o destructivo. Hazlo tú a mano si de verdad hace falta.")
    targets = {r.split(":")[-1].removeprefix("refs/heads/") for r in refspecs}
    if targets & PROTECTED:
        block("push directo a main. Abre un PR.")
    if (not refspecs or targets & {"HEAD", "@"}) and current_branch(cwd) in PROTECTED:
        block("estás en main: crea una rama y haz push de esa rama.")


def main() -> None:
    event = read_event()
    if event.get("tool_name") != "Bash":
        return
    cmd = (event.get("tool_input") or {}).get("command", "")
    for (sub, *rest), cwd in git_commands(cmd, event.get("cwd", "")):
        if sub == "push":
            check_push(rest, cwd)
        elif sub == "commit" and current_branch(cwd) in PROTECTED:
            block("no se commitea en main. Crea una rama (git switch -c feat/...) desde dev.")


if __name__ == "__main__":
    main()
