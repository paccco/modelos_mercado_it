# Muestra de evaluación v1: notas para la revisión

**Estado: revisada por Pacc (2026-12-27).** Las 100 etiquetas de `labels/` las escribió Claude aplicando `prompt_v2.md`,
y Pacc las ha revisado una a una. Con las decisiones de abajo ya incorporadas, son la respuesta correcta con la que
se medirá el SLM.

`review.json` guarda la revisión tal como la hizo Pacc: 78 ofertas aprobadas y 22 con una nota. `approved: false` no
significa que quede algo pendiente: las 22 notas están aplicadas o resueltas (decisiones 8, 9 y 11) y el fichero no se ha
tocado después.

## Ficheros
- `offers/NNN.md`: la oferta tal como la recibe el modelo (título, lista de la regex y `description_clean`).
- `labels/NNN.json`: la respuesta correcta. Si hay que corregirla, se edita el JSON directamente.
- `index.csv`: `job_url`, `input_hash`, site, idioma y estrato (`ambiguous`: la regex detecta Go, Oracle, R, Spring o
  Swift; `empty`: la regex no detecta nada; `general`: el resto). El estrato es el del
  sorteo: con el seed ampliado, 085 sería `ambiguous` y 094 `empty`.
- Todas las etiquetas cumplen `extraction_schema_v2.json` y las reglas de validación de `contract.md`. Si las cambias,
  mantén eso: en `technologies` exactamente una entrada por cada tecnología de la lista de la regex.

Recuento: 719 tecnologías de la regex (512 `required`, 166 `nice_to_have`, 32 `mentioned`,
9 `not_a_technology`) y 489 en `new_technologies`, contando cada una por oferta. Seniority: 53 `unknown`, 29 `senior`,
11 `junior`, 3 `lead`, 3 `intern` y 1 `mid`.

## Decisiones de Pacc (2026-12-27)
Aplicadas a las etiquetas y a `prompt_v2.md`.

1. **Requisitos frente a tareas.** Si una tecnología sale en las tareas y además en deseables, manda la sección de
   requisitos: `nice_to_have` (022, 033, 038, 051, 055). Sin cambios en las etiquetas.
2. **Productos que contienen el nombre de otra tecnología.** Cuenta si el producto es de esa plataforma o usa esa
   tecnología (Azure SQL → Azure, GitHub Actions → GitHub, AWS CodePipeline → AWS, SQL Server → SQL) y es
   `not_a_technology` si solo comparte la palabra (Azure DevOps, snowflake schema, Cloud SQL). Cambia 065: AWS pasa a
   `required`.
3. **Seniority sin nivel explícito: `unknown`.** No se infiere por los años, las tareas ni el tipo de puesto. Si la oferta admite
   varios niveles, el más bajo (008 y 098: junior). Pasan a `unknown` 32 ofertas; 29 se habían inferido por los años y 3 por otras pistas (063 por el tono de las tareas, 066
   por ser VIE, 088 por ser arquitecto). Cuentan como nivel explícito "Associate" y "Engineer I" (junior),
   "Engineer III" (senior) y "Experienced" en el título (mid). "Jefe de proyecto" y "Project Manager" son un puesto,
   no un nivel: 089 pasa de `lead` a `senior`, que es lo que dice la oferta.
4. **Años por tecnología.** El mayor (019, 093). Sin cambios.
5. **Días de oficina en rango.** El mínimo: 087 se queda en 2 y 015 ("2/3 días de teletrabajo") pasa a 2.
6. **Niveles de inglés.** "strong", "business level" y "professional working proficiency" → C1; "comfortable working
   in English" → `unspecified`. Sin cambios en las etiquetas.
7. **Ofertas fuera de alcance** (no IT o de EE. UU.). Se quedan en la muestra: el SLM también las va a recibir.

8. **Campo nuevo `is_it_job`.** Dice si el puesto es de IT; cuenta el puesto, no la empresa. 12 ofertas son `false`:
   011, 012, 013, 047, 048, 050, 054, 068, 073, 077, 094 y 095. Las discutibles:
   - `false`: 047 (prueba videojuegos, pero la localización), 050 (alianzas comerciales de DevTools), 068 (prácticas
     de operaciones, perfil de económicas), 054 (informes de ventas e incentivos en un equipo comercial, aunque use
     Tableau y SQL; decisión de Pacc), 073 (automatización industrial: esquemas eléctricos, PLC) y 077 (marketing
     de bases de datos).
   - `true`: 016 (SCADA, pero con integración, pruebas de software y SQL) y 098 (analista de negocio en un equipo Scrum).

9. **Correcciones de la revisión (ofertas 001-020), aplicadas a toda la muestra.**
   - Un sistema que solo es la fuente de los datos es `mentioned` (006: Excel).
   - Las normas y marcos que se piden van en `new_technologies` (006: UNE 0077; 035: ISO 27001). Las leyes (GDPR, HIPAA),
     los formatos de datos (JSON, XML) y los principios de diseño (SOLID) no.
   - Faltaban tecnologías: DDD (003), SCADA y HMI (016), SFTP, SharePoint y Google Drive (022), LLMOps (030, 040), RAG
     (033, 035, 037, 040, 060, 065, 076) y servicios cloud (027, 040, 044, 061, 071).
   - Un nombre que la regex ya recoge con otro no se repite: Swagger es OpenAPI (003, 008) y T-SQL es SQL Server (017; se
     quita de 082).
   - Ofertas no IT: basta con que `is_it_job` esté bien. El resto se mira por encima y no se distingue grado de posgrado
     (013). Al medir el SLM, sus demás campos no cuentan.

10. **Campo nuevo `salary`** (mínimo, máximo, moneda y periodo). 26 ofertas traen cifra; el resto, los cuatro campos null.
    En gold solo se usa si el campo del portal viene vacío. Las menos claras:
    - 022: "30.000€ bruto anual + 5.000€ variable" -> 30000 en los dos: el variable no cuenta.
    - 052: 55500-78000; los 89.000 a los que se puede llegar con el tiempo no cuentan.
    - 083 y 100: varios rangos según el estado -> el mínimo más bajo y el máximo más alto.
    - 087: "Tarifa máxima: 30-35 €/hora" -> 30-35 por hora.
    - 013: pesos colombianos (COP), al mes por el importe.

11. **Correcciones de la revisión (ofertas 021-100), aplicadas a toda la muestra.**
    - **Inglés implícito:** una oferta escrita en inglés que no lo pide lleva `en`, `unspecified` y `required`. Cambia 36
      ofertas. La 053 no, porque está en alemán.
    - **Presencial = 5 días de oficina** (030, 043, 057).
    - **Salarios sin símbolo de moneda:** 031 ("23.000b/a - 24.000b/a") y 090 ("30.000 34.000 brutos al año").
    - **Tecnologías que faltaban:** Elastic Stack (021; en 030 estaba como ELK), Random Forest (033) y Machine Learning cuando
      solo pone "ML" (040; 089 como `mentioned`).
    - **Técnicas de modelado** (dimensional, star y snowflake schema): no son tecnologías y no se anotan (043).
    - 067: Presto pasa a `required` y sale del grupo con Impala, que sigue `nice_to_have`.
    - Ya estaban en la etiqueta: Vertex AI (035), Bedrock, Lambda y ECS (040), EKS y Cognito (061). AngularJS (036) es
      Angular en el seed.
    - **Listas "such as X, Y or Z" en requisitos:** se quedan `required` con grupo, que ya significa "basta con una" (065, sin
      cambios; decisión de Pacc).
    - **Kanban** se anota aparte aunque la regex dé "Scrum / Agile" (088; ya estaba así en 018, 024 y 046).
    - 082: faltaba Microsoft AJAX Control Toolkit. 085: Go ya estaba en la etiqueta.
    - 032: Python se queda en `nice_to_have` ("strong plus" y también en tareas: decisión 1).

## Cambios en el seed `technologies` hechos con esta muestra
- **Nuevas:** REST, Trino, OAuth, RabbitMQ, JUnit, Entity Framework, OpenAPI (incluye Swagger), MLOps y GitHub Copilot.
- **R:** ahora tiene que ir entre espacios o paréntesis ("Python o R", "(R)"), y se aceptan "Python/R", "SQL/R" y
  "R/RStudio". Deja de detectar "A/R", "SAP R/3" o "ARM Cortex-A/R": sobre `db_dev` son 85 ofertas menos.
  Después se amplió porque perdía menciones reales ("**R**", "SQL,R", "R/Java", "Python o R." a final de frase): 123
  ofertas más y una menos, sin cambios en la muestra.
- **Go:** solo con espacios entraba ruido ("Pokémon GO", "GO Voyages"), así que se ha ampliado el patrón que había:
  acepta "GO" junto a otros lenguajes ("Python, GO") y "in/with/en Go". Son 242 ofertas más y no se pierde ninguna.
  Después se aceptó "Go-lang" y se excluyó "with/of/de Go-..." ("Go-to-Market", "Go-Live"): 9 ofertas más y 5 falsos
  positivos menos.
- Con eso, la lista de la regex y el `input_hash` de 40 ofertas de la muestra han cambiado (`build_sample.py
  --refresh`). Las tecnologías nuevas han pasado de `new_technologies` a `technologies` con el mismo `requirement`.
  En el ejemplo 1 del prompt, REST ha pasado igualmente a la lista de la regex.

## Fallos de la regex que siguen abiertos
- No detecta: "metodologías ágiles" (014), "No-SQL" (036), "Google" como GCP (036), "Spring" en "Struts, Spring,
  Linux" (096), "Kafkа" con "а" cirílica (040), "JS" y "CI" (ejemplo 1 del prompt), "ML" como Machine Learning (040, 089).
- Falsos positivos: Snowflake en "snowflake schemas" (043), R entre un espacio y un salto de línea por un texto
  cortado (ejemplo 3 del prompt), y los casos del punto 2.

## Dudas por oferta
- 001: "Contratación indefinida + teletrabajo" -> remote (podría ser hybrid).
- 002: "teletrabajo flexible" + ticket "para trabajadores presenciales" -> hybrid (inferido). Kafka/RabbitMQ como grupo.
- 004: "Node.js (Express) y/o Java (Spring Boot)": grupo 1 con Node.js, Express, Java y Spring (elección de stack, no de una tecnología suelta).
- 005: Azure detectado por "Azure OpenAI" dentro de la lista de plataformas LLM (grupo 1).
- 008: "Full Stack (junior/mid/senior)" con "a partir de 1 año" -> junior (admite varios niveles: el más bajo).
- 011: oferta no IT (operador de planta). work_modes [] aunque es una planta: la oferta no dice modalidad.
- 013: oferta no IT (Colombia). "Especialización en SST" es posgrado: lo dejo en bachelor (el grado es lo que se exige como base).
- 014: oferta bilingüe euskera/castellano. "Agile" en 015 va a new_technologies porque la regex no detectó "metodologías ágiles": revisar el patrón del seed.
- 015: "Híbrido 2/3 días de teletrabajo" -> onsite_days_per_week 2 (el mínimo).
- 016: listas "como X, Y o similares" de productos SCADA y de protocolos como grupos nice_to_have; "Windows y/o Linux" como grupo required.
- 017/019: "DevOps" detectado solo dentro de "Azure DevOps" -> not_a_technology (la regex debería no contar DevOps dentro de Azure DevOps). En 019 "SQL" solo aparece en "SQL Server": lo dejo required.
- 017: "hasta un 80% en remoto y 20% presencial" -> 1 día de oficina.
- 018/019: metodologías: 018 "participación en ceremonias Scrum/Kanban" = mentioned (del equipo); 019 "AGILE / SCRUM" en REQUERIDO = required.
- 019: Azure DevOps aparece en REQUERIDO y en VALORABLE: gana required. Años solo por tecnología (.NET +6, Angular +2) -> 6.
- 020: "amplia experiencia" sin nivel ni años -> seniority unknown.
- 021: "entornos cloud (AWS, Azure, GCP)" como grupo (una basta). "ECE y/o ECK" y "Kubernetes y/o OpenShift" como grupos.
- 022: Snowflake/dbt/Airflow son el stack del equipo pero en requisitos "muy valorable ... Snowflake, dbt o Airflow": nice_to_have en grupo (gana el requisito sobre la tarea). Excel = mentioned (se va a sustituir).
- 024: "Agile (SCRUM/Kanban)" como grupo required.
- 025: prácticas: "Python, SQL u otras", "Airflow, Prefect, cron u orquestadores", "Power BI, Streamlit o dashboards internos" como grupos required (tareas). "Cursando el Máster" -> master required.
- 026: "GitHub" detectado dentro de "GitHub Actions": lo dejo required (usar GitHub Actions implica GitHub); distinto de DevOps en "Azure DevOps". new_technologies pasaba de 20: he quitado XML, API Blueprint y Prettier. "alrededor de 3 años" -> 3/null.
- 027: "facilidades para trabajar desde donde quieras" + oficina -> hybrid (podría ser también remote). Databricks como único ejemplo "p. ej." -> required sin grupo.
- 028: "bibliotecas (por ejemplo, Pandas, NumPy...)" y "como PuLP, Pyomo" como grupos required (ejemplos de una categoría).
- 029: Architect sin nivel explícito -> unknown.
- 032: "Comfortable in agile, iterative delivery environments" en el perfil -> Scrum / Agile required. Título "100%" no es modalidad -> work_modes [].
- 033: LLM / GenAI está en tareas y en "Valoraremos": gana el requisito (nice_to_have). Lo mismo en 022.
- 034: "metodologías ... o frameworks Ágiles (Scrum o SAFe) dependiendo del proyecto" -> mentioned.
- 036: "JavaScript" se detecta también en el texto de Joppy (no es de la oferta); lo dejo nice_to_have por "HTML+JS+CSS" en valorable. "No-SQL" y "Google" no los ve la regex -> NoSQL y GCP en new_technologies.
- 038: herramientas IA en tareas ("ChatGPT, Claude, Cursor, GitHub Copilot u otras") y otra vez en "Muy valorable": gana el requisito (nice_to_have, sin grupo).
- 040: Kafka escrito con "а" cirílica en la oferta ("Kafkа"): la regex no lo ve; va a new_technologies.
- 043: "snowflake schemas" -> Snowflake not_a_technology (falso positivo real). "Your experience with Oracle, Cognos, and Redshift will be valuable" -> Oracle y Redshift nice_to_have (Cognos required porque vuelve a salir en requisitos). "Environmental Conditions: Office" -> onsite.
- 044: oferta truncada (empieza a mitad de frase): años desconocidos. "(Jenkins, GitHub Actions, Azure DevOps)" como grupo de ejemplos de CI/CD.
- 045: lista de tecnologías "con las que trabajarás o interactuarás" -> mentioned (GCP, Elasticsearch, Jenkins). "(pref. Maven and git)" -> nice_to_have.
- 046: stack del equipo ('We do this by using...') = required (herramientas que usará). Vue está en el stack y en el grupo 'Vue, React, Angular': lo dejo en el grupo required. 'Business level English' -> C1.
- 048: oferta de marketing (no IT). 'Strong written and verbal English' -> C1.
- 050: 'Recent graduate ... or 2-5 years' -> años 0/5 y bachelor con accepts_equivalent_experience true (graduado o experiencia). Associate -> junior.
- 051: React y FastAPI salen en tareas y en "one or more of: Python, SQL, React, FastAPI, Power Automate, Power Query": un solo grupo required (gana el requisito).
- 052: "Bachelor + 5 años, o Master + 3, o experiencia equivalente" -> 5/null y bachelor con accepts true. "Software Engineer III" -> senior. "(e.g., Docker, Kubernetes)" y "(e.g., MySQL, DynamoDB, Redis)" son listas (cosas distintas), sin grupo.
- 053: oferta en alemán: no anoto idiomas (no los pide). Certificaciones "Azure, AWS, GCP, Databricks, Informatica oder Snowflake" como grupo nice_to_have.
- 054: no IT (decisión 8). Título "Associate" -> junior aunque pide 2-5 años (el título manda según el prompt). "Home office + visitas a la oficina según necesidad" -> remote.
- 055: integraciones con WhatsApp y OpenAI/Anthropic en tareas, pero "LLM integrations" y "WhatsApp" en nice to have: gana el requisito.
- 056: "Azure" solo aparece dentro de "Azure DevOps" -> not_a_technology (como DevOps).
- 057: "Exceptional English" -> C2 (tabla: excellent -> C2).
- 058: "Willingness to learn ... React, Redux" -> mentioned (no piden experiencia). "Fully remote within Spain, option to work from Bilbao office" -> remote.
- 060: LangChain solo sale en las tareas ("LangGraph, Pydantic AI, AG2, LangChain, or similar") y en requisitos sin él: un único grupo required con todos los frameworks de agentes. "Machine Learning" solo como trayectoria alternativa ("software, ML or AI engineering experience") -> mentioned.
- 063: "assist ... under guidance" suena a junior, pero no dice el nivel -> unknown.
- 064: "DevOps Engineer – Experienced" (escala de T-Systems junior/experienced/senior) -> mid. "Willingness to learn Kubernetes" -> mentioned.
- 065: "AWS" solo dentro de "AWS CodePipeline", que es una opción del grupo de herramientas CI -> required (decisión 2). Remoto o híbrido -> ["remote","hybrid"].
- 066: VIE (programa francés para recién titulados) no es un nivel explícito -> unknown. "Degree from a Business or Engineering school" -> bachelor: la oferta no pide máster (decisión de Pacc).
- 067: Trino no está en el seed y es el núcleo de la oferta: candidata clara al seed.
- 068: prácticas para estudiantes en activo -> education bachelor required (en curso). "Comfortable working in English" -> en unspecified.
- 069: oferta de EE. UU. (Seattle) en la muestra de España. "at least three days a week in office" -> hybrid, 3. "(SQL/NoSQL)" como grupo.
- 070: "SQL" solo dentro de "Cloud SQL" -> not_a_technology (mismo criterio que DevOps en Azure DevOps). Oferta de EE. UU. que exige ciudadanía estadounidense.
- 071: "(PostgreSQL, MySQL, Redis, DynamoDB or similar)" y "(Datadog, Grafana, Prometheus, CloudWatch, etc.)" como grupos required. React o Vue "where applicable" -> grupo nice_to_have.
- 072: "Python/R" en las tareas es una elección -> grupo 1 required (decisión de Pacc). Python sale también en "Python, SQL or Tableau", pero solo cabe en un grupo: SQL y Tableau quedan como grupo 2 required. Tableau también sale en preferidas: gana el requisito, y QuickSight y Power BI son el grupo 3 nice_to_have.
- 073: "No prior professional engineering experience is required" -> años 0/null. "Basic knowledge of PLCs, HMIs, SCADA systems ... or ..." como grupo required.
- 074: hybrid (60 % en oficina = 3 días) o remote según dónde vivas -> ["hybrid","remote"], onsite 3. Stack mainframe ("such as: CICS, COBOL, JCL...") como lista required, no como alternativa.
- 075: "UI libraries similar to ngx-bootstrap, Chart.js" en lo que esperan -> grupo required; amCharts solo en nice to have.
- 076: "JIRA or other Agile methodologies/tools" -> grupo required Jira + Scrum / Agile.
- 077: marketing de bases de datos: MongoDB, MySQL, PostgreSQL y MariaDB son el producto del que se hace marketing -> mentioned. GitHub required ("can work in, or can learn to work in GitHub").
- 078: Google (EE. UU.). Flume y Spanner salen solo en tareas -> required por la regla de tareas, aunque son herramientas internas de Google.
- 079: aquí "DevOps" es el puesto ("Senior DevOps Engineer") y no solo parte de "Azure DevOps" -> required. "CI/CD tools (preferably Azure DevOps or Github Actions)" -> CI/CD required y el grupo Azure DevOps/GitHub Actions nice_to_have.
- 080: "Professional working proficiency in English" -> C1; no está en la tabla CEFR del prompt. "Agile" solo en beneficios -> mentioned.
- 081: Netflix (EE. UU.), "Senior Analytics Engineer" (nivel 5) -> senior. "tools like Apache Airflow" con un único ejemplo -> required sin grupo.
- 082: el título dice "BI Developer", pero la oferta es de desarrollo .NET full stack. Web API, JSON y XML no se anotan; Microsoft AJAX Control Toolkit sí (nota de Pacc). GIS "preferred" -> los mapas como nice_to_have.
- 083: "Horizon Portal" (herramienta interna) no se anota. "Agentic coding" no es una tecnología concreta.
- 084: "Azure" detectado dentro de "Azure SQL" (sí es Azure cloud) -> se mantiene con el mismo requirement (nice_to_have). "Experience with Fabric, Azure SQL, ... or Python" -> lista de cosas distintas, sin grupo.
- 085: "Python, GO, Powershell" -> grupo required; Go ya lo detecta la regex desde la ampliación del patrón. Sin seniority explícito -> unknown.
- 086: "Machine Learning" detectado dentro de "Azure Machine Learning", que forma grupo nice con MLflow. "Azure Cosmos DB or other NoSQL databases" ("X u otros") -> sin grupo, los dos nice_to_have.
- 087: "presencialidad 2-3 días" -> onsite_days_per_week 2 (el mínimo); el schema solo admite un entero. "Inglés B2 alto" -> B2.
- 088: arquitecto sin años ni nivel explícito -> unknown. "AWS y/o Azure", "Kafka / Confluent" y "Jenkins, GitLab CI/CD o similares" como grupos required, y "Scrum/Kanban" también (como en 024); "Terraform o herramientas de IaC" es un "X o similares" con un solo nombre -> sin grupo.
- 089: "Senior IA Jefe de Proyecto" -> senior. "Sistemas multi agente" y "frameworks de agentes" son genéricos: no se anotan.
- 090: "Si tienes GitHub, añádelo" -> mentioned. La lista final de la oferta y "Con qué:" se toman como stack required.
- 091: BBVA, oferta de gestión: GenAI solo como ámbito de producto -> mentioned. "RESTful APIs" sale únicamente en la lista "Skills" de LinkedIn -> required.
- 092: "QuickSight o, en su defecto, Power BI, Qlik Sense, QlikView o Tableau" -> un único grupo required. "PySpark" -> Spark nice_to_have.
- 093: cada tecnología pide sus años (ASP.NET 10, C# 5...) -> years_experience_min = 10, el mayor.
- 094: no es una oferta IT (venta de climatización). La regex ya no detecta la "R" de "HVAC/R".
- 095: no es una oferta IT (mantenimiento de edificios). "High School Degree" -> education none.
- 096: la regex no detectó "Spring" en "Struts, Spring, Linux" -> va en new_technologies aunque está en el seed; conviene revisar por qué no saltó. Es una oferta de 2019 que se ha vuelto a publicar.
- 097: el texto dice "hybrid, at least three office days" y también lleva "#LI-Remote" -> hybrid, 3 (el hashtag es de LinkedIn). "Associate's or bachelor's" -> vocational, el nivel más bajo que admiten.
- 098: Business Analyst I y II en la misma oferta, con requisitos distintos -> seniority junior (el nivel más bajo) y años null. La vía más baja de titulación es "High School" -> none.
- 099: sin nivel en el título y 5+ años -> unknown.
- 100: CDS, AMDP y OData en "CDS views, AMDP, OData, or related" -> grupo required, aunque OData también sale en tareas. AWS, Azure y GCP solo en la presentación de la empresa -> mentioned.
