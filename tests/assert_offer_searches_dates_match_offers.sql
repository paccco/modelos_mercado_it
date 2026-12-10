-- Las búsquedas de una oferta tienen que cubrir exactamente su ventana first/last_seen.
select offers.job_url
from {{ ref('int_offers__deduplicated') }} as offers
inner join {{ ref('int_offer_searches__deduplicated') }} as searches
    on offers.job_url = searches.job_url
group by offers.job_url, offers.first_seen_date, offers.last_seen_date
having
    min(searches.first_seen_date) <> offers.first_seen_date
    or max(searches.last_seen_date) <> offers.last_seen_date
