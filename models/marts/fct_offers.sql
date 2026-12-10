-- Gold / hecho: una fila por oferta (job_url). Sin description; el salario está en fct_offer_salaries.
-- Para ofertas activas por día usa fct_offer_appearances + dim_date.

with offers as (

    select * from {{ ref('int_offers__deduplicated') }}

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
    offers.times_reposted

from offers
