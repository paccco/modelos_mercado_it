-- Cada oferta tiene tantas apariciones como days_seen, y todas dentro de su ventana first/last_seen.
select offers.offer_id
from {{ ref('fct_offers') }} as offers
left join {{ ref('fct_offer_appearances') }} as appearances
    on offers.offer_id = appearances.offer_id
group by offers.offer_id, offers.days_seen, offers.first_seen_date, offers.last_seen_date
having
    count(appearances.offer_id) <> offers.days_seen
    or min(appearances.appearance_date) <> offers.first_seen_date
    or max(appearances.appearance_date) <> offers.last_seen_date
