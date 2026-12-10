-- Gold / dimensión: una fila por empresa (nombre normalizado con normalize_company_name).
-- Los atributos se eligen entre todas las ofertas de la empresa:
--   company_name     -> la variante más corta (suele ser la que no lleva sufijo: "Indra" frente a
--                       "Indra Group"); a igual longitud, la más frecuente
--   company_industry -> el sector más frecuente, prefiriendo LinkedIn (Indeed usa otra taxonomía)
--   company_logo     -> el logo de la oferta vista más recientemente
--   linkedin_url     -> la URL de LinkedIn más frecuente
--   company_type     -> seed company_types (se normaliza al unir); 'employer' si no está

with offers as (

    select * from {{ ref('int_offers__deduplicated') }}
    where company_name_normalized is not null

),

types as (

    select
        {{ normalize_company_name('company_name') }} as company_name_normalized,
        company_type
    from {{ ref('company_types') }}
    -- dos nombres del seed con la misma clave duplicarían empresas (lo avisa el test singular)
    qualify row_number() over (partition by company_name_normalized order by company_type) = 1

),

companies as (

    select distinct company_name_normalized
    from offers

),

names as (

    select
        company_name_normalized,
        company as company_name
    from offers
    group by company_name_normalized, company
    qualify row_number() over (
        partition by company_name_normalized
        order by length(company), count(*) desc, company
    ) = 1

),

industries as (

    select
        company_name_normalized,
        company_industry
    from offers
    where company_industry is not null
    group by company_name_normalized, company_industry
    qualify row_number() over (
        partition by company_name_normalized
        order by max(case when site = 'linkedin' then 1 else 0 end) desc, count(*) desc, company_industry
    ) = 1

),

logos as (

    select
        company_name_normalized,
        company_logo
    from offers
    where company_logo is not null
    qualify row_number() over (
        partition by company_name_normalized
        order by last_seen_date desc, company_logo asc
    ) = 1

),

linkedin_urls as (

    select
        company_name_normalized,
        company_url as linkedin_url
    from offers
    where site = 'linkedin' and company_url is not null
    group by company_name_normalized, company_url
    qualify row_number() over (
        partition by company_name_normalized
        order by count(*) desc, company_url
    ) = 1

)

select
    {{ dbt_utils.generate_surrogate_key(['companies.company_name_normalized']) }} as company_id,
    companies.company_name_normalized,
    names.company_name,
    coalesce(types.company_type, 'employer') as company_type,
    industries.company_industry,
    logos.company_logo,
    linkedin_urls.linkedin_url
from companies
inner join names on companies.company_name_normalized = names.company_name_normalized
left join industries on companies.company_name_normalized = industries.company_name_normalized
left join logos on companies.company_name_normalized = logos.company_name_normalized
left join linkedin_urls on companies.company_name_normalized = linkedin_urls.company_name_normalized
left join types on companies.company_name_normalized = types.company_name_normalized
