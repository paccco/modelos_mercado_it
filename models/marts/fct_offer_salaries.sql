-- Gold / hecho: una fila por oferta con salario (subconjunto de fct_offers, unir por offer_id).
-- Para medianas de mercado filtra is_salary_plausible y, si aplica, is_spain.

with salaries as (

    select * from {{ ref('int_offer_salaries__normalized') }}

),

offers as (

    select
        job_url,
        location
    from {{ ref('int_offers__deduplicated') }}

)

select
    {{ dbt_utils.generate_surrogate_key(['salaries.job_url']) }} as offer_id,
    salaries.site,
    {{ is_spain_location('offers.location') }} as is_spain,

    -- origen
    salaries.salary_seen_date,
    salaries.salary_source,
    salaries.is_salary_from_description,

    -- como lo da el portal
    salaries.salary_interval,
    salaries.salary_currency,
    salaries.salary_min_amount,
    salaries.salary_max_amount,

    -- normalizado: anual y en EUR
    salaries.annualization_factor,
    salaries.eur_per_unit,
    salaries.salary_min_eur_yearly,
    salaries.salary_max_eur_yearly,
    salaries.salary_mid_eur_yearly,
    salaries.is_salary_plausible

from salaries
inner join offers on salaries.job_url = offers.job_url
