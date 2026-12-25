"""Authenticated per-document synchronization for the Android local cache.

The client sends a durable queue with stable operation IDs and CouchDB revisions.
Only the authenticated account's own records are accepted. Public food data
is read-only. The ordinary API and document model remain compatible.
"""
from __future__ import annotations

import math
import re
from datetime import datetime, timezone
from typing import Any

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, ConfigDict, Field, ValidationError

from database import db, utc_now
from security import get_current_user_id
from schemas import ProfileRequest, ProductCreate, RecipeCreate, DiaryEntryCreate, DiaryEntryUpdate
from allergen_checks import possible_allergens
from recipe_nutrition import stored_nutrition
from prepare_offline_catalog import (
    PUBLIC_PRODUCT_FIELDS, PUBLIC_RECIPE_FIELDS, product_for_export, recipe_for_export,
)
from routers.profile import _calculations, _history, _response
from routers.diary import _date, _entry_totals, NUTRIENTS

router = APIRouter(prefix="/sync", tags=["sync"])
SYNC_TYPES = ("profile", "product", "recipe", "diary_entry", "recipe_favorites")
PROFILE_FIELDS = list(ProfileRequest.model_fields)
PRIVATE_FIELDS = [
    "_id", "_rev", "type", "user_id", "sync_operation_id", "created_at", "updated_at",
    *PROFILE_FIELDS, "weight_history", "bmr", "daily_calories", "protein_estimate",
    "fat_estimate", "carbs_estimate", *PUBLIC_PRODUCT_FIELDS, *PUBLIC_RECIPE_FIELDS,
    "nutrition_basis", "nutrition_estimated", "nutrition_inconsistent",
    "assumed_serving_weight_g", "serving_weight_category", "recipe_ids",
    "date", "meal_type", "product_name", "amount", "unit", "recipe_id",
    *(f"total_{k}" for k in NUTRIENTS),
]
PRIVATE_FIELDS = list(dict.fromkeys(PRIVATE_FIELDS))
CATALOG_FIELDS = list(dict.fromkeys([
    *PUBLIC_PRODUCT_FIELDS, *PUBLIC_RECIPE_FIELDS, "user_id", "nutrition_basis",
    "nutrition_estimated", "nutrition_inconsistent", "assumed_serving_weight_g",
    "serving_weight_category",
]))
SAFE_SUFFIX = re.compile(r"^[A-Za-z0-9_-]{1,128}$")


class Change(BaseModel):
    model_config = ConfigDict(extra="forbid")
    id: str = Field(min_length=1, max_length=255)
    operation_id: str = Field(min_length=16, max_length=128, pattern=r"^[A-Za-z0-9_-]+$")
    base_rev: str | None = Field(default=None, max_length=255)
    document: dict[str, Any] | None = None


def _kind(identifier: str, uid: str) -> str:
    if identifier == f"profile:{uid}":
        return "profile"
    if identifier == f"recipe_favorites:{uid}":
        return "recipe_favorites"
    for prefix, kind in ((f"product:user:{uid}:", "product"),
                         (f"recipe:user:{uid}:", "recipe"), ("diary:", "diary_entry")):
        if identifier.startswith(prefix) and SAFE_SUFFIX.fullmatch(identifier[len(prefix):]):
            return kind
    raise HTTPException(403, "Этот документ нельзя синхронизировать")


def _owns(doc, uid, kind):
    return bool(doc and doc.get("user_id") == uid and doc.get("type") == kind
                and (kind != "product" or doc.get("source") == "manual")
                and (kind != "recipe" or doc.get("source") == "user"))


def _visible_recipe(identifier, uid):
    doc = db.get_doc(identifier)
    return bool(doc and doc.get("type") == "recipe"
                and (doc.get("source") != "user" or doc.get("user_id") == uid))


def _public_body(doc):
    # Snapshot excludes password hashes, JWTs, _rev and other internal fields.
    body = {k: doc[k] for k in PRIVATE_FIELDS if k in doc and k not in ("_rev", "sync_operation_id")}
    if doc["type"] == "profile":
        body = _response(body)
    elif doc["type"] == "recipe":
        body.update(stored_nutrition(body))
        body["possible_allergens"] = possible_allergens(body.get("ingredients", []))
    elif doc["type"] == "product":
        body["allergens"] = sorted(set(body.get("allergens") or [])
                                   | set(possible_allergens([body["name"]])))
        body["trace_allergens"] = list(body.get("trace_allergens") or [])
    return body


def _envelope(doc):
    if doc is None:
        return {"rev": None, "document": None}
    return {"rev": doc["_rev"], "document": _public_body(doc)}


@router.get("/snapshot")
def snapshot(uid: str = Depends(get_current_user_id)):
    # Pagination inside find_all_projected; no arbitrary 100/1000 record cap.
    rows = db.find_all_projected({"user_id": uid}, PRIVATE_FIELDS, batch_size=500)
    items = []
    for doc in rows:
        try:
            kind = _kind(doc["_id"], uid)
        except HTTPException:
            continue
        if _owns(doc, uid, kind):
            items.append(_envelope(doc))
    return {"user_id": uid, "items": items}


@router.get("/catalog")
def catalog(uid: str = Depends(get_current_user_id)):
    products = [item for d in db.find_all_projected({"type": "product"}, CATALOG_FIELDS)
                if (item := product_for_export(d)) is not None]
    recipes = [item for d in db.find_all_projected({"type": "recipe"}, CATALOG_FIELDS)
               if (item := recipe_for_export(d)) is not None]
    return {"products": products, "recipes": recipes}


def _stamp(value):
    # Preserve the recorded offline time when it is a valid timezone-aware ISO value.
    try:
        dt = datetime.fromisoformat(str(value).replace("Z", "+00:00"))
        if dt.tzinfo is not None:
            return dt.astimezone(timezone.utc).isoformat()
    except (ValueError, TypeError, OverflowError):
        pass
    return utc_now()


def _validated(model, data):
    try:
        result = model.model_validate(data)
    except ValidationError as error:
        raise HTTPException(422, "Некорректные данные синхронизации: " + str(error.errors()[0]["loc"])) from error
    for value in result.model_dump().values():
        if isinstance(value, float) and not math.isfinite(value):
            raise HTTPException(422, "Некорректное число")
    return result


def _materialize(change, kind, uid, existing):
    data = change.document
    if data is None or data.get("_id") != change.id or data.get("type") != kind or data.get("user_id") != uid:
        raise HTTPException(422, "Неверная принадлежность документа")
    now = utc_now()
    result = {"_id": change.id, "type": kind, "user_id": uid,
              "created_at": (existing or {}).get("created_at") or _stamp(data.get("created_at")),
              "updated_at": now, "sync_operation_id": change.operation_id}
    if existing is not None:
        result["_rev"] = existing["_rev"]

    if kind == "profile":
        payload = _validated(ProfileRequest, data)
        values = payload.model_dump()
        if payload.age < 18:
            for field in ("protein_reference", "fat_reference", "carbs_reference"):
                values[field] = None
        history = _history(existing)
        if not history or float(history[-1]["weight"]) != payload.weight:
            history.append({"weight": payload.weight, "measured_at": _stamp(data.get("updated_at"))})
        result.update(values, **_calculations(payload), weight_history=history)
    elif kind == "product":
        if existing:
            raise HTTPException(409, "Изменение созданного продукта не поддерживается")
        payload = _validated(ProductCreate, data)
        result.update(source="manual", name=payload.name.strip(),
                      **{k: round(getattr(payload, k), 2) for k in NUTRIENTS})
    elif kind == "recipe":
        if existing:
            raise HTTPException(409, "Изменение созданного рецепта не поддерживается")
        payload = _validated(RecipeCreate, data)
        ingredients = [s.strip() for s in payload.ingredients if s.strip()]
        steps = [s.strip() for s in payload.steps if s.strip()]
        if not ingredients or not steps:
            raise HTTPException(422, "Добавьте ингредиенты и приготовление")
        result.update(payload.model_dump(), recipe_id=change.id.split(":")[-1], source="user",
                      source_name="Пользовательский рецепт", source_url="", nutrition_basis="per_100g",
                      nutrition_estimated=False, nutrition_inconsistent=False)
        result["ingredients"], result["steps"] = ingredients, steps
        result.update({k: round(getattr(payload, k), 2) for k in NUTRIENTS})
    elif kind == "recipe_favorites":
        ids = data.get("recipe_ids")
        if not isinstance(ids, list) or len(ids) > 10000 or any(not isinstance(i, str) or len(i) > 255 for i in ids):
            raise HTTPException(422, "Некорректное избранное")
        old_ids = set((existing or {}).get("recipe_ids", []))
        # Verify only newly added IDs. Old favorites may refer to a removed recipe.
        for identifier in set(ids) - old_ids:
            if not _visible_recipe(identifier, uid):
                raise HTTPException(422, "Рецепт недоступен")
        result["recipe_ids"] = sorted(set(ids))
    elif kind == "diary_entry":
        if existing:
            payload = _validated(DiaryEntryUpdate, data)
            result = dict(existing, sync_operation_id=change.operation_id, updated_at=now,
                          meal_type=payload.meal_type)
            if result.get("unit") != "portion" and payload.amount is not None:
                result["amount"] = payload.amount
        else:
            payload = _validated(DiaryEntryCreate, data)
            result.update(date=_date(payload.date).isoformat(), meal_type=payload.meal_type,
                          product_name=payload.product_name.strip(), amount=payload.amount, unit="g",
                          **{k: getattr(payload, k) for k in NUTRIENTS})
            if payload.recipe_id:
                if not _visible_recipe(payload.recipe_id, uid):
                    raise HTTPException(422, "Рецепт недоступен")
                recipe = db.get_doc(payload.recipe_id)
                nutrition = stored_nutrition(recipe)
                result.update(recipe_id=payload.recipe_id, product_name=recipe["name"],
                              **{k: nutrition[k] for k in NUTRIENTS},
                              nutrition_estimated=nutrition["nutrition_estimated"],
                              assumed_serving_weight_g=nutrition["assumed_serving_weight_g"],
                              nutrition_inconsistent=nutrition["nutrition_inconsistent"])
        result.update(_entry_totals(result))
    return result


def _conflict(current):
    return {"status": "conflict", **_envelope(current)}


@router.post("/change")
def apply_change(change: Change, uid: str = Depends(get_current_user_id)):
    kind = _kind(change.id, uid)
    current = db.get_doc(change.id)
    if current is not None and not _owns(current, uid, kind):
        raise HTTPException(403, "Документ недоступен")
    if current and current.get("sync_operation_id") == change.operation_id:
        return {"status": "applied", **_envelope(current)}
    if change.document is None:
        if kind != "diary_entry":
            raise HTTPException(422, "Удаление этого типа не поддерживается")
        if current is None:
            # Lost acknowledgement or concurrent deletion: both are already absent.
            return {"status": "applied", **_envelope(None)}
    revision = current["_rev"] if current else None
    if revision != change.base_rev:
        return _conflict(current)
    try:
        if change.document is None:
            db.delete_doc(change.id, revision)
            return {"status": "applied", **_envelope(None)}
        result = _materialize(change, kind, uid, current)
        saved = db.put_doc(result)
        # CouchDB's write result is the revision of precisely this operation;
        # reading the doc again could race with another device.
        result["_rev"] = saved["rev"]
        return {"status": "applied", **_envelope(result)}
    except RuntimeError as error:
        # CouchDB adapter reports revision conflicts as RuntimeError.
        latest = db.get_doc(change.id)
        if latest and not _owns(latest, uid, kind):
            raise HTTPException(403, "Документ недоступен") from error
        if latest and latest.get("sync_operation_id") == change.operation_id:
            return {"status": "applied", **_envelope(latest)}
        if (latest["_rev"] if latest else None) != revision or "conflict" in str(error).lower():
            return _conflict(latest)
        raise HTTPException(503, "Не удалось записать изменения в базу") from error
