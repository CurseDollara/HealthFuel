from fastapi import APIRouter, Depends, HTTPException, status

from database import clean_doc, db, utc_now
from schemas import ProfileRequest
from security import get_current_user_id

router = APIRouter(prefix="/profile", tags=["profile"])


def calculate_bmr(profile: ProfileRequest) -> float:
    if profile.gender == "Мужской":
        return 10 * profile.weight + 6.25 * profile.height - 5 * profile.age + 5

    return 10 * profile.weight + 6.25 * profile.height - 5 * profile.age - 161


def calculate_daily_calories(profile: ProfileRequest) -> float:
    activity_coefficients = {
        "Сидячий": 1.2,
        "Умеренный": 1.55,
        "Высокий": 1.725,
    }

    bmr = calculate_bmr(profile)
    tdee = bmr * activity_coefficients[profile.activity_level]

    if profile.goal == "Похудение":
        return tdee - 300

    if profile.goal == "Набор массы":
        return tdee + 300

    return tdee


@router.get("/me")
def get_my_profile(user_id: str = Depends(get_current_user_id)):
    profile = db.get_doc(f"profile:{user_id}")

    if profile is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Профиль ещё не заполнен",
        )

    return clean_doc(profile)


@router.put("/me")
def update_my_profile(
    payload: ProfileRequest,
    user_id: str = Depends(get_current_user_id),
):
    doc_id = f"profile:{user_id}"
    existing_profile = db.get_doc(doc_id)

    profile_doc = {
        "_id": doc_id,
        "type": "profile",
        "user_id": user_id,
        **payload.model_dump(),
        "bmr": round(calculate_bmr(payload), 2),
        "daily_calories": round(calculate_daily_calories(payload), 2),
        "updated_at": utc_now(),
    }

    if existing_profile is not None:
        profile_doc["_rev"] = existing_profile["_rev"]
        profile_doc["created_at"] = existing_profile.get("created_at", utc_now())
    else:
        profile_doc["created_at"] = utc_now()

    db.put_doc(profile_doc)

    saved_profile = db.get_doc(doc_id)
    return clean_doc(saved_profile)