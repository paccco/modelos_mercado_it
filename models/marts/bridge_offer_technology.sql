-- Gold / puente: una fila por oferta y tecnología que pide (N:M entre fct_offers y dim_technology).
-- Para tendencias, une con fct_offers (offer_date) o con fct_offer_appearances (días activa).

select
    {{ dbt_utils.generate_surrogate_key(['job_url']) }} as offer_id,
    {{ dbt_utils.generate_surrogate_key(['technology']) }} as technology_id
from {{ ref('int_offer_technologies__detected') }}
