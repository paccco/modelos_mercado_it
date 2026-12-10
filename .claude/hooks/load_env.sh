#!/usr/bin/env bash
# Hook SessionStart: hace que los comandos Bash de Claude Code carguen el venv y el
# .env del proyecto. Solo escribe en $CLAUDE_ENV_FILE las órdenes `source`, nunca
# los valores: el token no pasa por aquí ni se imprime.
#
# Las rutas se escriben ya expandidas: $CLAUDE_PROJECT_DIR no existe en la shell
# de los comandos Bash, así que no se puede dejar como variable en CLAUDE_ENV_FILE.

project_dir="${CLAUDE_PROJECT_DIR:-$(dirname "$0")/../..}"
project_dir="$(cd "$project_dir" 2>/dev/null && pwd -P)" || exit 0

if [ ! -f "$project_dir/.env" ]; then
    echo "AVISO: no existe $project_dir/.env; MOTHERDUCK_TOKEN no se cargará (crea .env con MOTHERDUCK_TOKEN=...)." >&2
    exit 0
fi

if [ -n "$CLAUDE_ENV_FILE" ]; then
    printf 'source %q\n' "$project_dir/.venv/bin/activate" >> "$CLAUDE_ENV_FILE"
    printf 'set -a; source %q; set +a\n' "$project_dir/.env" >> "$CLAUDE_ENV_FILE"
fi

exit 0
