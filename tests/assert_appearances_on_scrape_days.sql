-- Toda aparición cae en un día con has_scrape = true en dim_date.
select appearances.offer_appearance_id
from {{ ref('fct_offer_appearances') }} as appearances
inner join {{ ref('dim_date') }} as dates
    on appearances.appearance_date = dates.date_day
where not dates.has_scrape
