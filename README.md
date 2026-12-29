# modelos_mercado_it

Convierte las ofertas de empleo IT que se recogen a diario de LinkedIn, Indeed y Glassdoor en tablas listas para
analizar: qué tecnologías se mencionan, qué salarios se publican, qué empresas contratan y cuánto se republica.

Está hecho con dbt sobre MotherDuck (DuckDB en la nube), con capas bronze, silver y gold y un modelo Kimball.

**Estado:** versión 0.4.0 en producción. Gold se actualiza al desplegar, todavía no a diario.

**64.648 ofertas** modeladas (del 1 de febrero al 27 de diciembre de 2026) · **9 tablas** en gold · **167 tests** de datos

| Repo | Qué hace |
|---|---|
| [estudio_mercado_its](https://github.com/paccco/estudio_mercado_its) | Ingesta: scraper diario, S3 y carga en bronze |
| **modelos_mercado_it** (este) | Modelado: silver y gold |
| [slm_mercado_it](https://github.com/paccco/slm_mercado_it) | Extracción con IA de lo que una regex no puede sacar del texto |

## Qué funciona y qué falta

| Funciona | Pendiente |
|---|---|
| Silver y gold en producción | Programar `dbt build` a diario en producción: hoy se lanza a mano |
| Salario anual en euros, empresas normalizadas y detección de reposts | Leer las extracciones del SLM: el proceso que las genera aún no existe |
| Detección de 98 tecnologías por regex | Distinguir tecnología obligatoria de deseable (depende del SLM) |
| Entrada, contrato y muestra de evaluación para el SLM (`docs/slm/`) | CI: los tests se lanzan a mano |

## Arquitectura

```mermaid
flowchart LR
    ING["estudio_mercado_its<br/>sync_bronze.py"] --> B
    subgraph bronze
        B[("t_scrap_offers_b<br/>una fila por oferta y fichero")]
    end
    subgraph silver
        STG["stg_scraper__offers<br/>tipado y limpieza 1:1"]
        DED["int_offers__deduplicated<br/>una fila por oferta"]
        SEA["int_offer_searches__deduplicated"]
        SAL["int_offer_salaries__normalized"]
        TEC["int_offer_technologies__detected"]
        INP["int_offer_slm_inputs__prepared"]
        SEED["seeds: tecnologías, monedas,<br/>rangos de salario, tipos de empresa"]
    end
    subgraph gold
        G["3 hechos, 4 dimensiones<br/>y 2 puentes"]
    end
    B --> STG
    STG --> DED & SEA & SAL
    DED --> TEC --> INP
    DED --> INP
    SEED --> TEC & SAL
    DED & SEA & SAL & TEC --> G
    STG --> G
    SEED --> G
    INP -.->|"pendiente"| SLM["slm_mercado_it"]
    SLM -.->|"pendiente"| B2[("bronze.t_slm_extractions_b")]
```

Los entornos se separan por base de datos (`db_dev` y `db_prod`), con los mismos esquemas `silver` y `gold` en las dos.

## Modelo Kimball

```mermaid
erDiagram
    dim_company |o--o{ fct_offers : "company_id"
    dim_date ||--o{ fct_offers : "offer_date"
    fct_offers ||--o| fct_offer_salaries : "offer_id"
    fct_offers ||--|{ fct_offer_appearances : "offer_id"
    dim_date ||--o{ fct_offer_appearances : "appearance_date"
    fct_offers ||--o{ bridge_offer_technology : "offer_id"
    dim_technology ||--o{ bridge_offer_technology : "technology_id"
    fct_offers ||--|{ bridge_offer_search : "offer_id"
    dim_searches ||--o{ bridge_offer_search : "search_id"
```

| Tabla | Una fila es… | Qué contiene | Filas |
|---|---|---|---|
| `fct_offers` | una oferta (`job_url`) | Título, empresa, ubicación, fechas y veces republicada | 64.648 |
| `fct_offer_appearances` | una oferta y un día en que se vio | Ofertas activas por día | 75.228 |
| `fct_offer_salaries` | una oferta con salario | Salario original y anual en euros, si es de España y si es plausible | 10.187 |
| `dim_company` | una empresa (nombre normalizado) | Tipo (empleador, ETT o selección, portal, confidencial), sector y LinkedIn | 10.743 |
| `dim_technology` | una tecnología del diccionario | Categoría y si el nombre es ambiguo | 98 |
| `dim_date` | un día | Calendario y si ese día hubo datos del scraper | 330 |
| `dim_searches` | una búsqueda (término y ubicación) | Las búsquedas que lanza el scraper | 36 |
| `bridge_offer_technology` | una oferta y una tecnología que menciona | Relación N:M | 351.357 |
| `bridge_offer_search` | una oferta y una búsqueda que la encontró | Relación N:M y cuándo se vio | 68.003 |

Filas de `db_prod` con datos hasta el 27 de diciembre de 2026.

## Preguntas que responde

Resultados de `db_prod`, con ofertas vistas hasta el 27 de diciembre de 2026.

### ¿Qué tecnologías se mencionan más?

```sql
with ofertas as (
    select distinct o.offer_id
    from gold.fct_offers as o
    inner join gold.bridge_offer_technology using (offer_id)
    where o.site = 'linkedin' and o.is_daily_scrape
)

select
    t.technology,
    count(*) as ofertas,
    round(100.0 * count(*) / (select count(*) from ofertas), 1) as pct
from ofertas
inner join gold.bridge_offer_technology using (offer_id)
inner join gold.dim_technology as t using (technology_id)
where t.category <> 'metodologia'
group by all
order by ofertas desc
limit 5
```

| Tecnología | Ofertas | % |
|---|---|---|
| Python | 4.604 | 44,5 |
| SQL | 4.153 | 40,1 |
| CI/CD | 2.584 | 25,0 |
| AWS | 2.410 | 23,3 |
| Azure | 2.215 | 21,4 |

Son 10.352 ofertas de LinkedIn vistas por primera vez desde octubre de 2026 y con alguna tecnología detectada. El
resultado depende de lo que se busca: tres de los seis términos del scraper son "Data Engineer", "Data Analyst" y
"Python Developer". Mencionar una tecnología no es exigirla.

### ¿Qué salario se publica en España?

```sql
select
    count(*) as ofertas,
    round(quantile_cont(salary_mid_eur_yearly, 0.25)) as p25,
    round(median(salary_mid_eur_yearly)) as mediana,
    round(quantile_cont(salary_mid_eur_yearly, 0.75)) as p75
from gold.fct_offer_salaries
where is_spain and is_salary_plausible and salary_mid_eur_yearly is not null
```

| Ofertas | Percentil 25 | Mediana | Percentil 75 |
|---|---|---|---|
| 1.707 | 35.550 € | 45.150 € | 65.000 € |

Es el punto medio del rango, en bruto anual. Solo habla de las ofertas que publican salario, que son pocas: 10.187 de
64.648 (15,8 %), un 2,3 % en LinkedIn, y la mayoría de fuera de España. Que una oferta sea de España se deduce del
texto de la ubicación.

### ¿Quién republica más sus ofertas?

```sql
select
    c.company_type,
    count(*) as ofertas,
    round(100.0 * count(*) filter (o.times_reposted > 0) / count(*), 1) as pct_republicadas
from gold.fct_offers as o
inner join gold.dim_company as c using (company_id)
where o.times_reposted is not null
group by all
order by ofertas desc
```

| Tipo de empresa | Ofertas | % republicadas |
|---|---|---|
| Empleador | 48.775 | 21,6 |
| ETT o selección | 1.582 | 27,2 |
| Portal o agregador | 1.431 | 76,9 |
| Confidencial | 129 | 22,5 |

El tipo sale de una lista manual de 80 empresas: las demás cuentan como empleador. Las ofertas sin ubicación quedan fuera.

### Límites de los datos

- El scraping es diario desde el 1 de octubre de 2026. Antes hay un fichero al mes con fecha del día 1, así que no sirve
  para medir cuánto dura una oferta.
- Entre el 1 de octubre y el 27 de diciembre faltan 15 de 88 días. `dim_date.has_scrape` los marca para no contarlos
  como días con cero ofertas.
- Septiembre de 2026 tiene 458 ofertas, frente a más de 4.700 en los demás meses, por un fallo de la red local desde la que corre el scraper.
- No todo es España, aunque las búsquedas lo sean: las 1.705 ofertas de Indeed son de Estados Unidos, y también 5.178 de
  las 10.200 de Glassdoor que traen ubicación. LinkedIn apenas tiene (21).

## Decisiones

**Deduplicación: una fila por URL.** La misma oferta reaparece en ficheros de días distintos. Me quedo con la última
versión de sus atributos y guardo cuándo se vio por primera y última vez y cuántos días. Las apariciones diarias no se
pierden: van a `fct_offer_appearances`. Descarté fusionar por título, empresa y ubicación, porque puede juntar vacantes
distintas: cuando falta la ubicación, incluso de ciudades diferentes.

**Reposts: se cuentan, no se borran.** `offer_key` agrupa las URLs con el mismo portal, título, empresa y ubicación
normalizados, y `times_reposted` dice cuántas hay de más. Sin ubicación queda en null, porque la clave no es fiable.
Descarté una marca aparte para vacantes simultáneas idénticas: solo había 10 casos reales.

**Salario anualizado con reglas fijas.** Todo pasa a euros brutos al año: por 12 si es mensual y por 2.080 horas si es por
hora, el estándar de Estados Unidos, de donde viene casi todo el salario por hora. Con una jornada española saldría
un 13 % menos. Descarté tipos de cambio diarios, porque su error es pequeño frente al ruido del dato. Tampoco corrijo
los importes que no encajan con su periodo: los marco con `is_salary_plausible = false`.

**Tecnologías con regex y un diccionario.** Empecé por un seed de 98 tecnologías con su patrón porque era lo más fácil y
barato. Dejé el modelo de lenguaje para una segunda fase, solo para lo que la regex no distingue. Los nombres
que también son palabras corrientes (Go, R, Spring) se buscan con contexto. El SQL se genera desde el seed al
compilar: leer el patrón de una columna no terminaba en 13 minutos, y así tardó 92 segundos.

## Calidad

`dbt build` ejecuta 167 tests. 158 detienen la construcción si fallan y 9 solo avisan.

| Tipo | Tests | Qué comprueba |
|---|---|---|
| `not_null` y `unique` | 100 | Claves y columnas obligatorias |
| `expression_is_true` y `accepted_range` | 24 | Coherencia de fechas, importes y contadores |
| `relationships` | 14 | Que no haya filas huérfanas entre tablas |
| `accepted_values` | 13 | Portales, periodos y categorías conocidos |
| `unique_combination_of_columns` y `equal_rowcount` | 7 | El grano, y que no se pierdan filas |
| Propios, en `tests/` | 9 | Reglas de este proyecto |

| Test propio (`tests/`) | Error que evita |
|---|---|
| `assert_gold_rowcounts_match_silver` | Que un join pierda o duplique ofertas al pasar a gold |
| `assert_appearances_match_days_seen` | Que las apariciones no cuadren con los días vistos de cada oferta |
| `assert_appearances_on_scrape_days` | Apariciones en días que el calendario marca sin datos |
| `assert_offer_searches_dates_match_offers` | Que las fechas de las búsquedas no cubran las de la oferta |
| `assert_times_reposted_consistent_per_offer_key` | Un número de reposts distinto entre URLs de la misma oferta |
| `assert_is_spain_not_us_location` | Contar "Valencia, CA" como España |
| `assert_technology_pattern_cases` | Que un cambio de patrón confunda "Go" con "Go to market" o "Java" con "JavaScript" (34 casos fijos) |
| `assert_every_technology_detected` (aviso) | Un patrón mal escrito que no encuentra ninguna oferta |
| `assert_company_types_match_dim_company` (aviso) | Erratas o repetidos en la lista manual de tipos de empresa |

## Puesta en marcha

Hace falta Python 3 y una cuenta de MotherDuck con una base `db_dev` que ya tenga `bronze.t_scrap_offers_b`. La carga
`sync_bronze.py`, de [estudio_mercado_its](https://github.com/paccco/estudio_mercado_its).

```bash
python3 -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
dbt deps
# crea .env en la raíz con una línea: MOTHERDUCK_TOKEN=<tu token>
set -a; source .env; set +a
dbt debug && dbt build --target dev
```

`dbt build` carga los seeds, crea los modelos y pasa los tests. La primera vez hay que lanzarlo completo, porque la
detección de tecnologías lee su seed al compilar.

| Target | Base de datos |
|---|---|
| `dev` (por defecto) | `db_dev` |
| `prod` | `db_prod` |

## Desarrollo con Claude Code

`CLAUDE.md` recoge las reglas del proyecto. En `.claude/` hay tres subagentes (explorar datos, revisar su calidad y
revisar PRs) y hooks que bloquean escribir en producción, hacer push a `main` y leer secretos. `.mcp.json` conecta con
MotherDuck y requiere `uv`. Lanza `claude` desde la raíz del repo.
