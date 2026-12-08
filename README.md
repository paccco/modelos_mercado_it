# modelos_mercado_it

Modelado de datos en arquitectura medallion (dbt-duckdb sobre MotherDuck) de las ofertas de empleo IT que recoge el repo
[estudio_mercado_its](https://github.com/paccco/estudio_mercado_its).

```
bronze.t_scrap_offers_b  ──►  silver.stg_scraper__offers  ──►  silver.int_offers__deduplicated  ──►  gold (Kimball)
   (sync_bronze.py)              tipado y limpieza 1:1           una fila por job_url
```

## Puesta en marcha
```bash
python -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
dbt deps
# crea .env en la raíz con una línea: MOTHERDUCK_TOKEN=<tu token>
set -a; source .env; set +a
dbt debug && dbt build --target dev
```

| Target | Base de datos MotherDuck |
|---|---|
| `dev` (por defecto) | `db_dev` |
| `prod` | `db_prod` |

## Claude Code
El repo trae configuración para Claude Code: `CLAUDE.md`, subagentes en `.claude/agents/`
(`explorer`, `data-quality-reviewer`, `pr-reviewer`), hooks en `.claude/hooks/` y el MCP de MotherDuck en `.mcp.json`.
Requiere `uv` (para `uvx mcp-server-motherduck`) y un `.env` con `MOTHERDUCK_TOKEN` en la raíz del repo: el hook
SessionStart lo carga en los comandos Bash y `.mcp.json` lo lee al arrancar los MCP. Lanza `claude` desde la raíz.
