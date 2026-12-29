# Contrato del proceso SLM

El proceso SLM vive en un repo aparte. Lee una tabla de silver de este repo, llama a un modelo de lenguaje
pequeño y escribe una tabla en bronze, que dbt lee como `source`. Este documento es lo único que
comparten los dos repos: si cambia, cámbialo en los dos.

```
dbt (este repo)                          proceso SLM (repo aparte)                dbt (este repo)
silver.int_offer_slm_inputs__prepared ─► modelo + validación del JSON ─► bronze.t_slm_extractions_b ─► staging / marts
```

## Entornos

| Base de datos | Quién escribe la salida | Uso |
|---|---|---|
| `db_dev` | el proceso, con el token de `sa_dev` | pruebas |
| `db_prod` | el proceso, con el token de `sa_prod` | producción (para `sa_dev` es el share de solo lectura `prod_read`) |

La conexión va por variables de entorno, nunca fija en el código: `MOTHERDUCK_TOKEN` (el token de la cuenta)
y `MOTHERDUCK_DATABASE` (`db_dev` o `db_prod`).

## Entrada: `silver.int_offer_slm_inputs__prepared`

Una fila por `job_url` con description. La construye dbt en cada `dbt build`.

| Columna | Tipo | Notas |
|---|---|---|
| `job_url` | VARCHAR | Clave del modelo. El proceso no la necesita. |
| `input_hash` | VARCHAR | md5 de `title`, `description_clean` y `regex_technologies`. **Clave de la caché.** El proceso la lee y no la calcula nunca. |
| `site` | VARCHAR | linkedin, indeed o glassdoor |
| `first_seen_date` | DATE | Para procesar primero las ofertas nuevas |
| `title` | VARCHAR | '' si no hay |
| `description_clean` | VARCHAR | Sin escapes de markdown ni negritas, con espacios y saltos de línea colapsados. **Sin recortar.** |
| `regex_technologies` | VARCHAR[] | Tecnologías del seed detectadas por la regex, ordenadas. Puede estar vacía. |
| `description_clean_chars` | BIGINT | Longitud en caracteres |

Varias ofertas pueden compartir `input_hash` (descriptions idénticas). El proceso trabaja con hashes distintos:

```sql
select input_hash, any_value(title) as title, any_value(description_clean) as description_clean,
       any_value(regex_technologies) as regex_technologies, max(first_seen_date) as first_seen_date
from silver.int_offer_slm_inputs__prepared as i
where not exists (
    select 1 from bronze.t_slm_extractions_b as e
    where e.input_hash = i.input_hash
      and e.is_valid and e.model_name = $model_name and e.prompt_version = $prompt_version
)
group by input_hash
order by first_seen_date desc, input_hash
```

Volumen (db_dev, 2026-12-13): 56.741 ofertas y 50.613 hashes distintos. Son unos 58,5 M de tokens si se
cuentan todas las ofertas y unos 52 M si se cuentan solo los hashes distintos, que es lo que procesa el
modelo (4 caracteres por token). Del orden de 330 ofertas nuevas al día.

## Salida: `bronze.t_slm_extractions_b`

Una fila por `input_hash`, `model_name` y `prompt_version`. La crea el proceso si no existe.
Si una entrada falla (`is_valid = false`), el reintento **reemplaza** esa fila: nunca hay dos filas con la misma clave.

| Columna | Tipo | Notas |
|---|---|---|
| `input_hash` | VARCHAR | De la entrada |
| `model_name` | VARCHAR | Modelo y cuantización, p. ej. `qwen2.5-7b-instruct-awq` |
| `prompt_version` | INTEGER | Se sube con cada cambio del prompt |
| `schema_version` | INTEGER | Versión de `extraction_schema_v<n>.json` (ahora 2) |
| `extraction` | JSON | Respuesta del modelo, válida contra el schema. null si `is_valid` es false |
| `is_valid` | BOOLEAN | Si la respuesta cumple el schema y las reglas de abajo |
| `error` | VARCHAR | Motivo del fallo. null si es válida |
| `input_truncated` | BOOLEAN | Si se recortó `description_clean` para que entrara en el contexto |
| `input_tokens` / `output_tokens` | INTEGER | Para controlar el coste |
| `extracted_at` | TIMESTAMPTZ | Cuándo se procesó |

## Esquema de la respuesta

[`extraction_schema_v2.json`](extraction_schema_v2.json) (JSON Schema 2020-12). El proceso lo pasa al
servidor de inferencia en `response_format` (tipo `json_schema`, que admiten vLLM y llama.cpp) para forzar la salida,
sustituyendo antes el enum de `technologies[].name` por la `regex_technologies` de cada entrada.

Reglas que el schema no puede expresar y que el proceso valida (si fallan, `is_valid = false`):
- `technologies` tiene exactamente una entrada por cada elemento de `regex_technologies`.
- `new_technologies` no repite ninguna de `regex_technologies`.
- `alternative_group`, contando `technologies` y `new_technologies` juntos:
  - los números van seguidos desde 1;
  - cada grupo tiene al menos dos miembros;
  - todos los miembros de un grupo tienen el mismo `requirement`;
  - una entrada `not_a_technology` no tiene grupo.

  Un grupo es una opción "una de ellas, a elegir". En dbt se muestra con los nombres unidos por `/` (`Python/R`).
- `onsite_days_per_week` es 5 si `work_modes` es `[onsite]`; en otro caso solo puede no ser null si incluye `hybrid`.
- `years_experience_min <= years_experience_max` cuando hay los dos.
- `education.requirement` es null si `min_level` es `none` o `unknown`, y no null en otro caso.
- `salary.min_amount <= salary.max_amount` cuando hay los dos. `currency` e `interval` son null si no hay ningún importe, y
  no null si hay alguno.
- Si `regex_technologies` está vacía, `technologies` es `[]`. Un enum vacío no es válido en JSON Schema:
  en ese caso el proceso no pone enum y fija `technologies` con `maxItems: 0`.

La tabla de salida declara `input_hash`, `model_name` y `prompt_version` como NOT NULL.

### Salario: manda el campo del portal

El modelo extrae `salary` siempre que el texto traiga una cifra. En dbt, si la oferta ya tiene salario en
`min_amount`/`max_amount` de bronze, se usa ese; el del SLM solo se guarda en gold cuando viene vacío, con
`salary_source = 'slm'`. La condición va en dbt y no en el proceso porque una extracción se comparte entre ofertas con
el mismo `input_hash`, y el portal puede traer el salario en una y no en otra, o añadirlo otro día. Así no hay
que volver a llamar al modelo.

## Calendario

Cada día, en este orden y cada paso solo si el anterior termina bien:

1. `sync_bronze`: carga en bronze las ofertas del día.
2. `dbt build`: construye silver y gold, y con ellos la entrada del proceso (`int_offer_slm_inputs__prepared`).
3. Proceso SLM: procesa los `input_hash` pendientes y escribe `bronze.t_slm_extractions_b`.
4. `dbt build --select source:slm+`: reconstruye solo los modelos que dependen de la salida del SLM.
   La source se llamará `slm` en este repo.

El paso 4 va automatizado junto al proceso, para que gold tenga las extracciones el mismo día. Si fallara,
gold no se rompe: las ofertas nuevas quedan con esos campos a null hasta el siguiente `dbt build`.

## Versionado

- Si cambia el prompt o el modelo, se sube `prompt_version` o cambia `model_name`. dbt elige la versión con
  variables y se puede reprocesar todo o solo una parte sin borrar lo anterior.
- Si cambia el schema de forma incompatible, se crea `extraction_schema_v3.json` y se sube `schema_version`.
- Si cambia el seed `technologies`, solo cambian los hashes de las ofertas cuya lista cambia, y solo esas se reprocesan.
