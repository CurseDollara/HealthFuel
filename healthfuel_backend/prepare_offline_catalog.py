"""Populate the common public catalogue from OFF, then export an Android asset.

Run once on the Windows development PC with CouchDB running. No private records,
credentials, images or unrelated OFF fields are exported.
"""
from __future__ import annotations

import argparse
import json
import math
import os
import re
import sys
import tempfile
import time
from datetime import datetime, timezone
from pathlib import Path
from urllib.parse import quote

import httpx
from dotenv import load_dotenv

load_dotenv(Path(__file__).resolve().with_name(".env"))
from database import COUCHDB_URL, COUCHDB_DB
from allergen_checks import off_allergens, possible_allergens
from recipe_nutrition import stored_nutrition
from ingredient_units import localize_ingredient_line

QUERIES = (
    "овсяные хлопья", "гречка", "рис", "макароны", "хлеб", "картофель",
    "морковь", "помидоры", "огурцы", "яблоко", "банан", "апельсин", "груша",
    "куриная грудка", "говядина", "свинина", "индейка", "тунец", "лосось",
    "яйцо", "творог", "сыр", "йогурт", "молоко", "кефир", "сметана", "масло сливочное",
    "масло растительное", "фасоль", "чечевица", "горох", "орехи",
    "хлебцы", "мука", "пельмени", "капуста", "кукуруза", "грибы",
    "булгур", "шоколад", "печенье", "изюм",
)
METRICS = ("calories", "protein", "fat", "carbs")
OFF_URL = "https://world.openfoodfacts.org/cgi/search.pl"
OFF_LICENSE = "ODbL 1.0"
OFF_SOURCE = "Open Food Facts"
OFF_FIELDS = ("code,product_name,product_name_ru,generic_name,brands,nutriments,"
              "allergens_tags,traces_tags,nutrition_data_per")
PUBLIC_PRODUCT_FIELDS = ("_id", "type", "name", "brand", *METRICS, "source",
                         "external_code", "allergens", "trace_allergens",
                         "source_name", "source_url", "source_license")
PUBLIC_RECIPE_FIELDS = ("_id", "type", "recipe_id", "name", "description", "category",
                        "prep_minutes", "servings", "ingredients", "steps", "source",
                        "source_name", "source_url", "source_license", "possible_allergens")


def public(doc, kind):
    identifier = doc.get("_id", "")
    return (doc.get("type") == kind and isinstance(identifier, str)
            and identifier.startswith(kind + ":") and ":user:" not in identifier
            and not doc.get("user_id") and doc.get("source") not in ("manual", "user"))


def finite_number(value):
    if isinstance(value, bool) or value is None or value == "":
        raise ValueError("Missing or invalid nutrient")
    value = float(value)
    if not math.isfinite(value) or value < 0:
        raise ValueError("Invalid nutrient")
    return value


def normalized(value):
    return " ".join(str(value or "").casefold().replace("ё", "е").split())


def fingerprint(doc):
    return (normalized(doc.get("name")), normalized(doc.get("brand")),
            *(round(finite_number(doc[k]), 2) for k in METRICS),
            tuple(sorted(doc.get("allergens") or [])), tuple(sorted(doc.get("trace_allergens") or [])))


def convert(raw):
    """Only labelled values per 100 g; do not turn missing macros into zero."""
    name = str(raw.get("product_name_ru") or raw.get("product_name")
               or raw.get("generic_name") or "").strip()
    code = str(raw.get("code") or "").strip()
    if not re.search("[а-яА-ЯёЁ]", name) or not code.isdigit() or len(name) > 255:
        return None
    # OFF also uses _100g keys for products labelled per 100 ml. Exclude
    # explicit volume labels, beverage queries, and records marked per serving.
    if normalized(raw.get("nutrition_data_per")) not in ("100g", "100 g"):
        return None
    n = raw.get("nutriments")
    if not isinstance(n, dict):
        return None
    try:
        if n.get("energy-kcal_100g") not in (None, ""):
            calories = finite_number(n["energy-kcal_100g"])
        else:
            calories = finite_number(n.get("energy_100g")) / 4.184
        values = {"calories": calories, "protein": finite_number(n.get("proteins_100g")),
                  "fat": finite_number(n.get("fat_100g")),
                  "carbs": finite_number(n.get("carbohydrates_100g"))}
        if calories > 950 or sum(values[k] for k in ("protein", "fat", "carbs")) > 100.5:
            return None
    except (ValueError, TypeError, OverflowError):
        return None
    now = datetime.now(timezone.utc).isoformat()
    return {"_id": "product:off:" + code, "type": "product",
            "source": "open_food_facts", "external_code": code, "name": name,
            "brand": str(raw.get("brands") or "")[:255],
            **{k: round(v, 2) for k, v in values.items()},
            "allergens": sorted(set(off_allergens(raw.get("allergens_tags")))
                               | set(possible_allergens([name]))),
            "trace_allergens": off_allergens(raw.get("traces_tags")),
            "source_name": OFF_SOURCE, "source_url": "https://world.openfoodfacts.org/product/" + code,
            "source_license": OFF_LICENSE, "created_at": now, "updated_at": now}


class Couch:
    def __init__(self, client):
        self.client = client
        self.url = COUCHDB_URL + "/" + quote(COUCHDB_DB, safe="")

    def read(self, kind):
        result = []
        prefix = kind + ":"
        start = prefix
        skip = 0
        while True:
            response = self.client.get(self.url + "/_all_docs", params={
                "startkey": json.dumps(start), "endkey": json.dumps(prefix + "\ufff0"),
                "include_docs": "true", "limit": 500, "skip": skip})
            response.raise_for_status()
            rows = response.json()["rows"]
            result.extend(r["doc"] for r in rows if isinstance(r.get("doc"), dict)
                          and public(r["doc"], kind))
            if len(rows) < 500:
                return result
            start, skip = rows[-1]["id"], 1

    def insert(self, doc):
        response = self.client.put(self.url + "/" + quote(doc["_id"], safe=""), json=doc)
        if response.status_code == 409:
            return False
        response.raise_for_status()
        return True


def product_for_export(doc):
    if not public(doc, "product"):
        return None
    try:
        values = {k: finite_number(doc[k]) for k in METRICS}
        if values["calories"] > 950 or sum(values[k] for k in ("protein", "fat", "carbs")) > 100.5:
            return None
    except (KeyError, ValueError, TypeError, OverflowError):
        return None
    result = {k: doc[k] for k in PUBLIC_PRODUCT_FIELDS if k in doc}
    if not isinstance(result.get("name"), str) or not result["name"].strip():
        return None
    result.update(values)
    result["brand"] = str(doc.get("brand") or "")
    result["allergens"] = sorted(set(doc.get("allergens") or []) | set(possible_allergens([result["name"]])))
    result["trace_allergens"] = list(doc.get("trace_allergens") or [])
    if doc.get("source") == "open_food_facts":
        result.update(source_name=OFF_SOURCE, source_license=OFF_LICENSE)
        code = str(doc.get("external_code") or "")
        result["source_url"] = "https://world.openfoodfacts.org/product/" + code if code.isdigit() else "https://world.openfoodfacts.org/"
    return result


def recipe_for_export(doc):
    if not public(doc, "recipe"):
        return None
    nutrition = stored_nutrition(doc)  # Reject unmigrated records; don't convert on export.
    for k in METRICS:
        nutrition[k] = finite_number(nutrition[k])
    result = {k: doc[k] for k in PUBLIC_RECIPE_FIELDS if k in doc}
    if not isinstance(result.get("name"), str) or not result["name"].strip():
        raise ValueError("Рецепт без названия: " + doc["_id"])
    result["recipe_id"] = str(doc.get("recipe_id") or doc["_id"].split(":", 1)[1])
    result["ingredients"] = [localize_ingredient_line(s) for s in doc.get("ingredients", [])]
    result["steps"] = [str(s) for s in doc.get("steps", [])]
    result["possible_allergens"] = possible_allergens(result["ingredients"])
    return {**result, **nutrition}


def export(couch, destination):
    products = [p for d in couch.read("product") if (p := product_for_export(d)) is not None]
    recipes = [r for d in couch.read("recipe") if (r := recipe_for_export(d)) is not None]
    if not products or not recipes:
        raise ValueError("Публичный каталог пуст. Проверьте CouchDB и путь к текущей базе.")
    data = {"format": 1, "exported_at": datetime.now(timezone.utc).isoformat(),
            "products": products, "recipes": recipes,
            "sources": [{"name": OFF_SOURCE, "url": "https://world.openfoodfacts.org/",
                         "license": OFF_LICENSE, "license_url": "https://opendatacommons.org/licenses/odbl/1-0/"},
                        {"name": "UniTools", "url": "https://theunitools.com/ru/data",
                         "license": "CC BY-SA 4.0", "adaptation": "Локализованные единицы и приблизительный пересчёт КБЖУ на 100 г"}]}
    if not destination.parent.is_dir():
        raise ValueError("Папка приложения Flutter не найдена: " + str(destination.parent))
    temp = None
    try:
        with tempfile.NamedTemporaryFile("w", dir=destination.parent, encoding="utf-8", delete=False) as f:
            temp = Path(f.name)
            json.dump(data, f, ensure_ascii=False, allow_nan=False, separators=(",", ":"))
        os.replace(temp, destination)
    finally:
        if temp is not None and temp.exists():
            temp.unlink()
    print(f"Автономный каталог: {len(products)} продуктов, {len(recipes)} рецептов.")
    print(f"Файл: {destination} ({destination.stat().st_size / 1024:.0f} КБ)")
    return data


def import_products(couch, client, per_query=20):
    existing = couch.read("product")
    seen_ids = {d["_id"] for d in existing}
    seen_codes = {str(d["external_code"]) for d in existing if d.get("external_code")}
    seen_data = set()
    for doc in existing:
        try:
            seen_data.add(fingerprint(doc))
        except (ValueError, KeyError, TypeError):
            pass
    total, errors = 0, 0
    for i, query in enumerate(QUERIES, 1):
        if i > 1:
            time.sleep(8)
        print(f"[{i}/{len(QUERIES)}] {query} ...", flush=True)
        try:
            response = client.get(OFF_URL, params={
                "search_terms": query, "search_simple": 1, "action": "process", "json": 1,
                "page_size": 60, "sort_by": "unique_scans_n", "fields": OFF_FIELDS})
            if response.status_code == 429:
                print("Лимит Open Food Facts. Останавливаем запросы, сохраняем полученные данные.")
                break
            response.raise_for_status()
            records = response.json().get("products", [])
            if not isinstance(records, list):
                raise ValueError("Некорректный ответ")
            errors = 0
        except (httpx.HTTPError, ValueError):
            errors += 1
            print("  Источник недоступен. Пропускаем запрос.")
            if errors >= 3:
                print("Три неудачных запроса подряд. Завершаем импорт.")
                break
            continue
        added = 0
        for raw in records:
            if not isinstance(raw, dict):
                continue
            doc = convert(raw)
            if doc is None or doc["_id"] in seen_ids or doc["external_code"] in seen_codes:
                continue
            key = fingerprint(doc)
            if key in seen_data:
                continue
            if couch.insert(doc):
                added += 1
                total += 1
            seen_ids.add(doc["_id"])
            seen_codes.add(doc["external_code"])
            seen_data.add(key)
            if added >= per_query:
                break
        print(f"  Добавлено: {added}; всего новых: {total}", flush=True)
    return total


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--export-only", action="store_true", help="Не обращаться к OFF, выгрузить текущий каталог")
    args = parser.parse_args()
    destination = Path(__file__).resolve().parent.parent / "healthfuel" / "offline_catalog.json"
    try:
        with httpx.Client(timeout=25) as local:
            couch = Couch(local)
            # Verify the right database and migration before changing anything.
            recipes = couch.read("recipe")
            if not recipes:
                raise ValueError("В CouchDB нет публичных рецептов. Проверьте, что открыта ваша рабочая база.")
            for doc in recipes:
                recipe_for_export(doc)
            if not args.export_only:
                with httpx.Client(timeout=18, headers={"User-Agent": "HealthFuelStudentProject/1.0 (educational offline catalogue)"}) as off:
                    total = import_products(couch, off)
                print(f"Импорт завершён. Новых продуктов: {total}")
            export(couch, destination)
        return 0
    except (httpx.HTTPError, OSError, ValueError, KeyError, TypeError) as error:
        # Never echo credential-bearing CouchDB URLs or raw exception bodies.
        if isinstance(error, httpx.HTTPError):
            print("Ошибка соединения с базой. Проверьте CouchDB, .env и доступность базы.", file=sys.stderr)
        else:
            print("Ошибка подготовки:", error, file=sys.stderr)
        print("Существующие документы не удалены. Импорт можно запустить повторно.", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
