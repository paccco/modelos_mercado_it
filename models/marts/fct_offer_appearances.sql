-- Gold / hecho: una fila por oferta y día en que aparece en el scraper.
-- Definición de negocio: una oferta está ACTIVA un día si el scraper la vio ese día.
-- Ofertas activas por día = count(*) por appearance_date, cruzando con dim_date: en días con
-- has_scrape = false no hay dato (null), no 0. Antes de var('daily_scrape_start_date') solo hay
-- un fichero al mes: is_daily_scrape = false marca esas fechas sintéticas.
-- Sin distinct: el grano job_url + extraction_date ya es único en staging (lo comprueba un test).

with appearances as (

    select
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
