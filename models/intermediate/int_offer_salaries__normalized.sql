-- Silver / intermediate: una fila por oferta (job_url) con salario, anualizado y en EUR.
-- El salario casi no cambia entre días: se toma la aparición más reciente que trae importe.
--   ceros            -> null (Glassdoor manda 0 sin moneda cuando no hay salario)
--   anualizar        -> yearly x1, monthly x12, weekly x52, daily x260 (5 días x 52 semanas),
--                       hourly x var('hours_per_year')
--   a EUR            -> seed currency_rates (tipo fijo); monedas sin tipo quedan en null
--   is_plausible     -> importe dentro del rango de su intervalo (seed salary_plausible_ranges);
--                       sin intervalo -> false

with offers as (

    select * from {{ ref('stg_scraper__offers') }}

),

rates as (

    select * from {{ ref('currency_rates') }}

),

ranges as (

    select * from {{ ref('salary_plausible_ranges') }}

),

with_salary as (

    select
        job_url,
        site,
        extraction_date as salary_seen_date,
        salary_source,
        salary_interval,
        salary_currency,
        -- si solo llega un extremo, se usa como ambos (en bronze no pasa, pero por si acaso)
        coalesce(nullif(salary_min_amount, 0), nullif(salary_max_amount, 0)) as salary_min_amount,
        coalesce(nullif(salary_max_amount, 0), nullif(salary_min_amount, 0)) as salary_max_amount
    from offers
    where
        nullif(salary_min_amount, 0) is not null
        or nullif(salary_max_amount, 0) is not null
    qualify row_number() over (
        partition by job_url
        order by extraction_date desc, ingested_at desc, source_file desc
    ) = 1

),

annualized as (

    select
        *,
        case salary_interval
            when 'yearly' then 1
            when 'monthly' then 12
            when 'weekly' then 52
            when 'daily' then 260
            when 'hourly' then {{ var('hours_per_year') }}
        end as annualization_factor
    from with_salary

),

final as (

    select
        -- original
        annualized.job_url,
        annualized.site,
        annualized.salary_seen_date,
        annualized.salary_source,
        annualized.salary_interval,
        annualized.salary_currency,
        annualized.salary_min_amount,
        annualized.salary_max_amount,
        annualized.annualization_factor,
        rates.eur_per_unit,
        coalesce(annualized.salary_source = 'description', false) as is_salary_from_description,

        -- anual en EUR
        annualized.salary_min_amount * annualized.annualization_factor * rates.eur_per_unit
            as salary_min_eur_yearly,
        annualized.salary_max_amount * annualized.annualization_factor * rates.eur_per_unit
            as salary_max_eur_yearly,
        (annualized.salary_min_amount + annualized.salary_max_amount) / 2
        * annualized.annualization_factor * rates.eur_per_unit as salary_mid_eur_yearly,

        -- plausibilidad (en moneda original)
        coalesce(
            annualized.salary_min_amount >= ranges.min_amount
            and annualized.salary_max_amount <= ranges.max_amount,
            false
        ) as is_salary_plausible

    from annualized
    left join rates on annualized.salary_currency = rates.currency
    left join ranges on annualized.salary_interval = ranges.salary_interval

)

select * from final
