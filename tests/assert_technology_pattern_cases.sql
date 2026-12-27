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
    ('R', 'Programación en SQL, Python o R.', true),
    ('R', 'Consultas en SQL,R y herramientas de IA', true),
    ('R', 'Lenguajes como R/Java/Go', true),
    ('R', 'Dashboards in Python/SAS/R or similar', true),
    ('R', E'Requirements:\nR experience, including statistics', true),
    ('R', E'Our values:\nR\nespect', false),
    ('R', 'Skills in Java, R&D background', false),
    ('Excel', 'Manejo avanzado de Excel', true),
    ('Excel', 'You will excel at solving problems', false),
    ('Go', 'Backend in Rust, Go or Python', true),
    ('Go', 'Golang microservices', true),
    ('Go', 'Go to market strategy', false),
    ('Go', 'Strong knowledge of Go-to-Market processes', false),
    ('Go', 'Strong expertise in Go-lang', true),
    ('Go', 'Build production software in Go to improve Kubernetes', true),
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
