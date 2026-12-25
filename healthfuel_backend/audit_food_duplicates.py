"""Read-only public nutrition catalogue audit for HealthFuel.
Run from healthfuel_backend: python audit_food_duplicates.py
No CouchDB documents are written, deleted or purged.
"""
from __future__ import annotations

import json
import re
import sys
import unicodedata
from collections import Counter, defaultdict
from datetime import datetime
from difflib import SequenceMatcher
from pathlib import Path
from urllib.parse import quote

import httpx

METRICS = ("calories", "protein", "fat", "carbs")
PRIVATE_SOURCES = {"manual", "user"}
NON_CONTENT = {"_id", "_rev", "recipe_id", "created_at", "updated_at"}
PAGE_SIZE = 500
MAX_NEAR = 250


def name_key(value):
    text = unicodedata.normalize("NFKC", str(value or "")).casefold().replace("ё", "е")
    return " ".join(re.findall(r"[\w]+", text, flags=re.UNICODE))


def public_food(doc):
    typ = doc.get("type")
    source = doc.get("source")
    doc_id = doc.get("_id", "")
    return (typ in ("recipe", "product") and doc_id.startswith(typ + ":")
            and isinstance(doc.get("name"), str)
            and bool(name_key(doc["name"]))
            and source not in PRIVATE_SOURCES and not doc.get("user_id")
            and not doc_id.startswith(typ + ":user:"))


def exact_key(doc):
    # All actual content, including source, branding, nutritional basis,
    # allergens, and complete preparation instructions, must agree.
    payload = {key: value for key, value in doc.items() if key not in NON_CONTENT}
    payload["name"] = name_key(payload["name"])
    return json.dumps(payload, sort_keys=True, ensure_ascii=False, separators=(",", ":"))


def read_prefix(client, url, prefix):
    start = prefix
    skip = 0
    while True:
        response = client.get(
            url + "/_all_docs", params={"startkey": json.dumps(start),
                "endkey": json.dumps(prefix + "\uffff"),
                "include_docs": "true", "limit": PAGE_SIZE, "skip": skip})
        response.raise_for_status()
        rows = response.json()["rows"]
        if not rows:
            return
        for row in rows:
            doc = row.get("doc")
            if isinstance(doc, dict):
                yield doc
        if len(rows) < PAGE_SIZE:
            return
        last = rows[-1]["key"]
        if last == start:
            raise RuntimeError("CouchDB не продвинула курсор.")
        start, skip = last, 1


def summarize(doc, diary_counts, favorite_counts):
    # Only public catalogue fields; no user IDs, email, password or user diary data.
    doc_id = doc["_id"]
    aliases = {doc_id}
    if doc.get("recipe_id"):
        aliases.add(doc["recipe_id"])
    return {
        "id": doc_id,
        "type": doc["type"],
        "name": doc["name"],
        "source": doc.get("source", "initial_catalog"),
        "brand": doc.get("brand", ""),
        "category": doc.get("category", ""),
        "nutrition_basis": doc.get("nutrition_basis", "per_100g" if doc["type"] == "product" else "unknown"),
        "nutrition": {k: doc.get(k) for k in METRICS},
        "ingredients": doc.get("ingredients", []),
        "source_url": doc.get("source_url", ""),
        "diary_reference_count": sum(diary_counts[k] for k in aliases),
        "favorite_reference_count": sum(favorite_counts[k] for k in aliases),
    }


def audit(food, diary_counts, favorite_counts):
    catalogue = sorted((doc for doc in food if public_food(doc)), key=lambda d: d["_id"])
    by_name = defaultdict(list)
    by_exact = defaultdict(list)
    for doc in catalogue:
        by_name[name_key(doc["name"])].append(doc)
        by_exact[exact_key(doc)].append(doc)

    def brief(doc):
        return summarize(doc, diary_counts, favorite_counts)

    exact = [[brief(doc) for doc in group] for group in by_exact.values() if len(group) > 1]
    matches = [
        {"normalized_name": key, "items": [brief(doc) for doc in group],
         "cross_type": len({doc["type"] for doc in group}) > 1}
        for key, group in sorted(by_name.items()) if len(group) > 1
    ]

    # Near matches: compare distinct names with common words or similar
    # prefixes. A near match is only a review suggestion, never a duplicate.
    # Limit public output size; all equal-name groups are always included.
    names = sorted(by_name)
    buckets = defaultdict(set)
    for key in names:
        for word in set(key.split()):
            if len(word) >= 4:
                buckets[word[:4]].add(key)
    pairs = set()
    for bucket in buckets.values():
        for left in bucket:
            for right in bucket:
                if left < right:
                    pairs.add((left, right))
    likely = []
    for left, right in pairs:
        score = SequenceMatcher(None, left, right, autojunk=False).ratio()
        tokens_match = sorted(left.split()) == sorted(right.split())
        if score >= 0.88 or tokens_match:
            likely.append((max(score, 0.99 if tokens_match else 0), left, right))
    likely.sort(key=lambda item: (-item[0], item[1], item[2]))

    counts = Counter(doc["type"] for doc in catalogue)
    return {
        "notice": "Только общедоступный каталог. Совпадения не означают, что записи одинаковы. База не изменена.",
        "public_products": counts["product"],
        "public_recipes": counts["recipe"],
        "same_name_groups": len(matches),
        "same_name_cross_type_groups": sum(group["cross_type"] for group in matches),
        "exact_content_groups": len(exact),
        "exact_content": exact,
        "same_name": matches,
        "similar_names_total": len(likely),
        "similar_names_shown": min(len(likely), MAX_NEAR),
        "similar_names": [
            {"score": round(score, 3), "left": [brief(doc) for doc in by_name[left]],
             "right": [brief(doc) for doc in by_name[right]]}
            for score, left, right in likely[:MAX_NEAR]
        ],
    }


def main():
    try:
        # Use the same connection settings as the backend.
        try:
            from dotenv import load_dotenv
            load_dotenv(Path(__file__).resolve().with_name(".env"))
        except ImportError:
            pass
        from database import COUCHDB_DB, COUCHDB_URL
        url = COUCHDB_URL.rstrip("/") + "/" + quote(COUCHDB_DB, safe="")
        with httpx.Client(timeout=60) as client:
            info = client.get(url)
            info.raise_for_status()
            if info.json().get("db_name") != COUCHDB_DB:
                raise RuntimeError("Не удалось подтвердить имя рабочей базы.")
            food = list(read_prefix(client, url, "product:"))
            food += list(read_prefix(client, url, "recipe:"))
            diary_counts = Counter(
                doc["recipe_id"] for doc in read_prefix(client, url, "diary:")
                if doc.get("type") == "diary_entry" and isinstance(doc.get("recipe_id"), str))
            favorite_counts = Counter(
                recipe_id for doc in read_prefix(client, url, "recipe_favorites:")
                if doc.get("type") == "recipe_favorites"
                for recipe_id in set(doc.get("recipe_ids", []))
                if isinstance(recipe_id, str))
        report = audit(food, diary_counts, favorite_counts)
        if report["public_products"] + report["public_recipes"] == 0:
            raise RuntimeError("Общий каталог пуст. Проверьте подключение к рабочей базе.")
        parent = Path(__file__).resolve().parent
        out = parent / ("HealthFuel_duplicate_report_" + datetime.now().strftime("%Y%m%d_%H%M%S_%f") + ".json")
        with out.open("x", encoding="utf-8") as file:
            json.dump(report, file, ensure_ascii=False, indent=2)
        print("Публичных продуктов:", report["public_products"])
        print("Публичных рецептов:", report["public_recipes"])
        print("Групп с одинаковым названием:", report["same_name_groups"])
        print("Из них пересечения продуктов и рецептов:", report["same_name_cross_type_groups"])
        print("Групп с полностью совпадающим содержимым:", report["exact_content_groups"])
        print("Похожих названий:", report["similar_names_total"])
        print("Отчёт:", out)
        print("База не изменена.")
        return 0
    except httpx.HTTPStatusError as exc:
        print("Ошибка CouchDB: HTTP", exc.response.status_code, file=sys.stderr)
    except httpx.HTTPError as exc:
        print("Ошибка подключения к CouchDB:", type(exc).__name__, file=sys.stderr)
    except (ValueError, KeyError, TypeError, RuntimeError, ImportError, OSError) as exc:
        # Do not print full connection URLs, which could contain credentials.
        print("Не удалось завершить проверку:", type(exc).__name__, file=sys.stderr)
    return 1


if __name__ == "__main__":
    sys.exit(main())
