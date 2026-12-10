-- Gold / hecho: una fila por oferta (job_url). Sin description ni salario (de momento).
-- has_concurrent_duplicate separa reposts de vacantes simultáneas: otra URL con la misma
-- offer_key cuya ventana first/last_seen se solapa. Solo se puede medir con scrapeo diario
-- y con location (si no, null).

with offers as (

    select * from {{ ref('int_offers__deduplicated') }}

),

measurable as (

    select
        job_url,
        offer_key,
        first_seen_date,
        last_seen_date
    from offers
    where
        location is not null
        and first_seen_date >= date '{{ var("daily_scrape_start_date") }}'

),

concurrent as (

    select distinct a.job_url
    from measurable as a
    inner join measurable as b
        on
            a.offer_key = b.offer_key
            and a.job_url <> b.job_url
            and a.last_seen_date >= b.first_seen_date
            and a.first_seen_date <= b.last_seen_date

)

select
    {{ dbt_utils.generate_surrogate_key(['offers.job_url']) }} as offer_id,
    offers.offer_key,
    offers.job_url,
    offers.job_url_direct,
    offers.offer_source_id,
    offers.site,

    -- oferta
    offers.title,
    offers.company,
    offers.location,
    offers.job_type,
    offers.job_level,
    offers.company_industry,
    offers.is_remote,

    -- fechas
    offers.offer_date,
    offers.is_date_reliable,
    offers.first_seen_date,
    offers.last_seen_date,
    offers.days_seen,
    offers.first_seen_date >= date '{{ var("daily_scrape_start_date") }}' as is_daily_scrape,

    -- reposts
    offers.times_reposted,
    case
        when
            offers.location is not null
            and offers.first_seen_date >= date '{{ var("daily_scrape_start_date") }}'
            then concurrent.job_url is not null
    end as has_concurrent_duplicate

from offers
left join concurrent on offers.job_url = concurrent.job_url
