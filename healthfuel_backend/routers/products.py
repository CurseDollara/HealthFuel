import re
import uuid

import httpx
from fastapi import APIRouter, Depends, Query, status

from database import clean_doc, db, utc_now
from allergen_checks import off_allergens, possible_allergens
from schemas import ProductCreate
from security import get_current_user_id

router = APIRouter(prefix="/products", tags=["products"])

OPEN_FOOD_FACTS_SEARCH_URL = "https://world.openfoodfacts.org/cgi/search.pl"

OPEN_FOOD_FACTS_HEADERS = {
    "User-Agent": "HealthFuelStudentProject/0.1 (educational MVP)",
}


def _normalize_product_id(value: str) -> str:
    value = value.lower().strip()
    value = re.sub(r"[^a-z0-9а-яё]+", "_", value)
    value = value.strip("_")

    if not value:
        value = "unknown"

    return value


def _to_float(value) -> float:
    try:
        if value is None or value == "":
            return 0.0

        return float(value)
    except (TypeError, ValueError):
        return 0.0


def _extract_product_name(product: dict) -> str:
    return (
        product.get("product_name")
        or product.get("product_name_ru")
        or product.get("product_name_en")
        or product.get("generic_name")
        or ""
    ).strip()


def _convert_open_food_facts_product(product: dict) -> dict | None:
    name = _extract_product_name(product)

    if not name:
        return None

    nutriments = product.get("nutriments") or {}

    calories = _to_float(
        nutriments.get("energy-kcal_100g")
        or nutriments.get("energy-kcal")
    )

    if calories <= 0:
        energy_kj = _to_float(nutriments.get("energy_100g"))

        if energy_kj > 0:
            calories = energy_kj / 4.184

    protein = _to_float(nutriments.get("proteins_100g"))
    fat = _to_float(nutriments.get("fat_100g"))
    carbs = _to_float(nutriments.get("carbohydrates_100g"))

    if calories <= 0 and protein <= 0 and fat <= 0 and carbs <= 0:
        return None

    code = str(product.get("code") or "").strip()
    product_id_source = code if code else name
    doc_id = f"product:off:{_normalize_product_id(product_id_source)}"

    return {
        "_id": doc_id,
        "type": "product",
        "source": "open_food_facts",
        "external_code": code,
        "name": name,
        "brand": product.get("brands") or "",
        "allergens": off_allergens(product.get("allergens_tags")),
        "trace_allergens": off_allergens(product.get("traces_tags")),
        "calories": round(calories, 2),
        "protein": round(protein, 2),
        "fat": round(fat, 2),
        "carbs": round(carbs, 2),
        "created_at": utc_now(),
        "updated_at": utc_now(),
    }


def _product_response(product: dict) -> dict:
    result = clean_doc(product)
    # Older cached and manual products may not have OFF tags. Only infer
    # possible matches from the name; missing matches never certify safety.
    result["allergens"] = sorted(set(result.get("allergens") or [])
                                  | set(possible_allergens([result.get("name", "")])))
    result["trace_allergens"] = list(result.get("trace_allergens") or [])
    return result


def _search_local_products(
    query: str,
    user_id: str,
    limit: int = 20,
) -> list[dict]:
    products = db.find_many(
        {
            "type": "product",
        },
        limit=1000,
    )

    visible_products = []

    for product in products:
        product_source = product.get("source")
        product_user_id = product.get("user_id")

        if product_source == "manual" and product_user_id != user_id:
            continue

        visible_products.append(product)

    normalized_query = query.strip().lower()

    if normalized_query:
        visible_products = [
            product
            for product in visible_products
            if normalized_query in product.get("name", "").lower()
        ]

    return visible_products[:limit]


def _search_open_food_facts(query: str, limit: int = 10) -> list[dict]:
    try:
        response = httpx.get(
            OPEN_FOOD_FACTS_SEARCH_URL,
            params={
                "search_terms": query,
                "search_simple": 1,
                "action": "process",
                "json": 1,
                "page_size": limit,
                "fields": (
                    "code,"
                    "product_name,"
                    "product_name_ru,"
                    "product_name_en,"
                    "generic_name,"
                    "brands,"
                    "nutriments,allergens_tags,traces_tags"
                ),
            },
            headers=OPEN_FOOD_FACTS_HEADERS,
            timeout=8,
        )

        if response.status_code >= 400:
            print("Open Food Facts error:", response.status_code, response.text)
            return []

        data = response.json()
        raw_products = data.get("products", [])

        converted_products = []

        for raw_product in raw_products:
            converted = _convert_open_food_facts_product(raw_product)

            if converted is not None:
                converted_products.append(converted)

        return converted_products

    except httpx.TimeoutException:
        print("Open Food Facts timeout")
        return []

    except httpx.RequestError as error:
        print("Open Food Facts request error:", repr(error))
        return []

    except ValueError as error:
        print("Open Food Facts invalid JSON:", repr(error))
        return []


def _save_external_products(products: list[dict]) -> None:
    for product in products:
        existing = db.get_doc(product["_id"])

        if existing is not None:
            product["_rev"] = existing["_rev"]
            product["created_at"] = existing.get("created_at", utc_now())

        product["updated_at"] = utc_now()
        db.put_doc(product)


@router.get("/search")
def search_products(
    query: str = Query(default=""),
    user_id: str = Depends(get_current_user_id),
):
    normalized_query = query.strip()

    if not normalized_query:
        return {
            "items": [],
            "source": "empty_query",
        }

    local_products = _search_local_products(
        query=normalized_query,
        user_id=user_id,
    )

    if local_products:
        return {
            "items": [_product_response(product) for product in local_products],
            "source": "local_cache",
        }

    external_products = _search_open_food_facts(normalized_query)

    if external_products:
        _save_external_products(external_products)

        return {
            "items": [_product_response(product) for product in external_products],
            "source": "open_food_facts",
        }

    return {
        "items": [],
        "source": "not_found",
    }


@router.post("", status_code=status.HTTP_201_CREATED)
def create_manual_product(
    payload: ProductCreate,
    user_id: str = Depends(get_current_user_id),
):
    product_id = str(uuid.uuid4())

    product_doc = {
        "_id": f"product:user:{user_id}:{product_id}",
        "type": "product",
        "source": "manual",
        "user_id": user_id,
        "name": payload.name.strip(),
        "calories": round(payload.calories, 2),
        "protein": round(payload.protein, 2),
        "fat": round(payload.fat, 2),
        "carbs": round(payload.carbs, 2),
        "created_at": utc_now(),
        "updated_at": utc_now(),
    }

    db.put_doc(product_doc)

    return _product_response(product_doc)
