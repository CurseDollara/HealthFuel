"""Small idempotent maintenance of the original public food catalogue."""
from database import db, utc_now


def clarify_seed_labels() -> bool:
    """Rename only the exact old seed for dry oats; leave its ID/nutrients intact."""
    original = db.get_doc("product:oatmeal")
    if not original:
        return False
    if (original.get("type") != "product"
            or original.get("name") != "Овсянка"
            or original.get("user_id")
            or original.get("source") not in (None, "seed")
            or any(original.get(k) != v for k, v in
                   {"calories": 389, "protein": 16.9, "fat": 6.9, "carbs": 66.3}.items())):
        return False
    db.put_doc({**original, "name": "Овсянка (сухие хлопья)", "updated_at": utc_now()})
    return True
