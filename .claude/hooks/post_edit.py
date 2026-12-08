#!/usr/bin/env python3
"""PostToolUse (Edit/Write/MultiEdit): lint + validación de dbt.

  .sql -> sqlfluff fix + sqlfluff lint
  .py  -> ruff format + ruff check --fix
  models/, macros/, tests/, snapshots/, seeds/, *.yml del proyecto -> dbt parse

Si la herramienta no está instalada, se salta sin error. Si algo falla,
exit 2 y el error le llega a Claude para que lo corrija.
"""

import os
import shutil
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from _common import read_event  # noqa: E402

DBT_DIRS = ("models", "macros", "tests", "snapshots", "seeds", "analyses")
DBT_FILES = ("dbt_project.yml", "packages.yml", "profiles.yml")


def run(cmd, cwd, timeout=120):
    try:
        res = subprocess.run(cmd, cwd=cwd, capture_output=True, text=True, timeout=timeout, check=False)
        return res.returncode, (res.stdout + res.stderr).strip()
    except subprocess.TimeoutExpired:
        return 0, ""  # no bloquear por lentitud
    except OSError as exc:
        return 0, str(exc)


def main() -> None:
    event = read_event()
    ti = event.get("tool_input", {}) or {}
    path = Path(ti.get("file_path", ""))
    root = Path(os.environ.get("CLAUDE_PROJECT_DIR") or event.get("cwd") or ".").resolve()
    if not path.is_file():
        sys.exit(0)
    try:
        rel = path.resolve().relative_to(root)
    except ValueError:
        sys.exit(0)  # fuera del repo

    errors = []

    if path.suffix == ".sql" and shutil.which("sqlfluff"):
        run(["sqlfluff", "fix", "--quiet", "--force", str(rel)], root)
        code, out = run(["sqlfluff", "lint", "--disable-progress-bar", str(rel)], root)
        if code != 0:
            errors.append(f"sqlfluff lint en {rel}:\n{out[-3000:]}")

    if path.suffix == ".py" and shutil.which("ruff"):
        run(["ruff", "format", str(rel)], root)
        code, out = run(["ruff", "check", "--fix", str(rel)], root)
        if code != 0:
            errors.append(f"ruff en {rel}:\n{out[-3000:]}")

    touches_dbt = rel.parts and (rel.parts[0] in DBT_DIRS or str(rel) in DBT_FILES)
    if touches_dbt and path.suffix in (".sql", ".yml", ".yaml") and shutil.which("dbt"):
        if (root / "packages.yml").exists() and not (root / "dbt_packages").exists():
            print("dbt parse omitido: falta `dbt deps`.", file=sys.stderr)
        else:
            code, out = run(["dbt", "parse", "--quiet", "--target", "dev"], root, timeout=180)
            if code != 0:
                errors.append(f"dbt parse falló tras editar {rel}:\n{out[-3000:]}")

    if errors:
        print("\n\n".join(errors), file=sys.stderr)
        sys.exit(2)
    sys.exit(0)


if __name__ == "__main__":
    main()
