"""One-time migration of recipe documents to stored nutrition per 100 g."""
from __future__ import annotations

import argparse
from collections import Counter
import json
from datetime import datetime, timezone
from pathlib import Path
import sys
from urllib.parse import quote

import httpx
from recipe_nutrition import normalize_recipe_document


def read_recipes(client, base):
    # All HealthFuel recipes have IDs starting with "recipe:".
    response = client.get(
        base + "/_all_docs",
        params={"startkey": json.dumps("recipe:"), "endkey": json.dumps("recipe:\ufff0"),
                "include_docs": "true"},
    )
    response.raise_for_status()
    rows = response.json()["rows"]
    return [row["doc"] for row in rows
            if isinstance(row.get("doc"), dict) and row["doc"].get("type") == "recipe"]


def plan_changes(docs):
    changes = []
    categories = Counter()
    inconsistent = 0
    for doc in docs:
        if doc.get("type") != "recipe" or not doc.get("_id", "").startswith("recipe:"):
            continue
        if doc.get("nutrition_basis") == "per_100g":
            continue
        if not doc.get("_rev"):
            raise ValueError(f"Нет ревизии рецепта {doc['_id']}")
        try:
            new = normalize_recipe_document(doc)
        except (KeyError, ValueError, TypeError, OverflowError) as error:
            raise ValueError(f"Не удалось проверить рецепт {doc['_id']}: {error}") from error
        new["updated_at"] = datetime.now(timezone.utc).isoformat()
        changes.append((doc, new))
        categories[new["serving_weight_category"]] += 1
        inconsistent += int(new["nutrition_inconsistent"])
    return changes, categories, inconsistent


def apply_changes(client, base, changes):
    written = 0
    failures = 0
    for start in range(0, len(changes), 50):
        batch = [new for _, new in changes[start:start + 50]]
        response = client.post(base + "/_bulk_docs", json={"docs": batch})
        response.raise_for_status()
        results = response.json()
        if len(results) != len(batch):
            raise RuntimeError("Неполный ответ CouchDB. Проверьте состояние базы и повторите проверку.")
        for row, doc in zip(results, batch):
            if row.get("ok") and row.get("id") == doc["_id"]:
                written += 1
            else:
                failures += 1
                print("Не обновлён:", doc["_id"], row.get("error", "неожиданный ответ"))
    print(f"Обновлено: {written}. Ошибок: {failures}.")
    return 1 if failures else 0


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--apply", action="store_true", help="Записать изменения")
    parser.add_argument("--backup-dir", type=Path, default=Path(__file__).resolve().parent.parent.parent,
                        help="Существующая папка для резервной копии вне репозитория")
    args = parser.parse_args()
    try:
        from database import COUCHDB_DB, COUCHDB_URL
        base = f'{COUCHDB_URL.rstrip("/")}/{quote(COUCHDB_DB, safe="")}'
        with httpx.Client(timeout=60) as client:
            docs = read_recipes(client, base)
            if not docs:
                raise ValueError("Рецепты не найдены. Проверьте, что выбрана рабочая база HealthFuel.")
            changes, categories, inconsistent = plan_changes(docs)
            print(f"База: {COUCHDB_DB}. Найдено рецептов: {len(docs)}.")
            print(f"Уже на 100 г: {len(docs) - len(changes)}. Требуют обновления: {len(changes)}.")
            print("Категории:", dict(categories))
            print("Расчёты, несовместимые с условным весом:", inconsistent)
            for old, new in changes[:5]:
                print(f"{old['name']}: {old['calories']:g} ккал/исходную порцию → "
                      f"{new['calories']:.2f} ккал/100 г (условно {new['assumed_serving_weight_g']} г)")
            if not args.apply:
                print("Проверка завершена. База не изменена.")
                return 0
            if not changes:
                print("Все рецепты уже обновлены.")
                return 0
            backup_dir = args.backup_dir.expanduser().resolve()
            project_root = Path(__file__).resolve().parent.parent
            if backup_dir.is_relative_to(project_root):
                raise ValueError("Укажите папку резервной копии вне Git-проекта.")
            if not backup_dir.is_dir():
                raise ValueError("Папка резервной копии не найдена.")
            backup = backup_dir / ("HealthFuel_recipe_nutrition_backup_"
                                   + datetime.now().strftime("%Y%m%d_%H%M%S_%f") + ".json")
            # Write all originals before sending the first update.
            with backup.open("x", encoding="utf-8") as file:
                json.dump([old for old, _ in changes], file, ensure_ascii=False, indent=2)
            print("Резервная копия исходных рецептов:", backup)
            code = apply_changes(client, base, changes)
            if code:
                print("Некоторые документы не обновлены. Повторите проверку; уже обновлённые будут пропущены.")
            return code
    except httpx.HTTPStatusError as error:
        print("Ошибка CouchDB: HTTP", error.response.status_code, file=sys.stderr)
        return 1
    except httpx.HTTPError as error:
        print("Ошибка соединения с CouchDB:", type(error).__name__, file=sys.stderr)
        return 1
    except (ValueError, RuntimeError, OSError, ImportError) as error:
        print("Ошибка:", error, file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
