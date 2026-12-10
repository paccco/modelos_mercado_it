-- Gold / dimensión: una fila por búsqueda del scraper (search_query + search_location).

with searches as (

    select distinct
        search_query,
        search_location
    from {{ ref('int_offer_searches__deduplicated') }}

)

select
    {{ dbt_utils.generate_surrogate_key(['search_query', 'search_location']) }} as search_id,
    search_query,
    search_location
from searches
