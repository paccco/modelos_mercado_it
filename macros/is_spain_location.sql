{#
    Heurística: ¿la ubicación en texto libre (location) está en España?
    Devuelve true / false, o null si location es nula (no se sabe).

    Reglas, en orden (revisadas sobre las ofertas con salario de prod, 2026-12):
      1. Formato de EE.UU. ("Ciudad, ST", "Ciudad, ST, US", "United States") -> false.
         Va primero: hay ciudades de EE.UU. con nombre español ("Valencia, CA", "Granada Hills, CA").
      2. Menciona España, una ciudad grande o una comunidad -> true.
         Falla con homónimos de otro país ("Valencia, Venezuela"); hoy no hay ninguno con salario.
      3. Lleva coma (", País" u otra región) -> false (p. ej. "Pereira, Risaralda, Colombia").
      4. Sin coma -> true: Glassdoor da municipios españoles sin país ("Terrassa", "Alcobendas")
         y LinkedIn áreas metropolitanas ("Greater Valladolid Metropolitan Area"). Las búsquedas
         son todas en España, así que un nombre suelto casi siempre es español (falla en
         casos sueltos como "Manhattan").
    La moneda no sirve como señal: Glassdoor da USD en ofertas españolas.
#}
{% macro is_spain_location(column) -%}
    case
        when {{ column }} is null then null
        when {{ column }} ilike '%united states%'
            or regexp_matches({{ column }}, ',\s*[A-Z]{2}(,\s*US)?$') then false
        when regexp_matches(
            strip_accents(lower({{ column }})),
            '(spain|espana|madrid|barcelona|malaga|granada|sevilla|seville|valencia|bilbao|zaragoza|andalu|catalu)'
        ) then true
        when {{ column }} like '%,%' then false
        else true
    end
{%- endmacro %}
