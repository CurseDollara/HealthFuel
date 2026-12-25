from fastapi import APIRouter, Depends, HTTPException, status

from database import clean_doc, db, utc_now
from schemas import ProfileRequest
from security import get_current_user_id

router = APIRouter(prefix="/profile", tags=["profile"])


def calculate_bmr(profile: ProfileRequest) -> float | None:
    if profile.age < 18:
        return None
    base = 10 * profile.weight + 6.25 * profile.height - 5 * profile.age
    result = base + (5 if profile.gender == "Мужской" else -161)
    return result if result > 0 else None


def calculate_daily_calories(profile: ProfileRequest) -> float | None:
    # An estimate of adult energy expenditure; no automatic deficit/surplus.
    bmr = calculate_bmr(profile)
    if bmr is None:
        return None
    coefficients = {"Сидячий": 1.2, "Умеренный": 1.55, "Высокий": 1.725}
    return bmr * coefficients[profile.activity_level]


def _calculations(payload):
    bmr, estimate = calculate_bmr(payload), calculate_daily_calories(payload)
    # A non-prescriptive, educational distribution within general adult
    # population reference ranges (AMDR). Not a deficit or surplus plan and
    # not a clinical estimate of individual macro requirements.
    # https://odphp.health.gov/our-work/nutrition-physical-activity/dietary-guidelines/dietary-reference-intakes
    shares = {"protein": (0.20, 4), "fat": (0.30, 9), "carbs": (0.50, 4)}
    auto = {f"{field}_estimate": round(estimate * share / energy_per_gram, 1)
            if estimate is not None else None
            for field, (share, energy_per_gram) in shares.items()}
    return {
        "bmr": round(bmr, 2) if bmr is not None else None,
        "daily_calories": round(estimate, 2) if estimate is not None else None,
        **auto,
    }


def _history(doc: dict | None) -> list[dict]:
    if not doc:
        return []
    history = doc.get("weight_history")
    if isinstance(history, list) and history:
        return list(history)
    if doc.get("weight") is not None:
        return [{
            "weight": doc["weight"],
            "measured_at": doc.get("updated_at") or doc.get("created_at") or utc_now(),
        }]
    return []


def _response(doc):
    payload = ProfileRequest.model_validate(doc)
    result = clean_doc(doc)
    for field in ("diet_type", "water_goal_ml", "meals_per_day"):
        result.pop(field, None)
    result.update(payload.model_dump())
    result.update(_calculations(payload))
    result["weight_history"] = _history(doc)
    if payload.age < 18:
        for field in ("protein_reference", "fat_reference", "carbs_reference"):
            result[field] = None
    for field in ("protein", "fat", "carbs"):
        manual = result[f"{field}_reference"]
        automatic = result[f"{field}_estimate"]
        result[f"{field}_effective_reference"] = manual if manual is not None else automatic
        result[f"{field}_reference_source"] = (
            "manual" if manual is not None else "automatic" if automatic is not None else None
        )
    return result


@router.get("/me")
def get_my_profile(user_id: str = Depends(get_current_user_id)):
    profile = db.get_doc(f"profile:{user_id}")
    if profile is None:
        raise HTTPException(status_code=404, detail="Профиль ещё не заполнен")
    return _response(profile)


@router.put("/me")
def update_my_profile(payload: ProfileRequest, user_id: str = Depends(get_current_user_id)):
    doc_id = f"profile:{user_id}"
    existing = db.get_doc(doc_id)
    now = utc_now()
    history = _history(existing)
    if not history or float(history[-1]["weight"]) != payload.weight:
        history.append({"weight": payload.weight, "measured_at": now})
    values = payload.model_dump()
    if payload.age < 18:
        for field in ("protein_reference", "fat_reference", "carbs_reference"):
            values[field] = None
    profile_doc = {
        "_id": doc_id, "type": "profile", "user_id": user_id,
        **values, **_calculations(payload),
        "weight_history": history,
        "updated_at": now,
        "created_at": existing.get("created_at", now) if existing else now,
    }
    if existing is not None:
        profile_doc["_rev"] = existing["_rev"]
    db.put_doc(profile_doc)
    return _response(profile_doc)
