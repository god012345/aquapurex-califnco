from datetime import datetime, timezone
import secrets
from fastapi import APIRouter, Depends
from firebase_admin import firestore
from app.deps import CurrentUser, get_current_user
from app.firebase_client import get_db
from app.schemas import RegisterProfileRequest

router = APIRouter(prefix="/api/v1/auth", tags=["auth"])


@router.post("/register-profile")
def register_profile(
    body: RegisterProfileRequest,
    user: CurrentUser = Depends(get_current_user),
):
    db = get_db()
    user_ref = db.collection("users").document(user.uid)
    snap = user_ref.get()

    if not snap.exists:
        referral_code = f"AQP{secrets.token_hex(3).upper()}"
        doc_data = {
            "uid": user.uid,
            "name": body.name,
            "email": user.email,
            "phone": body.phone,
            "role": "customer",
            "dealerStatus": "none",
            "referralCode": referral_code,
            "fcmTokens": [body.fcmToken] if body.fcmToken else [],
            "addresses": [],
            "createdAt": datetime.now(timezone.utc),
        }
        user_ref.set(doc_data)
        return {"status": "created", "role": "customer", "dealerStatus": "none"}

    updates: dict = {"name": body.name}
    if body.phone:
        updates["phone"] = body.phone
    if body.fcmToken:
        updates["fcmTokens"] = firestore.ArrayUnion([body.fcmToken])
    user_ref.update(updates)
    existing = snap.to_dict() or {}
    return {
        "status": "updated",
        "role": existing.get("role", "customer"),
        "dealerStatus": existing.get("dealerStatus", "none"),
    }
