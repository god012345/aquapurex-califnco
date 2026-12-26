from datetime import datetime, timezone
from fastapi import APIRouter, Depends
from app.deps import CurrentUser, get_current_user
from app.firebase_client import get_db
from app.schemas import ServiceRequestCreate
from app.services.notifications import dispatch_all_notifications

router = APIRouter(prefix="/api/v1/service-requests", tags=["service-requests"])


@router.post("")
def create_service_request(
    body: ServiceRequestCreate,
    user: CurrentUser = Depends(get_current_user),
):
    db = get_db()
    ref = db.collection("service_requests").document()
    now = datetime.now(timezone.utc)
    ref.set(
        {
            "requestId": ref.id,
            "userId": user.uid,
            "userName": user.name,
            "phone": user.phone,
            "productId": body.productId,
            "productName": body.productName,
            "serviceType": body.serviceType,
            "preferredDate": body.preferredDate,
            "address": body.address,
            "notes": body.notes,
            "status": "pending",
            "adminNotes": "",
            "createdAt": now,
        }
    )

    dispatch_all_notifications(
        user_id=user.uid,
        email=user.email,
        phone=user.phone,
        name=user.name,
        title="Service Request Booked",
        body=f"Your {body.serviceType.replace('_', ' ')} request for {body.productName} on {body.preferredDate} is received.",
        notif_type="service_booked",
        reference_id=ref.id,
    )

    return {"requestId": ref.id, "status": "pending"}
