{#
    Normaliza vacíos y restos de pandas ('nan', 'None', 'NaN', 'null') a NULL
    y quita espacios. Devuelve siempre VARCHAR.

    Bronze NO es todo VARCHAR: la autodetección del CSV tipa algunas columnas
    (date_posted DATE, min_amount/max_amount DOUBLE, is_remote BOOLEAN, year BIGINT).
    Por eso se castea a varchar antes del trim: así la macro no rompe si una columna
    cambia de tipo entre cargas. Aun así, para columnas ya tipadas, usa la columna
    directamente en staging en lugar de pasarla por aquí.
#}
{% macro clean_varchar(column) -%}
    case
        when lower(trim(cast({{ column }} as varchar))) in ('', 'nan', 'none', 'null') then null
        else trim(cast({{ column }} as varchar))
    end
{%- endmacro %}
