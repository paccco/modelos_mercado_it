{#
    Normaliza texto libre para comparar o agrupar (p. ej. offer_key):
    minúsculas, sin acentos, sin espacios en los bordes y con los espacios internos colapsados.
    No usar para mostrar: solo para claves.
#}
{% macro normalize_text(column) -%}
    regexp_replace(strip_accents(lower(trim({{ column }}))), '\s+', ' ', 'g')
{%- endmacro %}
