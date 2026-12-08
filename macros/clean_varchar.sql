{#
    Bronze se carga con all_varchar: normaliza vacíos y los restos de pandas
    ('nan', 'None', 'NaN') a NULL.
#}
{% macro clean_varchar(column) -%}
    case
        when lower(trim({{ column }})) in ('', 'nan', 'none', 'null') then null
        else trim({{ column }})
    end
{%- endmacro %}
