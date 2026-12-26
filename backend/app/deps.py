from dataclasses import dataclass
from fastapi import Depends, HTTPException, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from app.firebase_client import get_auth, get_db

security = HTTPBearer(auto_error=True)


@dataclass
class CurrentUser:
    uid: str
    email: str
    name: str
    phone: str
    role: str
    dealer_status: str


def get_current_user(
    creds: HTTPAuthorizationCredentials = Depends(security),
) -> CurrentUser:
    token = creds.credentials
    try:
        decoded = get_auth().verify_id_token(token)
    except Exception as exc:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail=f"Invalid or expired Firebase token: {exc}",
        ) from exc

    uid = decoded["uid"]
    user_doc = get_db().collection("users").document(uid).get()
    if user_doc.exists:
        data = user_doc.to_dict() or {}
        role = data.get("role", "customer")
        dealer_status = data.get("dealerStatus", "none")
        name = data.get("name", decoded.get("name", ""))
        phone = data.get("phone", "")
        email = data.get("email", decoded.get("email", ""))
    else:
        role = decoded.get("role", "customer")
        dealer_status = decoded.get("dealerStatus", "none")
        name = decoded.get("name", "")
        phone = ""
        email = decoded.get("email", "")

    return CurrentUser(
        uid=uid,
        email=email,
        name=name,
        phone=phone,
        role=role,
        dealer_status=dealer_status,
    )


def require_admin(user: CurrentUser = Depends(get_current_user)) -> CurrentUser:
    if user.role != "admin":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Admin privileges required.",
        )
    return user


def require_buyer(user: CurrentUser = Depends(get_current_user)) -> CurrentUser:
    if user.role == "dealer" and user.dealer_status != "approved":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Dealer account is not approved yet.",
        )
    return user
