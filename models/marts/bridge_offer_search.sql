-- Gold / bridge: relación N:M entre ofertas (fct_offers) y búsquedas (dim_searches).
-- Una fila por oferta y búsqueda que la encontró.

select
    {{ dbt_utils.generate_surrogate_key(['job_url']) }} as offer_id,
    {{ dbt_utils.generate_surrogate_key(['search_query', 'search_location']) }} as search_id,
    first_seen_date,
    last_seen_date,
    days_seen
from {{ ref('int_offer_searches__deduplicated') }}
