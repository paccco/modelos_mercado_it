-- Gold / dimensión: una fila por tecnología del diccionario (seed technologies).
-- Los patrones de búsqueda se quedan en silver: gold solo expone nombre, categoría y si es ambigua.

select
    {{ dbt_utils.generate_surrogate_key(['technology']) }} as technology_id,
    technology,
    category,
    is_ambiguous
from {{ ref('technologies') }}
