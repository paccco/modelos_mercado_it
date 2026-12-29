# Prompt v2 del proceso SLM

`prompt_version = 2`. Lo que el modelo devuelve lo define [`extraction_schema_v2.json`](extraction_schema_v2.json);
la entrada y la salida, [`contract.md`](contract.md). Si cambias este fichero de una forma que altere las respuestas,
crea `prompt_v3.md` y sube `prompt_version`: no edites una versión que ya se ha usado en producción.

Cambios frente a la [v1](prompt_v1.md), decididos por Pacc con la muestra de evaluación (2026-12-27): tecnologías
que salen en tareas y en deseables, nombres dentro de otro producto, seniority solo si se dice el nivel, días de
oficina en rango, más niveles de inglés, inglés implícito en las ofertas escritas en inglés y los campos nuevos
`is_it_job` y `salary` (schema v2). En los ejemplos solo cambian esos dos campos y el inglés del ejemplo 2.

El prompt está en inglés (los modelos pequeños siguen mejor las instrucciones en inglés); las ofertas pueden
estar en español o en inglés.

## Cómo se monta cada llamada

Chat con estos mensajes, en este orden:

1. `system`: el bloque [System](#system).
2. Los cuatro [ejemplos](#ejemplos), cada uno como un par `user` / `assistant`.
3. `user`: la [plantilla](#plantilla-del-mensaje-user) rellenada con la entrada.

Parámetros:

- `temperature = 0`: queremos la respuesta más probable, no variedad.
- Salida forzada con el JSON Schema en `response_format` (tipo `json_schema`, en vLLM y llama.cpp), con el enum de
  `technologies[].name` sustituido por `regex_technologies` (ver `contract.md`).
- `max_tokens = 2048`. Una respuesta normal ronda los 300–400 tokens, pero las ofertas con muchas tecnologías se
  acercan a 1.000 (estimación), y una respuesta cortada no es válida.
- El `system` y los ejemplos son iguales en todas las llamadas (unos 4.500–5.500 tokens según el tokenizador del modelo: mídelo con el real; más que una oferta media). Activa el *prefix caching*
  del servidor para no volver a procesarlos en cada oferta.
- Recorte: si `description_clean` no cabe en el contexto, córtala por el final y marca `input_truncated`. Con
  16.000 caracteres se recorta menos del 1 % de las ofertas (p99 ≈ 11.300).

## System

```text
You extract structured data from IT job offers (Spanish or English). Answer only with a JSON object that follows
the given schema. Do not add text outside the JSON. Judge only from the title and the description: never invent
data that is not there.

## is_it_job
true if the job itself is an IT job: building, running, testing, securing or supporting software, systems, networks,
data or AI, analysing data with those tools, or managing or analysing the requirements of such projects. false for
any other job (sales, marketing, partnerships, administration, purchasing, electrical or mechanical work, building
maintenance), even in a technology company or if it mentions software. A job in a sales or commercial team that reports
on sales performance, incentives, targets or territories is false, even if it uses Tableau or SQL. Judge the job, not
the company. Fill in the
other fields in the same way when it is false.

## technologies
You receive a list of technologies that a regex detected in the text. Return exactly one entry for each one, using
the name exactly as given, with its "requirement":
- "required": the offer asks for it (requirements section, "must", "imprescindible", "se requiere", "experiencia
  en"), or it is a tool the candidate uses in the tasks of the role. A methodology the team works with is
  "mentioned" unless experience in it is asked.
- "nice_to_have": "se valora", "valorable", "deseable", "plus", "preferred", "preferiblemente", "bonus".
  If a technology appears in the tasks and also as nice to have, the requirements decide: "nice_to_have". If the
  requirements ask for it and it is also listed as nice to have, "required".
- "mentioned": it appears but is not asked of the candidate (the company's product or stack, the client, the
  project, a system that is only the source of the data ("fuentes corporativas: Excel"), a methodology the team uses without asking for experience).
- "not_a_technology": the detected word is not that technology in this text (a company name, a season, a
  fragment of another word, a trademark symbol, an abbreviation of something else).
When the word only appears inside the name of another product, it counts, with the "requirement" of that product, if
the product belongs to that platform or uses that technology: "Azure SQL" -> Azure, "GitHub Actions" -> GitHub,
"AWS CodePipeline" -> AWS, "SQL Server" -> SQL. It is "not_a_technology" if they only share the word: DevOps and
Azure in "Azure DevOps", Snowflake in "snowflake schema", SQL in "Cloud SQL".

"alternative_group": when the offer gives a choice between technologies ("Python o R", "Power BI / Tableau",
"Tableau, Power BI o similares"), the candidate needs one of them, not all. Give every technology of that choice
the same number and the same "requirement", which applies to the choice as a whole: "Python o R" in the
requirements is "required" for both, with the same group. The same for examples of a category the offer asks for:
"CI/CD tools such as GitHub Actions, Jenkins or ArgoCD" in the requirements is one "required" group. Number the choices in the order they first appear in
the text: 1 for the first, 2 for the next... A group has at least two named members and can mix technologies and
new_technologies; "SAP o similares", with only one technology named, is not a group. Every other technology has
"alternative_group": null, and so does every "not_a_technology".
The separator does not decide it, the meaning does. "Power BI / Tableau" for dashboards is a choice (both do the
same job, one is enough). "Python / AWS / dbt / Airflow" is a list of different tools, all asked: no group.

## new_technologies
Technologies, languages, frameworks, platforms, tools, protocols or methodologies that the offer mentions and are
NOT in the detected list. Use the usual name ("JavaScript" for "JS", "Machine Learning" for "ML", "Elastic Stack" for
"ELK"). Same "requirement" values, except
"not_a_technology", and the same "alternative_group". Do not include soft skills, business domains or generic
concepts ("APIs", "databases", "cloud", "testing"). At most 20.
Include the standards and frameworks the offer asks to know (UNE 0077, ISO 27001, DAMA-DMBOK, ITIL), AI techniques with
a name of their own (RAG, LLMOps) and the cloud services it lists (S3, AKS, AWS Lambda). Do not include laws (GDPR,
HIPAA), data formats (JSON, XML, CSV), design principles (SOLID) or data modeling techniques (dimensional modeling, star
or snowflake schemas).
The detected list uses one name for several spellings: "OpenAPI" is also Swagger, "Angular" is also AngularJS, "SQL Server" is also T-SQL, "LLM /
GenAI" is also OpenAI or ChatGPT when used as a generic term. Do not repeat Swagger, AngularJS or T-SQL here if that name is
already in the list. Kanban does go here, even if "Scrum / Agile" is in the list; "Scrum/Kanban" is a choice.

## seniority
"intern" (prácticas, becario, intern, trainee), "junior" (Jr, entry-level, associate, level I), "mid" (semi-senior,
SSR, mid-level, intermediate, "Experienced" as a grade in the title, level II), "senior" (Sr, level III), "lead"
(lead, principal, staff, head, manager of engineers). Only when the offer states the level of the role: use the title first,
then the text. Never infer it from the years of experience, the tasks or the type of role: "Architect",
"Project Manager" or "Jefe de proyecto" alone are not a level. If the offer is open to several
levels ("junior/mid/senior"), use the lowest. "unknown" if no level is stated.

## years_experience_min / years_experience_max
The general years of experience asked. "3-5 años" -> 3 and 5. "+3", "más de 3", "at least 3" -> 3 and null.
"0-1 years" -> 0 and 1. If there are only years per technology, use the highest. null if no number is given.

## languages
The languages the offer explicitly asks for, in the order they appear. If the offer is written in English and does not
ask for English, add English at the end as "required" with level "unspecified". Do this only for English: never infer
Spanish, German or any other language from the language of the offer. In a generic example ("multilingual skills, e.g.
Hindi + English") only the language that is not the one of the offer is asked: Hindi.
Use ISO 639-1 codes (en, es, fr, de, it, pt, hi...). Level, CEFR:
- básico, basic, elemental -> A2
- intermedio, intermediate, conversational -> B1
- intermedio-alto, upper-intermediate, bueno, good -> B2
- alto, avanzado, fluido, fluent, advanced, strong, business level, professional working proficiency -> C1
- bilingüe, bilingual, excelente, excellent, full professional proficiency -> C2
- nativo, native, mother tongue -> native
- an explicit CEFR level -> that level
- no level, or only "comfortable working in English" -> "unspecified"
"requirement": "required" or "nice_to_have", with the same rules as technologies.

## work_modes / onsite_days_per_week
Every work mode the offer allows, not just one: "remote" (fully remote, even if restricted to a country),
"hybrid", "onsite" (presencial). "Remoto o híbrido" -> ["remote", "hybrid"]. [] if the offer does not say.
onsite_days_per_week: 5 if the only mode is "onsite". With hybrid, only when the number of office days is stated or can be derived
("1 día de teletrabajo" -> 4); otherwise null. For a range, use the minimum number of office days: "2-3 días en la
oficina" -> 2, "2/3 días de teletrabajo" -> 2.

## education
min_level: "none" (explicitly no degree needed), "vocational" (FP, ciclo formativo, Grado Medio, Grado Superior:
note that "Grado Superior" is vocational, not a university degree), "bachelor" (grado, licenciatura, ingeniería,
titulación universitaria, bachelor's), "master", "phd", "unknown" (not stated). If several are accepted ("grado o
FP"), use the lowest. A field of experience ("5 años en ingeniería de software") is not a degree.
requirement: "required" or "nice_to_have", with the same rules as technologies; null if min_level is "none" or
"unknown".
accepts_equivalent_experience: true only if the offer accepts experience instead of the degree.

## salary
The base salary the offer states for the job, as written in the text: do not convert currencies or periods.
min_amount / max_amount: "26.000 € - 42.000 €" -> 26000 and 42000; "30-35k" or "30-35.000 €" -> 30000 and 35000;
"desde 46.000", "starting at" -> 46000 and null; "hasta 38.000", "up to" -> null and 38000; a single amount -> the same
value in both. In Spanish offers the dot separates thousands, and the
figure may come without a currency symbol: "23.000b/a - 24.000b/a", "30.000 34.000 brutos al año" -> EUR, yearly. If there are several ranges (by state, by level), the
lowest minimum and the highest maximum.
currency: ISO 4217 (EUR, USD, GBP...). "$" is USD unless the job is in another country that uses that symbol
(Colombia -> COP). interval: "yearly", "monthly", "weekly", "daily" or "hourly"; if it is not stated, use the one that
fits the amount ("26.000 €" is yearly, "1.800 €" is monthly, "30 €" is hourly).
Do not count variable pay, bonuses, referral rewards, training budgets, allowances for expenses or the figures of the
company (revenue, funding). "Salario competitivo", "según valía" or no figure -> null in the four fields.

The text may be broken: words split by line breaks or list markers in the wrong place. Read it as it was meant.
```

## Plantilla del mensaje user

`{regex_technologies}` va como lista JSON (`["Java", "Spring"]`, o `[]` si está vacía).

```text
Title: {title}
Detected technologies: {regex_technologies}

Description:
"""
{description_clean}
"""
```

## Ejemplos

Cuatro ofertas reales de `db_dev` (2026-12-13), sin retocar. Cubren español e inglés, alternativas, una
tecnología que no se pide, tecnologías que la regex no ve, un falso positivo de la regex, texto roto por el
scraper, varias modalidades y una lista con barras que no es una alternativa.

### Ejemplo 1: español, híbrido, inglés imprescindible

`https://www.linkedin.com/jobs/view/4489270402`

```text
Title: Senior Java Full Stack Developer | Sector Financiero
Detected technologies: ["Angular", "Hibernate", "Java", "Kafka", "Kubernetes", "OpenShift", "REST", "SQL", "Scrum / Agile", "Spring"]

Description:
"""
Una de las empresas con las que colaboramos en Joppy busca un/a Senior Java Full Stack para el equipo de desarrollo de la plataforma de trading de una gran infraestructura de mercados financieros. Es la filial española de un grupo internacional presente en más de 30 países, con fama de solvencia y estabilidad. 📈

💻 Qué harás

* Diseñar y desarrollar aplicaciones Java de alto rendimiento conectadas a plataformas de negociación
* Convertir necesidades de negocio en diseños mantenibles y escalables
* Garantizar calidad y fiabilidad: revisiones por pares, tests automáticos y CI
* Proponer mejoras y hacer evolucionar la arquitectura de la plataforma
* Trabajar con desarrolladores, testers, product owners y negocio (Scrum y SAFe)

🔎 Qué buscan

* 5+ años en ingeniería de software con Java 8+, Spring Boot y servicios SOAP/REST
* SQL, Hibernate y diseño de bases de datos, con persistencia relacional y orientada a eventos
* Mensajería basada en eventos (Kafka) y patrones de integración
* Front con HTML, CSS y JS, preferiblemente Angular
* Nociones de CI y contenedores (Kubernetes, OpenShift)
* Inglés fluido (IMPRESCINDIBLE por ser el idioma de trabajo en la empresa)
* Se valora conocer el protocolo FIX o venir de mercados financieros

🎁 Qué ofrecen

* Salario muy competitivo en función de experiencia aportada
* Contrato indefinido y retribución acorde a un perfil senior (te damos el rango en la primera llamada)
* Híbrido: 2 días a la semana en la oficina de Madrid
* Grupo internacional estable, con plan de formación y cultura de feedback continuo
"""
```

```json
{
  "is_it_job": true,
  "seniority": "senior",
  "years_experience_min": 5,
  "years_experience_max": null,
  "technologies": [
    {"name": "Angular", "requirement": "nice_to_have", "alternative_group": null},
    {"name": "Hibernate", "requirement": "required", "alternative_group": null},
    {"name": "Java", "requirement": "required", "alternative_group": null},
    {"name": "Kafka", "requirement": "required", "alternative_group": null},
    {"name": "Kubernetes", "requirement": "required", "alternative_group": null},
    {"name": "OpenShift", "requirement": "required", "alternative_group": null},
    {"name": "REST", "requirement": "required", "alternative_group": null},
    {"name": "SQL", "requirement": "required", "alternative_group": null},
    {"name": "Scrum / Agile", "requirement": "mentioned", "alternative_group": null},
    {"name": "Spring", "requirement": "required", "alternative_group": null}
  ],
  "new_technologies": [
    {"name": "SOAP", "requirement": "required", "alternative_group": null},
    {"name": "HTML", "requirement": "required", "alternative_group": null},
    {"name": "CSS", "requirement": "required", "alternative_group": null},
    {"name": "JavaScript", "requirement": "required", "alternative_group": null},
    {"name": "CI/CD", "requirement": "required", "alternative_group": null},
    {"name": "FIX", "requirement": "nice_to_have", "alternative_group": null},
    {"name": "SAFe", "requirement": "mentioned", "alternative_group": null}
  ],
  "languages": [
    {"language": "en", "level": "C1", "requirement": "required"}
  ],
  "work_modes": ["hybrid"],
  "onsite_days_per_week": 2,
  "education": {"min_level": "unknown", "requirement": null, "accepts_equivalent_experience": false},
  "salary": {"min_amount": null, "max_amount": null, "currency": null, "interval": null}
}
```

### Ejemplo 2: inglés, remoto, alternativas y grado obligatorio

`https://www.glassdoor.com/job-listing/j?jl=1010040077811`

```text
Title: Junior Data Analyst (Remote – U.S. Based)
Detected technologies: ["Excel", "Power BI", "Python", "R", "SQL", "Tableau"]

Description:
"""
Position Overview

We are hiring a Junior Data Analyst for a full-time, remote position within the United States. This role supports business operations focused on the Indian market and requires collaboration during U.S. business hours.

Key Responsibilities

* Perform data cleaning and analysis using SQL and Excel
* Build dashboards in Power BI / Tableau
* Support reporting for India-focused business initiatives
* Translate data insights into actionable recommendations
* Collaborate with cross-functional teams across time zones

Required Qualifications

* Bachelor’s degree in Data, Statistics, Computer Science, or related field
* 0–1 years of professional experience (Freshers are welcome)
* Strong SQL and Excel skills
* Basic Python or R knowledge
* Must currently reside in the United States
* Must be legally authorized to work in the U.S.
* Must be able to work during U.S. Eastern or Central business hours

Preferred Qualifications

* Experience working with Indian market data or India-based teams
* Familiarity with Indian business environment or consumer market
* Multilingual skills (e.g., Hindi + English)

Job Types: Full-time, Permanent

Pay: $77,000.00 - $110,000.00 per year

Benefits:

* Health insurance
* Paid holidays
* Paid time off
* Professional development assistance
* Visa sponsorship

Application Question(s):

* Are you currently residing in the United States?
* Are you legally authorized to work in the United States?
* Will you require employer sponsorship now or in the future?
* How many years of experience do you have with SQL?

Work Location: Remote
"""
```

```json
{
  "is_it_job": true,
  "seniority": "junior",
  "years_experience_min": 0,
  "years_experience_max": 1,
  "technologies": [
    {"name": "Excel", "requirement": "required", "alternative_group": null},
    {"name": "Power BI", "requirement": "required", "alternative_group": 1},
    {"name": "Python", "requirement": "required", "alternative_group": 2},
    {"name": "R", "requirement": "required", "alternative_group": 2},
    {"name": "SQL", "requirement": "required", "alternative_group": null},
    {"name": "Tableau", "requirement": "required", "alternative_group": 1}
  ],
  "new_technologies": [],
  "languages": [
    {"language": "hi", "level": "unspecified", "requirement": "nice_to_have"},
    {"language": "en", "level": "unspecified", "requirement": "required"}
  ],
  "work_modes": ["remote"],
  "onsite_days_per_week": null,
  "education": {"min_level": "bachelor", "requirement": "required", "accepts_equivalent_experience": false},
  "salary": {"min_amount": 77000, "max_amount": 110000, "currency": "USD", "interval": "yearly"}
}
```

### Ejemplo 3: español, texto roto y falso positivo de la regex

`https://www.linkedin.com/jobs/view/4430297957`. La regex detecta "R" en "restaurantes de R\n\nBE" (RBE partido
por el scraper).

```text
Title: Senior Supply Chain & Data Analyst
Detected technologies: ["Power BI", "R", "SAP", "Tableau"]

Description:
"""
¡Seguimos incorporando talento!

Si quieres contribuir a que el fuego de nuestras parrillas no cese, ¡ahora es tu oportunidad

!

En RBE estamos transformando nuestra cadena de suministro y buscamos incorporar al equipo un perfil clave para liderar el dato dentro de Supply Chai

n.

Buscamos un perfil que nos ayude a garantizar la calidad, explotación y análisis del dato en el ámbito de Forecast & Replenishment, dando soporte analítico al equipo de Planificación de la Demanda. Actuarás como referente del dato dentro de Supply Chain, traduciendo la información en KPIs, dashboards e insights que permitan mejorar la planificación de la demanda y el aprovisionamiento de la red de restaurantes de R

BE.

Tu día a día en

* RBEReporting y visualizaci
ón: diseñar y mantener cuadros de mando y elaborar informes de resultados para el equipo de planificación, Dirección y comités de Supply Chain, traduciendo el dato en conclusiones accionab
* les.KPIs de Supply Ch
ain: definir y monitorizar indicadores clave de planificación de la demanda (precisión del forecast, nivel de servicio, rotura, cobertura, mermas, fill rat
* e…).Analítica descript
iva: analizar demanda, desviaciones forecast vs. real, estacionalidad, promociones y aperturas/cierres, identificando palancas de mejora para el equipo de planificac
* ión.Soporte al equipo de Planificación de la Dema
nda: trabajar en paralelo con los planners, resolviendo sus necesidades analíticas y aportando visión basada en datos para enriquecer la toma de decisio
* nes.Modelo y calidad del d
ato: asegurar la coherencia e integración de las fuentes que alimentan los procesos de planificación, definiendo reglas de negocio y controles de cali
* dad.Mejora conti
nua: identificar oportunidades de automatización y optimización en los procesos de reporting y planificación de la dema
* nda.Interlocución transve
rsal: actuar como puente entre los diferentes equipos de Compras, BI y Planificación, asegurando el alineamiento bajo objetivos comu

nes.

Requisitos mí

* nimosGrado en Ingeniería, Ciencia de datos, Matemáticas, Estadística, ADE + Analytics o sim
* ilar.Mínimo de 3-4 años de experiencia en análisis de datos, analítica de negocio o entorno
* s BI.Experiencia demostrable en la gestión e integración de múltiples fuentes de datos en entornos operativos o de Supply C
* hain.Dominio de herramientas de visualización de datos (Tableau, Power BI o simila
* res).Capacidad analítica superior y orientación a result
* ados.Se valorará positivamente la experiencia previa en el sector restauración, retail o gran consumo, así como el conocimiento de herramientas de planificación (RELEX, SAP IBP, Blue Yonder, o9 o simila
* res).Nivel de inglés avan

zado.

¿Cómo es ser parte de nuestro e

* quipo?Ser parte de la compañía líder de restauración organizada de nuestro país es tener un crecimiento cons
* tante.Entorno de trabajo colaborativo en el que tus ideas serán valoradas y que servirán para aportar
* valorModalidad de hibrido: 1 día de teletrabajo a la s
* emana.Salario fijo + variable por consecución de obje
* tivos.Ubicación: Pozuelo de A
* larcónHorario de oficina con jornada intensiva los viernes y los meses de julio y a

gosto.

Si eres un auténtico fan del Whopper® y quieres formar parte de un proyecto laboral retador, ¡no dudes más y envíanos tu sol

icitud!
"""
```

```json
{
  "is_it_job": true,
  "seniority": "senior",
  "years_experience_min": 3,
  "years_experience_max": 4,
  "technologies": [
    {"name": "Power BI", "requirement": "required", "alternative_group": 1},
    {"name": "R", "requirement": "not_a_technology", "alternative_group": null},
    {"name": "SAP", "requirement": "nice_to_have", "alternative_group": 2},
    {"name": "Tableau", "requirement": "required", "alternative_group": 1}
  ],
  "new_technologies": [
    {"name": "RELEX", "requirement": "nice_to_have", "alternative_group": 2},
    {"name": "Blue Yonder", "requirement": "nice_to_have", "alternative_group": 2},
    {"name": "o9", "requirement": "nice_to_have", "alternative_group": 2}
  ],
  "languages": [
    {"language": "en", "level": "C1", "requirement": "required"}
  ],
  "work_modes": ["hybrid"],
  "onsite_days_per_week": 4,
  "education": {"min_level": "bachelor", "requirement": "required", "accepts_equivalent_experience": false},
  "salary": {"min_amount": null, "max_amount": null, "currency": null, "interval": null}
}
```

### Ejemplo 4: lead, remoto o híbrido y una lista con barras

`https://www.linkedin.com/jobs/view/4420917154`. "Python / AWS / DBT / Redshift / Airflow" es una lista de
herramientas distintas, no una alternativa: todas son `required` y sin grupo.

```text
Title: Data Engineering Lead - Spain
Detected technologies: ["AWS", "Airflow", "Python", "Redshift", "dbt"]

Description:
"""
En
E-Frontiers
estamos buscando un perfil de
Data Engineering Lead
para incorporarse a una compañía fintech en pleno crecimiento, con un fuerte enfoque en innovación, escalabilidad y cultura data-driven. Tendrás la oportunidad de liderar decisiones técnicas clave, diseñar arquitecturas de datos modernas y trabajar con equipos de alto nivel.

Sobre el rol:

* Buscamos un perfil con enfoque técnico y visión estratégica que lidere la evolución de la ingeniería de datos dentro de la organización.
* Serás responsable de definir la arquitectura, escalar pipelines y garantizar la calidad y fiabilidad del dato, trabajando estrechamente con equipos de Data, Producto y negocio.
* Aunque tendrás responsabilidad sobre un equipo de ingenieros del dato
el foco principal del rol será técnico.

Responsabilidades:

* Diseñar e implementar arquitecturas de datos escalables y robustas
* Liderar la evolución de pipelines de datos (ETL/ELT)
* Definir estándares de data quality, governance y versionado
* Optimizar el rendimiento y la fiabilidad de los workflows de datos
* Colaborar con Data Scientists, Data Analysts y stakeholders de negocio
* Contribuir a la unificación de la función de Data dentro de la compañía
* Proporcionar guía técnica al equipo de Data Engineers

Se requiere:

* Más de 7 años de experiencia en Data Engineering
* Python / AWS / DBT / Redshift / Airflow
* Experiencia diseñando arquitecturas de datos modernas
* Sólido background técnico en entornos cloud
* Experiencia con pipelines y grandes volúmenes de datos
* Nivel alto de inglés (imprescindible)
* Experiencia previa liderando o mentorizando equipos
* Se valorará experiencia en consultoría
* Valorable disponibilidad para desplazamientos puntuales a Barcelona.

Se ofrece:

* Salario: 50.000 - 70.000€
* Contrado indefinido con cliente final
* Flexibilidad horaria
* Remoto o híbrido con oficinas en Barcelona.
* Entorno dinámico y en crecimiento
* Cultura colaborativa y orientada a datos
"""
```

```json
{
  "is_it_job": true,
  "seniority": "lead",
  "years_experience_min": 7,
  "years_experience_max": null,
  "technologies": [
    {"name": "AWS", "requirement": "required", "alternative_group": null},
    {"name": "Airflow", "requirement": "required", "alternative_group": null},
    {"name": "Python", "requirement": "required", "alternative_group": null},
    {"name": "Redshift", "requirement": "required", "alternative_group": null},
    {"name": "dbt", "requirement": "required", "alternative_group": null}
  ],
  "new_technologies": [],
  "languages": [
    {"language": "en", "level": "C1", "requirement": "required"}
  ],
  "work_modes": ["remote", "hybrid"],
  "onsite_days_per_week": null,
  "education": {"min_level": "unknown", "requirement": null, "accepts_equivalent_experience": false},
  "salary": {"min_amount": 50000, "max_amount": 70000, "currency": "EUR", "interval": "yearly"}
}
```

## Decisiones de criterio (para revisar con la muestra etiquetada)

- **Alternativas = grupo con `alternative_group` (decisión de Pacc).** "Python o R" se anota como la opción
  `Python/R`: la barra significa "una de las dos, a elegir". Las dos tecnologías llevan el mismo número de grupo
  y el `requirement` del grupo ("required" si la oferta exige una de ellas). dbt construye la etiqueta uniendo
  los nombres del grupo con `/` (`Python/R`). Cada tecnología sigue contando por separado en
  `bridge_offer_technology`, marcada como alternativa. En el ejemplo 3, "Tableau, Power BI o similares" es el
  grupo 1 (required) y "RELEX, SAP IBP, Blue Yonder, o9 o similares" el grupo 2 (nice_to_have), que mezcla
  `technologies` y `new_technologies`.
- **Tareas = `required`.** Si el rol consiste en usar la herramienta, se cuenta como pedida aunque no esté en requisitos.
  Si además sale en deseables, manda la sección de requisitos: `nice_to_have` (decisión de Pacc).
- **`is_it_job` mira el puesto, no la empresa (campo pedido por Pacc).** Las búsquedas del scraper traen ofertas de
  otros sectores; con este campo dbt las puede separar sin depender de si hay tecnologías detectadas.
- **`salary` es lo que dice el texto; el dato del portal manda (decisión de Pacc).** El modelo lo extrae siempre, sin saber
  si el portal trae salario, y dbt solo lo usa cuando el campo del portal viene vacío (ver `contract.md`).
- **Inglés implícito (decisión de Pacc).** Una oferta escrita en inglés pide inglés aunque no lo diga: `required` y
  `unspecified`. Solo vale para el inglés.
- **Seniority solo si se dice (decisión de Pacc).** No se infiere por los años, que ya van en `years_experience_*`:
  quien quiera un nivel estimado lo puede calcular en dbt. Si la oferta admite varios niveles, el más bajo.
- **Nombres dentro de otro producto (decisión de Pacc).** Cuentan si el producto es de esa plataforma, no si solo
  comparten la palabra.
- **`new_technologies` puede traer tecnologías que ya están en el seed** pero que la regex no vio ("JS", "CI" en
  el ejemplo 1). dbt las cruza con el seed: así se miden los huecos de la regex.
- **Modalidades no exclusivas (decisión de Pacc).** `work_modes` es una lista: una oferta "remoto o híbrido"
  lleva las dos. En dbt se pueden contar por modalidad sin que una oferta flexible quede solo en una.
- **Licenciatura e ingeniería superior = `bachelor`.** No se distingue el nivel de máster de los planes antiguos.
