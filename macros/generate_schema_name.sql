{#
    dev y prod viven en bases de datos distintas (db_dev / db_prod),
    así que usamos el esquema custom tal cual (silver, gold) en vez del
    comportamiento por defecto de dbt (<target_schema>_<custom>).
#}
{% macro generate_schema_name(custom_schema_name, node) -%}
    {%- if custom_schema_name is none -%}
        {{ target.schema }}
    {%- else -%}
        {{ custom_schema_name | trim }}
    {%- endif -%}
{%- endmacro %}
