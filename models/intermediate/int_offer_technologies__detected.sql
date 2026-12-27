-- Silver / intermediate: una fila por oferta (job_url) y tecnología detectada en su description.
-- Fase 1 del mart de tecnologías: regex del seed technologies sobre la description más reciente
-- de cada oferta (int_offers__deduplicated), sin las barras invertidas ("c\+\+") ni las
-- negritas ("**R**") del markdown, igual que description_clean en int_offer_slm_inputs__prepared.
--
-- El SQL se genera desde el seed al compilar: un regexp_matches con patrón constante por
-- tecnología, para que DuckDB compile cada regex una sola vez (con el patrón leído de una
-- columna la recompila en cada fila y el modelo no terminaba con ~90 patrones).

{%- set technologies_query %}
    select technology, pattern from {{ ref('technologies') }} order by technology
{%- endset %}

{#- execute es false en el lint (contexto de .sqlfluff): sqlfluff no tiene run_query. #}
{%- if execute %}
    {%- set technologies = run_query(technologies_query).rows %}
    {%- if technologies | length == 0 %}
        {{- exceptions.raise_compiler_error('El seed technologies está vacío: carga el seed antes de compilar.') }}
    {%- endif %}
{%- else %}
    {%- set technologies = [] %}
{%- endif %}

with offers as (

    select
        job_url,
        replace(replace(description, '\', ''), '**', '') as description
    from {{ ref('int_offers__deduplicated') }}
    where description is not null

),

detected as (

    select
        job_url,
        [
            {%- for technology in technologies %}
                case
                    when regexp_matches(description, '{{ technology[1] | replace("'", "''") }}')
                        then '{{ technology[0] | replace("'", "''") }}'
                end{{ "," if not loop.last }}
            {%- endfor %}
        ] as technologies
    from offers

)

select
    job_url,
    unnest(list_filter(technologies, technology -> technology is not null)) as technology
from detected
