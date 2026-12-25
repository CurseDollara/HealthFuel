import uuid
from datetime import date as date_class, timedelta

from fastapi import APIRouter, Depends, HTTPException, Query

from database import clean_doc, db, utc_now
from schemas import DiaryEntryCreate, DiaryEntryUpdate
from security import get_current_user_id
from recipe_nutrition import stored_nutrition

router = APIRouter(prefix="/diary", tags=["diary"])
NUTRIENTS = ("calories", "protein", "fat", "carbs")
ENTRY_FIELDS = [
    "_id", "type", "user_id", "date", "meal_type", "product_name", "amount",
    "unit", "recipe_id", "nutrition_estimated", "assumed_serving_weight_g",
    "nutrition_inconsistent", *NUTRIENTS, *(f"total_{part}" for part in NUTRIENTS),
    "created_at", "updated_at",
]


def _date(value: str | None) -> date_class:
    if not value:
        return date_class.today()
    try:
        return date_class.fromisoformat(value)
    except ValueError:
        raise HTTPException(status_code=422, detail="Некорректная дата")


def _calculate_totals(entries: list[dict]) -> dict:
    return {part: round(sum(entry.get(f"total_{part}", 0) for entry in entries), 2)
            for part in NUTRIENTS}


def _entry_totals(doc: dict) -> dict:
    multiplier = doc["amount"] if doc.get("unit") == "portion" else doc["amount"] / 100
    return {f"total_{field}": round(doc[field] * multiplier, 2) for field in NUTRIENTS}


def _owned_entry(entry_id, user_id):
    entry = db.get_doc(entry_id)
    if not entry or entry.get("type") != "diary_entry" or entry.get("user_id") != user_id:
        raise HTTPException(status_code=404, detail="Запись дневника не найдена")
    return entry


@router.get("")
def get_diary(
    diary_date: str | None = Query(default=None, alias="date"),
    user_id: str = Depends(get_current_user_id),
):
    selected = _date(diary_date).isoformat()
    entries = db.find_all_projected(
        {"type": "diary_entry", "user_id": user_id, "date": selected}, ENTRY_FIELDS
    )
    entries.sort(key=lambda d: (d.get("created_at", ""), d["_id"]))
    return {"date": selected, "entries": [clean_doc(entry) for entry in entries],
            "totals": _calculate_totals(entries)}


@router.get("/summary")
def get_summary(
    end: str | None = Query(default=None),
    days: int = Query(default=7, ge=1, le=31),
    user_id: str = Depends(get_current_user_id),
):
    end_date = _date(end)
    start_date = end_date - timedelta(days=days - 1)
    entries = db.find_all_projected(
        {"type": "diary_entry", "user_id": user_id,
         "date": {"$gte": start_date.isoformat(), "$lte": end_date.isoformat()}},
        ["date", *(f"total_{part}" for part in NUTRIENTS)],
    )
    by_date = {}
    for entry in entries:
        by_date.setdefault(entry["date"], []).append(entry)
    result = []
    for i in range(days):
        day = (start_date + timedelta(days=i)).isoformat()
        found = by_date.get(day, [])
        result.append({"date": day, "entry_count": len(found), **_calculate_totals(found)})
    logged_days = sum(day["entry_count"] > 0 for day in result)
    totals = _calculate_totals(entries)
    return {
        "start": start_date.isoformat(), "end": end_date.isoformat(),
        "days": result, "logged_days": logged_days, "totals": totals,
        "average_logged_day": {
            field: round(value / logged_days, 2) if logged_days else None
            for field, value in totals.items()
        },
    }


@router.post("/entries")
def create_diary_entry(payload: DiaryEntryCreate, user_id: str = Depends(get_current_user_id)):
    selected_date = _date(payload.date).isoformat()
    doc_id = f"diary:{uuid.uuid4()}"
    doc = {
        "_id": doc_id, "type": "diary_entry", "user_id": user_id,
        "date": selected_date, "meal_type": payload.meal_type,
        "product_name": payload.product_name.strip(),
        "amount": payload.amount, "unit": "g",
        **{field: getattr(payload, field) for field in NUTRIENTS},
        "created_at": utc_now(),
    }
    if payload.recipe_id:
        recipe = db.get_doc(payload.recipe_id)
        if (not recipe or recipe.get("type") != "recipe"
                or (recipe.get("source") == "user" and recipe.get("user_id") != user_id)):
            raise HTTPException(status_code=404, detail="Рецепт не найден")
        try:
            normalized = stored_nutrition(recipe)
        except (ValueError, KeyError) as error:
            raise HTTPException(status_code=409, detail="КБЖУ рецепта не обновлены. Выполните миграцию рецептов.") from error
        doc.update({
            "recipe_id": recipe["_id"], "product_name": recipe["name"],
            **{field: normalized[field] for field in NUTRIENTS},
            "nutrition_estimated": normalized["nutrition_estimated"],
            "assumed_serving_weight_g": normalized["assumed_serving_weight_g"],
            "nutrition_inconsistent": normalized["nutrition_inconsistent"],
        })
    doc.update(_entry_totals(doc))
    db.put_doc(doc)
    return clean_doc(doc)


@router.put("/entries/{entry_id}")
def update_diary_entry(entry_id: str, payload: DiaryEntryUpdate,
                       user_id: str = Depends(get_current_user_id)):
    doc = _owned_entry(entry_id, user_id)
    doc["meal_type"] = payload.meal_type
    if doc.get("unit") != "portion" and payload.amount is not None:
        doc["amount"] = payload.amount
    doc["updated_at"] = utc_now()
    doc.update(_entry_totals(doc))
    db.put_doc(doc)
    return clean_doc(doc)


@router.delete("/entries/{entry_id}")
def delete_diary_entry(entry_id: str, user_id: str = Depends(get_current_user_id)):
    entry = _owned_entry(entry_id, user_id)
    db.delete_doc(entry["_id"], entry["_rev"])
    return {"status": "deleted", "id": entry_id}
