-- Silver / intermediate: una fila por oferta (job_url) a lo largo de todos los días.
-- Se queda con la versión más reciente de los atributos y guarda cuándo se vio
-- por primera y última vez.

with offers as (

    select * from {{ ref('stg_scraper__offers') }}

),

seen as (

    select
        job_url,
        min(extraction_date) as first_seen_date,
        max(extraction_date) as last_seen_date,
        count(distinct extraction_date) as days_seen
    from offers
    group by job_url

),

latest as (

    select *
    from offers
    qualify row_number() over (
        partition by job_url
        order by extraction_date desc, ingested_at desc
    ) = 1

)

select
    -- las columnas del exclude solo pueden ser de latest: el RF02 de sqlfluff es un falso positivo
    latest.* exclude (extraction_date, source_file, ingested_at),  -- noqa: RF02
    seen.first_seen_date,
    seen.last_seen_date,
    seen.days_seen,
    latest.source_file as last_source_file
from latest
inner join seen on latest.job_url = seen.job_url
