-- Silver / intermediate: una fila por oferta (job_url) a lo largo de todos los días.
-- Se queda con la versión más reciente de los atributos y guarda cuándo se vio
-- por primera y última vez. Añade:
--   first_date_posted -> date_posted de la primera aparición (LinkedIn lo refresca entre días)
--   offer_key         -> agrupa reposts (misma oferta publicada con distinta URL)
--   times_reposted    -> otras URLs con la misma offer_key (null si falta location)
--   offer_date        -> mejor estimación de la fecha de publicación
--   is_date_reliable  -> si offer_date viene del portal (true) o es first_seen_date (false)
--   company_name_normalized -> clave de empresa (macro normalize_company_name), base de dim_company

with offers as (

    select * from {{ ref('stg_scraper__offers') }}

),

seen as (

    select
        job_url,
        min(extraction_date) as first_seen_date,
        max(extraction_date) as last_seen_date,
        count(distinct extraction_date) as days_seen,
        -- arg_min_null: si la primera aparición no trae fecha, null (arg_min saltaría a la siguiente)
        arg_min_null(date_posted, extraction_date) as first_date_posted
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
        seen.first_date_posted,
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
        -- Se usa el de la primera aparición: LinkedIn lo actualiza cuando la oferta reaparece.
        coalesce(
            site = 'linkedin'
            and first_seen_date >= date '{{ var("daily_scrape_start_date") }}'
            and first_date_posted <= first_seen_date
            and first_date_posted >= first_seen_date - {{ var("max_date_posted_lag_days") }},
            false
        ) as is_date_reliable
    from joined

),

keyed as (

    select
        {{ dbt_utils.generate_surrogate_key([
            'site',
            normalize_text('title'),
            normalize_text('company'),
            normalize_text('location'),
        ]) }} as offer_key,
        *,
        case when is_date_reliable then first_date_posted else first_seen_date end as offer_date,
        {{ normalize_company_name('company') }} as company_name_normalized
    from dated

),

final as (

    select
        *,
        -- otras URLs con la misma offer_key: veces que la oferta se ha vuelto a publicar.
        -- Sin location la clave puede juntar ofertas de ciudades distintas: no se cuenta.
        case
            when location is not null then count(*) over (partition by offer_key) - 1
        end as times_reposted
    from keyed

)

select * from final
