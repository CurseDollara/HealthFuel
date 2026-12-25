from datetime import datetime, timezone
from urllib.parse import quote

import httpx

from settings import COUCHDB_DB, COUCHDB_URL


def utc_now() -> str:
    return datetime.now(timezone.utc).isoformat()


def clean_doc(doc: dict) -> dict:
    result = dict(doc)
    result.pop("_rev", None)
    return result


SEED_PRODUCTS = [
    {
        "_id": "product:chicken_breast",
        "type": "product",
        "name": "Куриная грудка",
        "calories": 165,
        "protein": 31,
        "fat": 3.6,
        "carbs": 0,
    },
    {
        "_id": "product:rice_boiled",
        "type": "product",
        "name": "Рис варёный",
        "calories": 130,
        "protein": 2.7,
        "fat": 0.3,
        "carbs": 28,
    },
    {
        "_id": "product:oatmeal",
        "type": "product",
        "name": "Овсянка",
        "calories": 389,
        "protein": 16.9,
        "fat": 6.9,
        "carbs": 66.3,
    },
    {
        "_id": "product:egg",
        "type": "product",
        "name": "Яйцо куриное",
        "calories": 155,
        "protein": 13,
        "fat": 11,
        "carbs": 1.1,
    },
    {
        "_id": "product:banana",
        "type": "product",
        "name": "Банан",
        "calories": 89,
        "protein": 1.1,
        "fat": 0.3,
        "carbs": 23,
    },
    {
        "_id": "product:cottage_cheese",
        "type": "product",
        "name": "Творог 5%",
        "calories": 121,
        "protein": 17,
        "fat": 5,
        "carbs": 1.8,
    },
    {
        "_id": "product:buckwheat",
        "type": "product",
        "name": "Гречка варёная",
        "calories": 110,
        "protein": 3.6,
        "fat": 1.1,
        "carbs": 21.3,
    },
    {
        "_id": "product:apple",
        "type": "product",
        "name": "Яблоко",
        "calories": 52,
        "protein": 0.3,
        "fat": 0.2,
        "carbs": 14,
    },
]


class CouchDB:
    def _db_url(self, path: str = "") -> str:
        return f"{COUCHDB_URL}/{COUCHDB_DB}{path}"

    def _doc_path(self, doc_id: str) -> str:
        return f"/{quote(doc_id, safe='')}"

    def get_doc(self, doc_id: str) -> dict | None:
        response = httpx.get(self._db_url(self._doc_path(doc_id)), timeout=10)

        if response.status_code == 404:
            return None

        if response.status_code >= 400:
            raise RuntimeError(response.text)

        return response.json()

    def put_doc(self, doc: dict) -> dict:
        doc_id = doc["_id"]
        response = httpx.put(
            self._db_url(self._doc_path(doc_id)),
            json=doc,
            timeout=10,
        )

        if response.status_code >= 400:
            raise RuntimeError(response.text)

        return response.json()

    def delete_doc(self, doc_id: str, rev: str) -> dict:
        response = httpx.delete(
            self._db_url(self._doc_path(doc_id)),
            params={"rev": rev},
            timeout=10,
        )

        if response.status_code >= 400:
            raise RuntimeError(response.text)

        return response.json()

    def find_many(self, selector: dict, limit: int = 100) -> list[dict]:
        response = httpx.post(
            self._db_url("/_find"),
            json={
                "selector": selector,
                "limit": limit,
            },
            timeout=10,
        )

        if response.status_code >= 400:
            raise RuntimeError(response.text)

        return response.json().get("docs", [])

    def find_all_projected(
        self, selector: dict, fields: list[str], batch_size: int = 1000
    ) -> list[dict]:
        """Read a projection of every match, using CouchDB bookmarks."""
        result = []
        bookmark = None

        with httpx.Client(timeout=15) as client:
            while True:
                payload = {
                    "selector": selector,
                    "fields": fields,
                    "limit": batch_size,
                }
                if bookmark is not None:
                    payload["bookmark"] = bookmark

                response = client.post(self._db_url("/_find"), json=payload)
                response.raise_for_status()
                data = response.json()
                docs = data.get("docs", [])
                result.extend(docs)

                if len(docs) < batch_size:
                    break

                next_bookmark = data.get("bookmark")
                if not next_bookmark or next_bookmark == bookmark:
                    raise RuntimeError("CouchDB did not advance the recipe cursor")
                bookmark = next_bookmark

        return result

    def find_one(self, selector: dict) -> dict | None:
        docs = self.find_many(selector, limit=1)
        return docs[0] if docs else None


db = CouchDB()


def _create_index(client: httpx.Client, name: str, fields: list[str]) -> None:
    response = client.post(
        f"{COUCHDB_URL}/{COUCHDB_DB}/_index",
        json={
            "index": {
                "fields": fields,
            },
            "name": name,
            "type": "json",
        },
    )

    if response.status_code >= 400:
        raise RuntimeError(response.text)


def init_db() -> None:
    with httpx.Client(timeout=10) as client:
        response = client.put(f"{COUCHDB_URL}/{COUCHDB_DB}")

        if response.status_code not in (201, 202, 412):
            raise RuntimeError(response.text)

        _create_index(client, "user_email_index", ["type", "email"])
        _create_index(client, "profile_user_index", ["type", "user_id"])
        _create_index(client, "diary_user_date_index", ["type", "user_id", "date"])
        _create_index(client, "product_type_index", ["type"])

    for product in SEED_PRODUCTS:
        existing = db.get_doc(product["_id"])

        if existing is None:
            product["created_at"] = utc_now()
            db.put_doc(product)