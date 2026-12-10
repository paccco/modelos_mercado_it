{#
    Clave de empresa a partir del nombre en texto libre. Pasos:
      1. minúsculas, sin acentos, sin puntos ni comas ("S.L." -> "sl"); - / | ( ) como espacio;
         " and " como "&" ("Crate and Barrel" = "Crate & Barrel");
      2. fuera todo lo que no sea letra, número o & (® ™ emojis ’ +…: "Product Madness 📱" = "Product Madness");
      3. sin prefijo "the", "grupo" o "group" ("The Adecco Group" -> "adecco", "Grupo Tecdata" -> "tecdata");
      4. sin sufijos legales o de país al final, repetidos ("Airbus Defence and Space SAU",
         "Accenture España", "Indra Group"): sl, slu, sa, sau, inc, llc, ltd, limited, gmbh, corp,
         corporation, group, grupo, espana, spain, plc, bv, sas, srl, ag, co;
      5. sin espacios ("Social Point" = "Socialpoint", "Service Now" = "ServiceNow").
    No junta filiales ni unidades ("Capgemini" / "Capgemini Engineering" quedan aparte): es
    deliberado. Si el resultado queda vacío (nombre que es solo un sufijo, o en otro alfabeto)
    devuelve el nombre en minúsculas y sin espacios. Nulo si el nombre es nulo.
    No reutiliza normalize_text porque el templater de sqlfluff no resuelve una macro dentro de otra.
#}
{% macro normalize_company_name(column) -%}
    {%- set cleaned -%}
        trim(regexp_replace(
            regexp_replace(
                replace(
                    regexp_replace(
                        regexp_replace(strip_accents(lower(trim({{ column }}))), '[.,]', '', 'g'),
                        '[-/|()]', ' ', 'g'
                    ),
                    ' and ', ' & '
                ),
                '[^a-z0-9& ]', ' ', 'g'
            ),
            '\s+', ' ', 'g'
        ))
    {%- endset -%}
    coalesce(
        nullif(
            replace(
                regexp_replace(
                    regexp_replace({{ cleaned }}, '^(the|grupo|group) ', ''),
                    '( (sl|slu|sa|sau|inc|llc|ltd|limited|gmbh|corp|corporation|group|grupo|espana|spain|plc|bv|sas|srl|ag|co))+$',
                    ''
                ),
                ' ', ''
            ),
            ''
        ),
        nullif(regexp_replace(lower(trim({{ column }})), '\s+', '', 'g'), '')
    )
{%- endmacro %}
