"""Utilidades compartidas por los hooks de Claude Code (solo stdlib)."""

import json
import re
import sys


def read_event() -> dict:
    """Lee el JSON que Claude Code pasa por stdin. Si falla, no bloquea."""
    try:
        return json.load(sys.stdin)
    except (json.JSONDecodeError, ValueError):
        sys.exit(0)


def block(reason: str) -> None:
    """Exit 2 = bloquear la herramienta; stderr se le muestra a Claude."""
    print(f"BLOQUEADO por hook: {reason}", file=sys.stderr)
    sys.exit(2)


def strip_sql(sql: str) -> str:
    """Quita comentarios y literales de cadena para no dar falsos positivos
    (p. ej. WHERE title LIKE '%create%')."""
    sql = re.sub(r"/\*.*?\*/", " ", sql, flags=re.DOTALL)
    sql = re.sub(r"--[^\n]*", " ", sql)
    sql = re.sub(r"'(?:[^']|'')*'", "''", sql)
    return sql.lower()
