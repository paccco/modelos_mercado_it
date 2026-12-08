-- Silver / staging: tipado y limpieza 1:1 sobre bronze (una fila por fila de bronze).
-- Columnas tomadas del esquema de salida de python-jobspy. Si alguna no existe en
-- bronze, compruébalo con el subagente explorer (list_columns) antes de tocar nada.

with source as (

    select * from {{ source('scraper', 't_scrap_offers_b') }}

),

renamed as (

    select
        -- identificadores
        {{ clean_varchar('id') }} as offer_source_id,
        lower({{ clean_varchar('site') }}) as site,
        {{ clean_varchar('job_url') }} as job_url,
        {{ clean_varchar('job_url_direct') }} as job_url_direct,

        -- oferta
        {{ clean_varchar('title') }} as title,
        {{ clean_varchar('company') }} as company,
        {{ clean_varchar('location') }} as location,
        try_cast({{ clean_varchar('date_posted') }} as date) as date_posted,
        lower({{ clean_varchar('job_type') }}) as job_type,
        lower({{ clean_varchar('job_level') }}) as job_level,
        {{ clean_varchar('company_industry') }} as company_industry,
        try_cast(lower({{ clean_varchar('is_remote') }}) as boolean) as is_remote,
        {{ clean_varchar('description') }} as description,

        -- salario (sin normalizar: interval = yearly/monthly/weekly/daily/hourly)
        lower({{ clean_varchar('interval') }}) as salary_interval,
        try_cast({{ clean_varchar('min_amount') }} as double) as salary_min_amount,
        try_cast({{ clean_varchar('max_amount') }} as double) as salary_max_amount,
        upper({{ clean_varchar('currency') }}) as salary_currency,

        -- búsqueda que la encontró
        {{ clean_varchar('search_query') }} as search_query,
        {{ clean_varchar('search_location') }} as search_location,

        -- trazabilidad
        cast(extraction_date as date) as extraction_date,
        source_file,
        cast(ingested_at as timestamp) as ingested_at

    from source

)

select * from renamed
