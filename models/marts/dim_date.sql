-- Gold / dimensión: calendario, una fila por día desde la primera fecha con datos hasta hoy.
-- has_scrape dice si ese día hubo fichero: los días sin scrapeo (p. ej. caídas de la Raspberry
-- que ejecuta el scraper) deben contar como sin dato (null), no como 0 ofertas.

with scrape_days as (

    select distinct extraction_date as date_day
    from {{ ref('stg_scraper__offers') }}

),

bounds as (

    select
        least(
            (select min(date_day) from scrape_days),
            (select min(offer_date) from {{ ref('int_offers__deduplicated') }})
        ) as min_date,
        current_date as max_date

),

calendar as (

    select cast(unnest(generate_series(min_date, max_date, interval 1 day)) as date) as date_day
    from bounds

)

select
    calendar.date_day,
    year(calendar.date_day) as year_number,
    month(calendar.date_day) as month_number,
    cast(date_trunc('month', calendar.date_day) as date) as month_start_date,
    yearweek(calendar.date_day) as iso_year_week,
    cast(date_trunc('week', calendar.date_day) as date) as week_start_date,
    isodow(calendar.date_day) as iso_day_of_week,
    isodow(calendar.date_day) in (6, 7) as is_weekend,
    calendar.date_day >= date '{{ var("daily_scrape_start_date") }}' as is_daily_scrape,
    scrape_days.date_day is not null as has_scrape
from calendar
left join scrape_days on calendar.date_day = scrape_days.date_day
