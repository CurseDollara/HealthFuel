"""Localize already imported UniTools recipe units. Preview by default."""
from __future__ import annotations

import argparse
from collections import Counter
import copy
from datetime import datetime, timezone
import json
from pathlib import Path
import sys
from urllib.parse import quote

import httpx

from ingredient_units import localize_ingredient_line, remaining_english_units


def plan_changes(docs):
    changes = []
    unknown = Counter()
    seen = 0
    for doc in docs:
        if doc.get("type") != "recipe" or doc.get("source") != "unitools":
            continue
        if not doc["_id"].startswith("recipe:unitools:"):
            continue
        seen += 1
        old = doc.get("ingredients")
        if not isinstance(old, list) or not all(isinstance(x, str) for x in old):
            raise ValueError(f"Неожиданный формат ингредиентов: {doc['_id']}")
        translated = [localize_ingredient_line(line) for line in old]
        for line in translated:
            unknown.update(remaining_english_units(line))
        if translated != old:
            new = copy.deepcopy(doc)
            new["ingredients"] = translated
            new["updated_at"] = datetime.now(timezone.utc).isoformat()
            changes.append((doc, new))
    return seen, changes, unknown


def read_recipes(client, base):
    # The built-in primary index restricts the scan to UniTools recipe IDs.
    response = client.get(
        base + "/_all_docs",
        params={
            "startkey": json.dumps("recipe:unitools:"),
            "endkey": json.dumps("recipe:unitools:\ufff0"),
            "include_docs": "true",
        },
    )
    response.raise_for_status()
    rows = response.json()["rows"]
    return [row["doc"] for row in rows if isinstance(row.get("doc"), dict)]


def apply_changes(client, base, changes):
    written, failed = 0, 0
    for start in range(0, len(changes), 50):
        batch = [new for _, new in changes[start:start + 50]]
        response = client.post(base + "/_bulk_docs", json={"docs": batch})
        response.raise_for_status()
        results = response.json()
        if len(results) != len(batch):
            raise RuntimeError("CouchDB вернула неполный ответ; проверьте состояние базы.")
        for row in results:
            if row.get("ok"):
                written += 1
            else:
                failed += 1
                print("Не обновлён:", row.get("id"), row.get("error"))
    print(f"Обновлено: {written}. Ошибок: {failed}.")
    return 1 if failed else 0


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--apply", action="store_true", help="Записать изменения")
    args = parser.parse_args()
    try:
        # Same settings as the original import script; no credentials printed.
        from settings import COUCHDB_DB, COUCHDB_URL

        base = f'{COUCHDB_URL.rstrip("/")}/{quote(COUCHDB_DB, safe="")}'
        with httpx.Client(timeout=60) as client:
            docs = read_recipes(client, base)
            seen, changes, unknown = plan_changes(docs)
            print(f"Найдено рецептов UniTools: {seen}. Требуют обновления: {len(changes)}.")
            for old, new in changes[:5]:
                for a, b in zip(old["ingredients"], new["ingredients"]):
                    if a != b:
                        print(" ", a, "→", b)
                        break
            if unknown:
                print("Неизвестные обозначения (оставлены без изменений):", dict(unknown))
            if not args.apply:
                print("Предварительная проверка. База не изменена.")
                return 0
            if not changes:
                print("Обновление не требуется.")
                return 0

            # Store a readable backup of the affected public recipes outside Git.
            backend = Path(__file__).resolve().parent
            backup = backend.parent.parent / (
                "HealthFuel_recipe_units_backup_"
                + datetime.now().strftime("%Y%m%d_%H%M%S_%f") + ".json"
            )
            with backup.open("x", encoding="utf-8") as file:
                json.dump([old for old, _ in changes], file, ensure_ascii=False, indent=2)
            print("Резервная копия исходных документов:", backup)
            return apply_changes(client, base, changes)
    except httpx.HTTPStatusError as error:
        print("Ошибка CouchDB: HTTP", error.response.status_code, file=sys.stderr)
        return 1
    except httpx.HTTPError as error:
        print("Не удалось выполнить запрос CouchDB:", type(error).__name__, file=sys.stderr)
        return 1
    except (ValueError, RuntimeError, OSError, ImportError) as error:
        print("Ошибка:", error, file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
