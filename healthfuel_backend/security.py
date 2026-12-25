from fastapi import Depends, HTTPException
from database import db
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer

from auth_utils import decode_access_token

bearer_scheme = HTTPBearer()


def get_current_user_id(
    credentials: HTTPAuthorizationCredentials = Depends(bearer_scheme),
) -> str:
    uid = decode_access_token(credentials.credentials)
    user = db.get_doc(f"user:{uid}")
    if not user or user.get("type") != "user" or user.get("user_id") != uid:
        raise HTTPException(status_code=401, detail="Аккаунт удалён или недоступен")
    return uid