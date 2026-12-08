#!/usr/bin/env python3
"""PreToolUse: evita que los secretos entren en el contexto de Claude.

Bloquea leer/editar .env (no .env.example), ~/.aws/, ~/.dbt/profiles.yml y
~/.motherduck, y comandos Bash que impriman tokens o variables de entorno.
Cargar .env para ejecutar (`source .env`, `set -a; . .env`) sí está permitido:
no imprime nada.
"""

import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from _common import block, read_event  # noqa: E402

SECRET_VARS = r"(MOTHERDUCK_TOKEN|motherduck_token|AWS_SECRET_ACCESS_KEY|AWS_ACCESS_KEY_ID|AWS_SESSION_TOKEN)"


def is_secret_path(path: str) -> bool:
    p = path.replace("\\", "/")
    name = p.rsplit("/", 1)[-1]
    if name == ".env" or (name.startswith(".env.") and name not in (".env.example", ".env.sample")):
        return True
    return bool(re.search(r"(^|/)\.aws/|(^|/)\.dbt/profiles\.ya?ml$|(^|/)\.motherduck", p))


READERS = (
    r"(cat|less|more|head|tail|bat|batcat|grep|rg|egrep|sed|awk|cut|sort|"
    r"strings|xxd|od|base64|cp|mv|scp|curl|nl|tac|diff)"
)
BASH_PATTERNS = [
    (re.compile(rf"\b{READERS}\b[^|;&]*(?<![\w.])\.env(?!\.example|\.sample)\b"), "leer .env"),
    (re.compile(r"\.aws/(credentials|config)"), "leer credenciales de AWS"),
    (re.compile(r"\.dbt/profiles\.ya?ml"), "leer ~/.dbt/profiles.yml"),
    (re.compile(rf"\$\{{?{SECRET_VARS}\b"), "expandir una variable con secretos"),
    (re.compile(rf"\b(printenv|echo|print)\b[^|;&]*\b{SECRET_VARS}\b"), "imprimir un secreto"),
    (re.compile(r"(^|[;&|]\s*)(printenv|env|export\s+-p|set)\s*($|[|;&>])"), "volcar todas las variables de entorno"),
    (re.compile(r"motherduck_token="), "poner el token en una cadena de conexión"),
]


def main() -> None:
    event = read_event()
    tool = event.get("tool_name", "")
    ti = event.get("tool_input", {}) or {}

    if tool in ("Read", "Edit", "Write", "MultiEdit", "NotebookEdit"):
        path = ti.get("file_path") or ti.get("notebook_path") or ""
        if is_secret_path(path):
            block(f"'{path}' contiene secretos. Si necesitas saber qué variables hay, mira .env.example.")
    elif tool in ("Grep", "Glob"):
        path = ti.get("path", "") or ""
        if is_secret_path(path):
            block(f"'{path}' contiene secretos.")
    elif tool == "Bash":
        cmd = ti.get("command", "")
        for pattern, what in BASH_PATTERNS:
            if pattern.search(cmd):
                block(f"el comando intenta {what}. Las credenciales ya están en el entorno; no hace falta verlas.")

    sys.exit(0)


if __name__ == "__main__":
    main()
