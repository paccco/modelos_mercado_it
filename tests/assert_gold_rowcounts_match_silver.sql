-- Gold no pierde ni duplica filas respecto a silver.
select 'fct_offers' as model_name
where
    (select count(*) from {{ ref('fct_offers') }})
    <> (select count(*) from {{ ref('int_offers__deduplicated') }})
union all
select 'bridge_offer_search' as model_name
where
    (select count(*) from {{ ref('bridge_offer_search') }})
    <> (select count(*) from {{ ref('int_offer_searches__deduplicated') }})
union all
select 'fct_offer_appearances' as model_name
where
    (select count(*) from {{ ref('fct_offer_appearances') }})
    <> (select count(*) from {{ ref('stg_scraper__offers') }})
