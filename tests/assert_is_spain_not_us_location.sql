-- Ninguna ubicación con formato de EE.UU. ("Ciudad, ST", "Ciudad, ST, US") puede salir como España.
-- Cubre ciudades homónimas como "Valencia, CA". Debe devolver 0 filas.
select
    salaries.offer_id,
    offers.location
from {{ ref('fct_offer_salaries') }} as salaries
inner join {{ ref('fct_offers') }} as offers on salaries.offer_id = offers.offer_id
where
    salaries.is_spain
    and regexp_matches(offers.location, ',\s*[A-Z]{2}(,\s*US)?$')
