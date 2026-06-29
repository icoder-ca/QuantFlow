from fastapi import Depends, Header, HTTPException, status

from app.core.config import get_settings


def require_api_secret(x_api_secret: str = Header(default="")) -> None:
    settings = get_settings()
    if x_api_secret != settings.api_secret:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Unauthorized")


ApiAuth = Depends(require_api_secret)
