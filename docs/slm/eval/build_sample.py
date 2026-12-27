"""Saca la muestra de evaluación del SLM (sample_v1) de db_dev y la escribe en ficheros.

Una oferta por input_hash, estratificada por site e idioma (heurística: más ' de ' que ' the '), con una parte
fija de ofertas con tecnologías ambiguas (Go, Oracle, R, Spring, Swift) y otra sin ninguna tecnología detectada.
Descriptions de hasta 9.000 caracteres (p95 aprox.), para que etiquetar sea viable.

Escribe en docs/slm/eval/sample_v1/:
  index.csv          id, job_url, input_hash, site, lang, stratum
  offers/<id>.md     título, tecnologías detectadas y description_clean (lo que ve el modelo)

Las etiquetas (labels/<id>.json) se escriben a mano y no las toca este script.
Uso, desde la raíz del repo y con MOTHERDUCK_TOKEN cargado: python docs/slm/eval/build_sample.py

Con --refresh no se sortea de nuevo: se reescriben las mismas ofertas de index.csv (por job_url) con el
input_hash y las tecnologías detectadas actuales, por ejemplo tras cambiar el seed technologies. Después hay
que poner al día las etiquetas: technologies debe tener una entrada por cada tecnología detectada.
"""

import csv
import json
import sys
from pathlib import Path

import duckdb

OUT = Path(__file__).parent / "sample_v1"
SEED = 0.42
MAX_CHARS = 9000
AMBIGUOUS = ["Go", "Oracle", "R", "Spring", "Swift"]
# (site, lang) -> número de ofertas; suman 100
QUOTAS = {
    ("linkedin", "es"): 38,
    ("linkedin", "en"): 30,
    ("glassdoor", "en"): 18,
    ("glassdoor", "es"): 6,
    ("indeed", "en"): 8,
}
SHARE_AMBIGUOUS = 0.25
SHARE_EMPTY = 0.08

QUERY = """
with by_hash as (
    select
        input_hash,
        any_value(job_url order by job_url) as job_url,
        any_value(site) as site,
        any_value(title) as title,
        any_value(description_clean) as description_clean,
        any_value(regex_technologies) as regex_technologies
    from silver.int_offer_slm_inputs__prepared
    group by input_hash
),

labeled as (
    select
        *,
        case
            when (length(lower(description_clean)) - length(replace(lower(description_clean), ' de ', ''))) / 4
                > (length(lower(description_clean)) - length(replace(lower(description_clean), ' the ', ''))) / 5
                then 'es'
            else 'en'
        end as lang,
        case
            when len(regex_technologies) = 0 then 'empty'
            when len(list_intersect(regex_technologies, $ambiguous)) > 0 then 'ambiguous'
            else 'general'
        end as stratum
    from by_hash
    where length(description_clean) <= $max_chars
)

select * from labeled order by md5(input_hash || $seed)
"""


def offer_text(oid: str, o: dict) -> str:
    return (
        f"# {oid} · {o['site']} · {o['lang']} · {o['stratum']}\n\n"
        f"- job_url: {o['job_url']}\n"
        f"- input_hash: {o['input_hash']}\n\n"
        f"Title: {o['title']}\n"
        f"Detected technologies: {json.dumps(list(o['regex_technologies']), ensure_ascii=False)}\n\n"
        f"Description:\n\"\"\"\n{o['description_clean']}\n\"\"\"\n"
    )


def refresh() -> None:
    with open(OUT / "index.csv", newline="", encoding="utf-8") as f:
        index = list(csv.DictReader(f))
    con = duckdb.connect("md:db_dev")
    rows = con.execute(
        "select job_url, input_hash, title, description_clean, regex_technologies"
        " from silver.int_offer_slm_inputs__prepared where list_contains($urls, job_url)",
        {"urls": [r["job_url"] for r in index]},
    ).fetchall()
    cols = ["job_url", "input_hash", "title", "description_clean", "regex_technologies"]
    current = {r[0]: dict(zip(cols, r, strict=True)) for r in rows}
    missing = [r["id"] for r in index if r["job_url"] not in current]
    if missing:
        raise SystemExit(f"Ofertas que ya no están en la entrada: {missing}")
    for r in index:
        o = {**current[r["job_url"]], "site": r["site"], "lang": r["lang"], "stratum": r["stratum"]}
        r["input_hash"] = o["input_hash"]
        (OUT / "offers" / f"{r['id']}.md").write_text(offer_text(r["id"], o), encoding="utf-8")
    with open(OUT / "index.csv", "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=["id", "job_url", "input_hash", "site", "lang", "stratum"])
        w.writeheader()
        w.writerows(index)
    print(f"{len(index)} ofertas actualizadas en {OUT}")


def main() -> None:
    if "--refresh" in sys.argv:
        refresh()
        return
    if any((OUT / "labels").glob("*.json")):
        raise SystemExit(f"{OUT} ya tiene etiquetas: otro sorteo las descuadraría. Usa --refresh.")
    con = duckdb.connect("md:db_dev")
    rows = con.execute(QUERY, {"ambiguous": AMBIGUOUS, "max_chars": MAX_CHARS, "seed": str(SEED)}).fetchall()
    cols = [d[0] for d in con.description]
    offers = [dict(zip(cols, r, strict=True)) for r in rows]

    picked = []
    for (site, lang), n in QUOTAS.items():
        pool = [o for o in offers if o["site"] == site and o["lang"] == lang]
        n_amb, n_empty = round(n * SHARE_AMBIGUOUS), round(n * SHARE_EMPTY)
        want = {"ambiguous": n_amb, "empty": n_empty, "general": n - n_amb - n_empty}
        for stratum, k in want.items():
            chosen = [o for o in pool if o["stratum"] == stratum][:k]
            if len(chosen) < k:
                raise SystemExit(f"Faltan ofertas en {site}/{lang}/{stratum}: {len(chosen)} de {k}")
            picked += chosen

    (OUT / "offers").mkdir(parents=True, exist_ok=True)
    (OUT / "labels").mkdir(exist_ok=True)
    with open(OUT / "index.csv", "w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow(["id", "job_url", "input_hash", "site", "lang", "stratum"])
        for i, o in enumerate(picked, 1):
            oid = f"{i:03d}"
            w.writerow([oid, o["job_url"], o["input_hash"], o["site"], o["lang"], o["stratum"]])
            text = offer_text(oid, o)
            (OUT / "offers" / f"{oid}.md").write_text(text, encoding="utf-8")
    print(f"{len(picked)} ofertas en {OUT}")


if __name__ == "__main__":
    main()
