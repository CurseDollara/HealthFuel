"""Convert per-serving legacy recipe documents only at migration/import time.

API readers use persisted per-100g values without recalculating them.
"""
import re
import math

NUTRIENTS = ("calories", "protein", "fat", "carbs")
PORTION_WEIGHTS = {"soup": 300, "main": 300, "salad": 150,
                   "dessert": 100, "sauce": 35}
ALIASES = {
    "soup": ("soup", "soups", "суп", "супы", "первое блюдо"),
    "main": ("main", "main course", "main courses", "main dish", "main dishes",
             "основное блюдо", "основные блюда", "горячее", "горячие блюда"),
    "salad": ("salad", "salads", "салат", "салаты"),
    "dessert": ("dessert", "desserts", "sweet", "sweets", "десерт", "десерты", "сладкое"),
    "sauce": ("sauce", "sauces", "dip", "dips", "condiment", "condiments",
              "dressing", "dressings", "соус", "соусы", "заправка", "заправки"),
}
# Other dish categories have no agreed mass. Clearly marked fallback.
DEFAULT_WEIGHT = 300


def _normalize(value):
    return re.sub(r"[\s_/-]+", " ", str(value or "").casefold()).strip()


def _category(doc):
    value = doc.get("source_category")
    labels = [value.get("en"), value.get("ru")] if isinstance(value, dict) else [value]
    for label in labels:
        key = _normalize(label)
        for category, aliases in ALIASES.items():
            if key in aliases:
                return category
    # Older local recipes have only a meal type, not a dish category.
    # Use explicit name cues, never the meal type as a food classification.
    name = _normalize(doc.get("name"))
    if re.search(r"\b(соус|соусы|заправка|айвар|песто|гуакамоле)\b", name):
        return "sauce"
    if re.search(r"\b(салат|салаты)\b", name):
        return "salad"
    if re.search(r"\b(суп|борщ|щи|уха)\b", name):
        return "soup"
    if re.search(r"\b(десерт|торт|пирожное|мороженое|печенье)\b", name):
        return "dessert"
    return "other"


NUTRITION_METADATA = ("nutrition_basis", "nutrition_estimated",
                      "assumed_serving_weight_g", "serving_weight_category",
                      "nutrition_inconsistent")


def stored_nutrition(doc):
    """Read values only. Never infer or convert missing/legacy bases."""
    if doc.get("nutrition_basis") != "per_100g":
        raise ValueError("Рецепт ещё не обновлён. Запустите migrate_recipe_nutrition.py --apply.")
    return {**{field: doc[field] for field in NUTRIENTS},
            "nutrition_basis": "per_100g",
            "nutrition_estimated": doc.get("nutrition_estimated", False),
            "assumed_serving_weight_g": doc.get("assumed_serving_weight_g"),
            "serving_weight_category": doc.get("serving_weight_category"),
            "nutrition_inconsistent": doc.get("nutrition_inconsistent", False)}


def normalize_recipe_document(doc):
    """Return a new document with original values retained and a basis marker.

    Idempotent: a recipe already marked as per-100g is not rewritten.
    """
    if doc.get("nutrition_basis") == "per_100g":
        return dict(doc)
    if doc.get("nutrition_basis") not in (None, "per_serving"):
        raise ValueError("Неизвестный формат КБЖУ")
    original = {}
    for field in NUTRIENTS:
        value = doc[field]
        if isinstance(value, bool) or not isinstance(value, (int, float)):
            raise ValueError("Некорректное поле: " + field)
        if not math.isfinite(value) or value < 0:
            raise ValueError("Некорректное поле: " + field)
        original[field] = value
    category = _category(doc)
    weight = PORTION_WEIGHTS.get(category, DEFAULT_WEIGHT)
    values = {field: float(original[field]) * 100 / weight for field in NUTRIENTS}
    inconsistent = (sum(values[field] for field in ("protein", "fat", "carbs")) > 100.5
                    or values["calories"] > 900)
    return {**doc, **values,
            "source_nutrition_per_serving": original,
            "nutrition_basis": "per_100g",
            "nutrition_estimated": True,
            "assumed_serving_weight_g": weight,
            "serving_weight_category": category,
            "nutrition_inconsistent": inconsistent,
            "note": "КБЖУ на 100 г приблизительные: пересчитаны по условной массе порции.",
            "nutrition_conversion_version": 1}
