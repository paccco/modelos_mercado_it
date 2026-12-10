-- Silver / intermediate: una fila por oferta (job_url) y búsqueda (search_query + search_location).
-- int_offers__deduplicated se queda con la búsqueda de la última aparición; este modelo conserva
-- todas las búsquedas que encontraron cada oferta (base de la bridge offer-search de gold).

with offers as (

    select * from {{ ref('stg_scraper__offers') }}

)

select
    {{ dbt_utils.generate_surrogate_key(['job_url', 'search_query', 'search_location']) }} as offer_search_id,
    job_url,
    search_query,
    search_location,
    min(extraction_date) as first_seen_date,
    max(extraction_date) as last_seen_date,
    count(distinct extraction_date) as days_seen
from offers
group by job_url, search_query, search_location
