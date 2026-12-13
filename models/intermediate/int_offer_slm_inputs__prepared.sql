-- Silver / intermediate: entrada del proceso SLM (repo aparte), una fila por oferta (job_url) con description.
-- Contrato en docs/slm/contract.md: el proceso solo lee este modelo y nunca calcula el hash por su cuenta.
--
--   description_clean   -> description sin escapes de markdown (\), sin negritas (**), con NBSP como espacio y con espacios y
--                          saltos de línea colapsados. Sin recortar: el recorte depende del contexto del modelo.
--   regex_technologies  -> tecnologías del seed detectadas por la regex (fase 1), ordenadas. El SLM las clasifica.
--   input_hash          -> md5 de todo lo que se manda al modelo (title, description_clean, regex_technologies).
--                          Es la clave de la caché: varias ofertas con la misma entrada comparten extracción,
--                          y si cambia el seed y cambia la lista de una oferta, cambia su hash y se reprocesa.

with offers as (

    select
        job_url,
        site,
        first_seen_date,
        description,
        coalesce(title, '') as title
    from {{ ref('int_offers__deduplicated') }}
    where description is not null

),

cleaned as (

    select
        job_url,
        site,
        first_seen_date,
        title,
        trim(
            regexp_replace(
                regexp_replace(
                    regexp_replace(
                        -- chr(160): espacio duro (NBSP), que [ \t] no colapsa
                        replace(replace(replace(description, '\', ''), '**', ''), chr(160), ' '),
                        '[ \t]+', ' ', 'g'
                    ),
                    ' ?\n ?', chr(10), 'g'
                ),
                '\n{3,}', chr(10) || chr(10), 'g'
            )
        ) as description_clean
    from offers

),

technologies as (

    select
        job_url,
        list_sort(list(technology)) as regex_technologies
    from {{ ref('int_offer_technologies__detected') }}
    group by job_url

),

final as (

    select
        cleaned.job_url,
        cleaned.site,
        cleaned.first_seen_date,
        cleaned.title,
        cleaned.description_clean,
        md5(concat_ws(
            chr(30),
            cleaned.title,
            cleaned.description_clean,
            array_to_string(coalesce(technologies.regex_technologies, []::varchar []), '|')
        )) as input_hash,
        coalesce(technologies.regex_technologies, []::varchar []) as regex_technologies,
        length(cleaned.description_clean) as description_clean_chars
    from cleaned
    left join technologies on cleaned.job_url = technologies.job_url

)

select * from final
