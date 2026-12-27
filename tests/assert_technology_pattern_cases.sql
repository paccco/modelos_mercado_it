-- Casos fijos de los patrones del seed technologies: si alguno da un resultado distinto del
-- esperado, se ha roto un patrón (sobre todo los ambiguos). No lee datos reales.

with cases (technology, sample_text, expected) as (

    values
    ('R', 'Experiencia con Python o R para análisis', true),
    ('R', 'Régimen General de la Seguridad Social', false),
    ('R', 'R&D department', false),
    ('R', 'Programming in Python/R is a plus', true),
    ('R', 'denial and A/R workflows', false),
    ('R', 'Experience with SAP R/3', false),
    ('Excel', 'Manejo avanzado de Excel', true),
    ('Excel', 'You will excel at solving problems', false),
    ('Go', 'Backend in Rust, Go or Python', true),
    ('Go', 'Golang microservices', true),
    ('Go', 'Go to market strategy', false),
    ('Go', 'Scripting in Python, GO, Powershell', true),
    ('Go', 'We build our integrations in Go.', true),
    ('Go', 'Creators of Pokémon GO and other games', false),
    ('REST', 'Diseño de APIs REST', true),
    ('REST', 'Get some rest after work', false),
    ('React', 'ReactJS developer', true),
    ('React', 'Able to react to incidents', false),
    ('.NET', 'Stack C#/.NET Core', true),
    ('.NET', 'Visit www.empresa.net', false),
    ('C++', 'Strong C++ skills', true),
    ('Java', 'JavaScript only', false),
    ('Spring', 'Java and Spring Boot', true),
    ('Spring', 'Start date spring 2027', false)

)

select
    cases.technology,
    cases.sample_text,
    cases.expected
from cases
inner join {{ ref('technologies') }} as technologies on cases.technology = technologies.technology
where regexp_matches(cases.sample_text, technologies.pattern) != cases.expected
