-- Silver / intermediate: una fila por oferta (job_url) y tecnología detectada en su description.
-- Fase 1 del mart de tecnologías: regex del seed technologies sobre la description más reciente
-- de cada oferta (int_offers__deduplicated), sin las barras invertidas del markdown ("c\+\+").

with offers as (

    select
        job_url,
        replace(description, '\', '') as description
    from {{ ref('int_offers__deduplicated') }}
    where description is not null

),

technologies as (

    select
        technology,
        pattern
    from {{ ref('technologies') }}

)

select
    offers.job_url,
    technologies.technology
from offers
cross join technologies
where regexp_matches(offers.description, technologies.pattern)
