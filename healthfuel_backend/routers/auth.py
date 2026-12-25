import re
import uuid

from fastapi import APIRouter, Depends, HTTPException, status

from auth_utils import create_access_token, hash_password, verify_password
from database import db, utc_now
from schemas import LoginRequest, RegisterRequest, TokenResponse
from security import get_current_user_id

router = APIRouter(prefix="/auth", tags=["auth"])

EMAIL_RE = re.compile(r"^[^@\s]+@[^@\s]+\.[^@\s]+$")


def _validate_email(email: str) -> str:
    normalized_email = email.strip().lower()

    if not EMAIL_RE.match(normalized_email):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Некорректный email",
        )

    return normalized_email


def _validate_password(password: str) -> None:
    # bcrypt accepts at most 72 bytes. Only printable ASCII is allowed
    # for newly registered passwords; login for existing accounts is unchanged.
    if len(password) < 8:
        detail = "Пароль должен содержать не менее 8 символов"
    elif len(password) > 72:
        detail = "Пароль должен содержать не более 72 символов"
    elif any(not 32 <= ord(char) <= 126 for char in password):
        detail = "Используйте только латинские буквы, цифры и обычные спецсимволы"
    elif not re.search(r"[A-Za-z]", password):
        detail = "Добавьте хотя бы одну латинскую букву"
    elif not re.search(r"[0-9]", password):
        detail = "Добавьте хотя бы одну цифру"
    else:
        return
    raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=detail)


@router.post("/register", response_model=TokenResponse)
def register(payload: RegisterRequest):
    email = _validate_email(payload.email)
    _validate_password(payload.password)

    existing_user = db.find_one(
        {
            "type": "user",
            "email": email,
        }
    )

    if existing_user is not None:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Пользователь с таким email уже существует",
        )

    user_id = str(uuid.uuid4())

    user_doc = {
        "_id": f"user:{user_id}",
        "type": "user",
        "user_id": user_id,
        "email": email,
        "password_hash": hash_password(payload.password),
        "created_at": utc_now(),
    }

    db.put_doc(user_doc)

    token = create_access_token(user_id)

    return TokenResponse(
        access_token=token,
        token_type="bearer",
        user_id=user_id,
    )


@router.post("/login", response_model=TokenResponse)
def login(payload: LoginRequest):
    email = _validate_email(payload.email)

    user = db.find_one(
        {
            "type": "user",
            "email": email,
        }
    )

    if user is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Пользователь с таким email не найден",
        )

    if not verify_password(payload.password, user["password_hash"]):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Неверный пароль",
        )

    user_id = user["user_id"]
    token = create_access_token(user_id)

    return TokenResponse(
        access_token=token,
        token_type="bearer",
        user_id=user_id,
    )


@router.delete("/me")
def delete_my_account(user_id: str = Depends(get_current_user_id)):
    docs = db.find_all_projected({"user_id": user_id}, ["_id", "_rev", "type"])
    # Remove the account record last so a partial failure is retryable.
    docs.sort(key=lambda doc: doc.get("type") == "user")

    if not docs:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Пользователь не найден",
        )

    deleted_count = 0

    for doc in docs:
        db.delete_doc(doc["_id"], doc["_rev"])
        deleted_count += 1

    return {
        "status": "deleted",
        "deleted_docs": deleted_count,
    }