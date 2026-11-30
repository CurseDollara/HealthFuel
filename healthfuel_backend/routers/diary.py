import uuid
from datetime import date as date_class

from fastapi import APIRouter, Depends, HTTPException, Query, status

from database import clean_doc, db, utc_now
from schemas import DiaryEntryCreate
from security import get_current_user_id

router = APIRouter(prefix="/diary", tags=["diary"])


def _calculate_totals(entries: list[dict]) -> dict:
    return {
        "calories": round(sum(entry.get("total_calories", 0) for entry in entries), 2),
        "protein": round(sum(entry.get("total_protein", 0) for entry in entries), 2),
        "fat": round(sum(entry.get("total_fat", 0) for entry in entries), 2),
        "carbs": round(sum(entry.get("total_carbs", 0) for entry in entries), 2),
    }


@router.get("")
def get_diary(
    diary_date: str | None = Query(default=None, alias="date"),
    user_id: str = Depends(get_current_user_id),
):
    selected_date = diary_date or date_class.today().isoformat()

    entries = db.find_many(
        {
            "type": "diary_entry",
            "user_id": user_id,
            "date": selected_date,
        },
        limit=200,
    )

    cleaned_entries = [clean_doc(entry) for entry in entries]

    return {
        "date": selected_date,
        "entries": cleaned_entries,
        "totals": _calculate_totals(cleaned_entries),
    }


@router.post("/entries")
def create_diary_entry(
    payload: DiaryEntryCreate,
    user_id: str = Depends(get_current_user_id),
):
    selected_date = payload.date or date_class.today().isoformat()
    multiplier = payload.amount / 100

    doc_id = f"diary:{uuid.uuid4()}"

    entry_doc = {
        "_id": doc_id,
        "type": "diary_entry",
        "user_id": user_id,
        "date": selected_date,
        "meal_type": payload.meal_type,
        "product_name": payload.product_name,
        "amount": payload.amount,

        "calories": payload.calories,
        "protein": payload.protein,
        "fat": payload.fat,
        "carbs": payload.carbs,

        "total_calories": round(payload.calories * multiplier, 2),
        "total_protein": round(payload.protein * multiplier, 2),
        "total_fat": round(payload.fat * multiplier, 2),
        "total_carbs": round(payload.carbs * multiplier, 2),

        "created_at": utc_now(),
    }

    db.put_doc(entry_doc)

    saved_entry = db.get_doc(doc_id)
    return clean_doc(saved_entry)


@router.delete("/entries/{entry_id}")
def delete_diary_entry(
    entry_id: str,
    user_id: str = Depends(get_current_user_id),
):
    entry = db.get_doc(entry_id)

    if entry is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Запись дневника не найдена",
        )

    if entry.get("type") != "diary_entry" or entry.get("user_id") != user_id:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Нет доступа к этой записи",
        )

    db.delete_doc(entry["_id"], entry["_rev"])

    return {
        "status": "deleted",
        "id": entry_id,
    }