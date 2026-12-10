"""Stub de dbt_utils para el templater jinja de sqlfluff (no ejecuta dbt).

Solo tiene que producir SQL válido para que sqlfluff pueda parsear el modelo;
el SQL real lo genera dbt con el paquete instalado en dbt_packages.
"""


def generate_surrogate_key(field_list):
    """Devuelve un md5 sobre los campos.

    Aproximado: concat_ws salta los NULL y la macro real los sustituye por un literal.
    Solo afecta al lint, no al SQL que ejecuta dbt.
    """
    return "md5(concat_ws('-', " + ", ".join(field_list) + "))"
