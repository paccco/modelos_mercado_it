-- Silver / intermediate: una fila por oferta (job_url) a lo largo de todos los días.
-- Se queda con la versión más reciente de los atributos y guarda cuándo se vio
-- por primera y última vez. Añade:
--   offer_key        -> agrupa reposts (misma oferta publicada con distinta URL)
--   times_reposted   -> otras URLs con la misma offer_key
--   offer_date       -> mejor estimación de la fecha de publicación
--   is_date_reliable -> si offer_date viene del portal (true) o es first_seen_date (false)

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

),

joined as (

    select
        -- las columnas del exclude solo pueden ser de latest: el RF02 de sqlfluff es un falso positivo
        latest.* exclude (extraction_date, source_file, ingested_at),  -- noqa: RF02
        seen.first_seen_date,
        seen.last_seen_date,
        seen.days_seen,
        latest.source_file as last_source_file
    from latest
    inner join seen on latest.job_url = seen.job_url

),

dated as (

    select
        *,
        -- date_posted solo es fiable en LinkedIn y con scrapeo diario: en Glassdoor e Indeed
        -- suele ser la fecha de extracción, una posterior o una absurda (años atrás).
        coalesce(
            site = 'linkedin'
            and first_seen_date >= date '{{ var("daily_scrape_start_date") }}'
            and date_posted <= first_seen_date
            and date_posted >= first_seen_date - {{ var("max_date_posted_lag_days") }},
            false
        ) as is_date_reliable
    from joined

),

keyed as (

    select
        {{ dbt_utils.generate_surrogate_key([
            'site',
            'lower(trim(title))',
            'lower(trim(company))',
            'lower(trim(location))',
        ]) }} as offer_key,
        *,
        case when is_date_reliable then date_posted else first_seen_date end as offer_date
    from dated

),

final as (

    select
        *,
        -- otras URLs con la misma offer_key: veces que la oferta se ha vuelto a publicar
        count(*) over (partition by offer_key) - 1 as times_reposted
    from keyed

)

select * from final
