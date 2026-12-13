#!/usr/bin/env python3
"""PreToolUse: impide escribir en producción (db_prod).

Cubre:
  - MCP de MotherDuck (mcp__motherduck*__execute_query): SQL de escritura que
    mencione db_prod, y cualquier escritura desde el servidor de solo lectura.
  - Bash: `dbt run/build/seed/snapshot/run-operation/...` contra --target prod
    y comandos que mezclen db_prod con SQL de escritura.

Lectura en prod (SELECT, dbt test, dbt source freshness) sí está permitida por el hook,
aunque con el token de sa_dev los comandos dbt contra prod fallan al conectar: se lee por el MCP.
"""

import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from _common import block, read_event, strip_sql  # noqa: E402

WRITE_SQL = re.compile(
    r"\b(insert|update|delete|merge|drop|create|alter|truncate|copy|attach|detach|"
    r"install|load|checkpoint|vacuum|grant|revoke|comment|export)\b"
)
# En Bash, `export` es casi siempre el builtin de la shell (export VAR=...), no
# EXPORT DATABASE: se excluye para no bloquear lecturas legítimas de db_prod.
WRITE_SQL_BASH = re.compile(
    r"\b(insert|update|delete|merge|drop|create|alter|truncate|copy|attach|detach|"
    r"install|load|checkpoint|vacuum|grant|revoke|comment)\b"
)
PROD = re.compile(r"\bdb_prod\b")
USE_PROD = re.compile(r"\buse\s+\"?db_prod\b")

# Servidor MCP de solo lectura (ver .mcp.json): ahí no se escribe nada.
READ_ONLY_SERVER = "mcp__motherduck__"

DBT_WRITE_CMDS = r"(run|build|seed|snapshot|run-operation|clone|retry)"
DBT_PROD_WRITE = re.compile(rf"\bdbt\s+(?:[^|;&]*\s)?{DBT_WRITE_CMDS}\b[^|;&]*(--target[ =]prod\b|-t\s+prod\b)")
DBT_TARGET_ENV = re.compile(r"\bDBT_TARGET=prod\b")


def check_sql(sql: str, read_only_server: bool) -> None:
    clean = strip_sql(sql)
    if read_only_server and WRITE_SQL.search(clean):
        block(
            "el servidor MCP 'motherduck' es de solo lectura. Para escribir en dev "
            "usa 'motherduck_dev' (o mejor, materializa con dbt en target dev)."
        )
    if USE_PROD.search(clean):
        block("`USE db_prod` no está permitido: cualifica las tablas como db_prod.<schema>.<tabla> solo para leer.")
    if PROD.search(clean) and WRITE_SQL.search(clean):
        block("SQL de escritura contra db_prod. Producción solo se modifica vía CI/dbt prod lanzado por Pacc.")


def check_bash(cmd: str) -> None:
    if DBT_PROD_WRITE.search(cmd) or (DBT_TARGET_ENV.search(cmd) and re.search(rf"\bdbt\s+{DBT_WRITE_CMDS}\b", cmd)):
        block(
            "dbt de escritura contra el target prod. Trabaja con --target dev; "
            "para leer prod usa consultas SELECT por el MCP motherduck (dbt compile/ls también valen)."
        )
    runs_sql = re.search(r"\b(duckdb|python3?|uv\s+run|md:)", cmd)
    # En Bash el SQL suele ir entre comillas: aquí no se quitan los literales.
    if runs_sql and PROD.search(cmd.lower()) and WRITE_SQL_BASH.search(cmd.lower()):
        block("el comando mezcla db_prod con SQL de escritura.")


def main() -> None:
    event = read_event()
    tool = event.get("tool_name", "")
    tool_input = event.get("tool_input", {}) or {}

    if tool.startswith("mcp__motherduck"):
        sql = tool_input.get("sql") or tool_input.get("query") or ""
        if "switch_database_connection" in tool:
            path = str(tool_input.get("path", ""))
            if "db_prod" in path and not tool.startswith(READ_ONLY_SERVER):
                block("no se puede conmutar el servidor de escritura a db_prod.")
        check_sql(sql, read_only_server=tool.startswith(READ_ONLY_SERVER))
    elif tool == "Bash":
        check_bash(tool_input.get("command", ""))

    sys.exit(0)


if __name__ == "__main__":
    main()
