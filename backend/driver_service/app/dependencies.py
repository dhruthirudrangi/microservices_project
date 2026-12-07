import os
from typing import Annotated
import jwt
from fastapi import Header, HTTPException, status


def require_driver(authorization: Annotated[str | None, Header()] = None) -> dict:
    if not authorization or not authorization.startswith("Bearer "):
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Missing bearer token")
    try:
        auth = jwt.decode(
            authorization.removeprefix("Bearer ").strip(),
            os.getenv("JWT_SECRET_KEY", "development-only-change-this-secret"),
            algorithms=["HS256"],
        )
    except jwt.PyJWTError:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid or expired token")
    if auth.get("role") != "driver":
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Driver role required")
    return auth
