-- Cada nombre del seed company_types debe casar con alguna empresa de dim_company (y no dos
-- nombres del seed con la misma clave). Si falla: errata en el seed o cambio en normalize_company_name.
{{ config(severity='warn') }}

with types as (

    select
        company_name,
        {{ normalize_company_name('company_name') }} as company_name_normalized
    from {{ ref('company_types') }}

)

select
    types.company_name,
    types.company_name_normalized,
    count(*) over (partition by types.company_name_normalized) as seed_names_with_same_key
from types
left join {{ ref('dim_company') }} as dim_company
    on types.company_name_normalized = dim_company.company_name_normalized
qualify dim_company.company_id is null or seed_names_with_same_key > 1
