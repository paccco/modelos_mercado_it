-- Gold / hecho: una fila por oferta y día en que aparece en el scraper (snapshot diario).
-- Sirve para contar ofertas activas por día. Antes de var('daily_scrape_start_date') solo hay
-- un fichero al mes: is_daily_scrape = false marca esas fechas sintéticas.

with appearances as (

    select distinct
        job_url,
        site,
        extraction_date
    from {{ ref('stg_scraper__offers') }}

)

select
    {{ dbt_utils.generate_surrogate_key(['job_url', 'extraction_date']) }} as offer_appearance_id,
    {{ dbt_utils.generate_surrogate_key(['job_url']) }} as offer_id,
    site,
    extraction_date as appearance_date,
    extraction_date >= date '{{ var("daily_scrape_start_date") }}' as is_daily_scrape
from appearances
