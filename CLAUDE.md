# modelos_mercado_it

Modelado de datos (dbt-duckdb sobre MotherDuck) de las ofertas de empleo IT que recoge el repo
[`estudio_mercado_its`](https://github.com/paccco/estudio_mercado_its): scraper diario de LinkedIn, Indeed y Glassdoor
→ CSV en S3 → `sync_bronze.py` → `bronze.t_scrap_offers_b`. Este repo construye silver y gold encima.

## Arquitectura
| Capa | Esquema | Quién la escribe | Carpeta dbt | Materialización |
|---|---|---|---|---|
| bronze | `bronze` | `sync_bronze.py` (otro repo) | — (solo `source`) | tabla |
| silver | `silver` | dbt | `models/staging`, `models/intermediate` | vista / tabla |
| gold | `gold` | dbt | `models/marts` | tabla (Kimball: `fct_`, `dim_`, `bridge_`) |

- Entornos separados por **base de datos**: `db_dev` (target `dev`, por defecto) y `db_prod` (target `prod`).
  La macro `generate_schema_name` usa el esquema tal cual (`silver`, `gold`) en ambos.
- Cada cuenta de MotherDuck tiene **sus propias** bases de datos, así que `db_prod` depende del token:

  | Cuenta | Qué es para ella `db_prod` | Uso |
  |---|---|---|
  | `sa_prod` | el prod real; lo carga el `sync_bronze` programado | desplegar prod (lo hace Pacc) |
  | `sa_dev` (token de `.env`) | el share `prod_read` de `sa_prod` (AUTOMATIC), en solo lectura | desarrollo y lectura de prod |
  | admin | copia de traspaso (`handover_prod`), **no** recibe cargas | no desplegar aquí |
- Bronze es **mayoritariamente VARCHAR**, pero la carga ya tipa algunas columnas (igual en `db_dev` y `db_prod`):
  `date_posted` DATE, `min_amount`/`max_amount` DOUBLE, `is_remote` BOOLEAN, `year` BIGINT, además de las de
  trazabilidad `extraction_date` (DATE), `source_file` e `ingested_at` (TIMESTAMPTZ). Las columnas nuevas de los CSV
  no se añaden a bronze. Comprueba los tipos con `list_columns` antes de castear.
- En `db_dev` bronze solo tiene datos si se lanzó a mano la sincronización de dev.

## Datos: lo que hay que saber
- Grano de bronze: una fila por oferta **y fichero diario**. Dentro del día ya está deduplicado (por `job_url` y por
  `title`+`company`+`location`); entre días la misma oferta reaparece → `int_offers__deduplicated` (una fila por `job_url`).
- Una oferta puede salir en varias búsquedas (`search_query`, `search_location`): esas columnas describen la búsqueda,
  no la oferta.
- Pandas deja `'nan'`/`''` en los CSV: usa la macro `clean_varchar()` en staging.
- Salario: `interval` (yearly/monthly/…), `min_amount`, `max_amount`, `currency` vienen sin normalizar y casi siempre nulos.
- Los ficheros pueden llegar tarde (la carga recorre todo `raw/`): cualquier incremental debe tener margen de días.

## Comandos
```bash
pip install -r requirements.txt && dbt deps
dbt build --select <modelo>+ --target dev     # materializa + tests en dev
sqlfluff lint models/   |   ruff check .
```
Con el token de `sa_dev`, **ningún comando dbt funciona contra el target `prod`** (ni `test` ni `source freshness`):
dbt-duckdb crea un esquema temporal al conectar y `prod_read` es de solo lectura. Para validar prod usa consultas de
solo lectura por el MCP `motherduck` (recuentos, claves, huérfanas, frescura de bronze, comparación con dev).
El token va en `MOTHERDUCK_TOKEN` dentro de `.env` en la raíz del repo (sin plantilla: no hay `.env.example`); no hace falta
exportarlo. El hook SessionStart (`load_env.sh`) carga `.env` y el venv en los comandos Bash, y `.mcp.json` lee
`./.env` (ruta relativa) al arrancar cada MCP, así que lanza `claude` desde la raíz del repo.

## Reglas
- **Nunca escribas en `db_prod`.** Ni por MCP, ni con `dbt run/build --target prod`. Lo bloquea un hook; no intentes rodearlo.
  Producción la despliega Pacc desde `main` con el token de `sa_prod` (`dbt build`, que carga los seeds antes que
  los modelos). Después, comprueba por MCP que `db_prod` es `prod_read` (`md_all_databases()`) y que bronze llega al
  día anterior: si no, el despliegue ha ido a otra cuenta.
- Nada de `db_dev`/`db_prod` hardcodeado en modelos: `source()` y `ref()` siempre.
- Staging: 1:1 con la fuente, solo renombrar/castear/limpiar. Lógica de negocio en intermediate o marts.
- Nombres: `stg_<fuente>__<entidad>`, `int_<entidad>__<verbo>`, `fct_<proceso>`, `dim_<entidad>`, `bridge_<entidad>_<entidad>` (relación N:M entre un hecho y una dimensión). Cada carpeta tiene su `_<carpeta>__models.yml`.
- Todo modelo nuevo: descripción + `unique`/`not_null` en su clave. Si cambias el grano, cambia los tests.
- SQL en minúsculas; formato con sqlfluff (lo aplica un hook al guardar).
- Ramas: **gitflow**, con `dev` como rama de desarrollo (el `develop` de gitflow) y `main` como producción.
  - `feat/<tema>` sale de `dev` y vuelve a `dev` por PR.
  - `release/<versión>` sale de `dev` y va a `main` y a `dev`.
  - `hotfix/<tema>` sale de `main` y va a `main` y a `dev`.
  - Nunca commit ni push a `main`.

## MCP de MotherDuck
- `motherduck`: **solo lectura**, ve `db_dev` y `db_prod`. Úsalo para explorar. Arranca con `--read-write` porque
  `--read-only` exige un token *read-scaling* (no disponible en el plan gratuito): la solo-lectura la impone el hook
  `guard_prod.py`, que bloquea cualquier SQL de escritura de `mcp__motherduck__`, no el token. Además `db_prod` es el
  share `prod_read`, de solo lectura para `sa_dev`. La sesión del MCP no ve un cambio de share montado (ni a veces
  bases recién copiadas) hasta reconectar con `/mcp`.
- `motherduck_dev`: lectura/escritura sobre `db_dev`, para pruebas puntuales. Para crear objetos, mejor dbt.
- Consultas siempre con `LIMIT` y sin traer `description` entera.

## Subagentes (úsalos de forma proactiva)
- `explorer` → antes de escribir un modelo o cuando necesites saber cómo son los datos reales.
- `data-quality-reviewer` → después de crear o cambiar un modelo, y si algo en los datos parece raro.
- `pr-reviewer` → antes de cualquier push o PR.

## Hooks activos (`.claude/hooks/`)
- `guard_prod.py`: bloquea escrituras en `db_prod` (MCP y Bash) y cualquier escritura desde el MCP de solo lectura.
- `guard_git.py`: bloquea commit/push en `main` y los push forzados.
- `guard_secrets.py`: bloquea leer `.env`, `~/.aws`, `~/.dbt/profiles.yml` e imprimir tokens.
- `post_edit.py`: tras editar, `sqlfluff fix/lint` (.sql), `ruff` (.py) y `dbt parse`. Si falla, corrige antes de seguir.
