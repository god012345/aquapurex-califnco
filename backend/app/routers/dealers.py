from datetime import datetime, timezone
from fastapi import APIRouter, Depends, HTTPException, status
from app.deps import CurrentUser, get_current_user
from app.firebase_client import get_db
from app.schemas import DealerApplyRequest

router = APIRouter(prefix="/api/v1/dealers", tags=["dealers"])


@router.post("/apply")
def apply_as_dealer(
    body: DealerApplyRequest,
    user: CurrentUser = Depends(get_current_user),
):
    if user.role == "admin":
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Admin cannot apply as dealer.")
    if user.role == "dealer" and user.dealer_status == "approved":
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Already an approved dealer.")

    db = get_db()
    now = datetime.now(timezone.utc)
    db.collection("dealer_applications").document(user.uid).set(
        {
            "uid": user.uid,
            "name": user.name,
            "email": user.email,
            "businessName": body.businessName,
            "gstNumber": body.gstNumber,
            "businessAddress": body.businessAddress,
            "phone": body.phone,
            "status": "pending",
            "reviewedBy": "",
            "rejectionReason": "",
            "submittedAt": now,
            "reviewedAt": None,
        }
    )
    db.collection("users").document(user.uid).set(
        {"dealerStatus": "pending", "phone": body.phone},
        merge=True,
    )
    return {"status": "pending", "message": "Dealer application submitted for admin review."}
