-- Cada tecnología del seed debe aparecer en alguna oferta. Si no, el patrón probablemente está mal
-- escrito (o la tecnología ya no se pide). Aviso, no error.
{{ config(severity='warn') }}

select technologies.technology
from {{ ref('technologies') }} as technologies
left join {{ ref('int_offer_technologies__detected') }} as detected
    on technologies.technology = detected.technology
where detected.job_url is null
