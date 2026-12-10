-- times_reposted tiene que ser igual en todas las URLs de una offer_key y valer count(*) - 1
-- (solo para ofertas con location: sin ella times_reposted es null).
select offer_key
from {{ ref('int_offers__deduplicated') }}
where location is not null
group by offer_key
having count(distinct times_reposted) > 1 or max(times_reposted) <> count(*) - 1
