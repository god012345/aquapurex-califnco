from datetime import datetime, timezone
from fastapi import APIRouter, Depends, HTTPException, status
from app.deps import CurrentUser, require_admin
from app.firebase_client import get_auth, get_db
from app.schemas import (
    DealerDecisionRequest,
    OrderStatusUpdateRequest,
    ProductUpsertRequest,
    ServiceStatusUpdateRequest,
)
from app.services.notifications import dispatch_all_notifications

router = APIRouter(prefix="/api/v1/admin", tags=["admin"])


@router.post("/dealers/{uid}/decision")
def decide_dealer(
    uid: str,
    body: DealerDecisionRequest,
    admin: CurrentUser = Depends(require_admin),
):
    db = get_db()
    app_ref = db.collection("dealer_applications").document(uid)
    user_ref = db.collection("users").document(uid)

    user_snap = user_ref.get()
    if not user_snap.exists:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found.")

    user_data = user_snap.to_dict() or {}
    now = datetime.now(timezone.utc)
    new_role = "dealer" if body.decision == "approved" else "customer"

    user_ref.update({"role": new_role, "dealerStatus": body.decision})
    if app_ref.get().exists:
        app_ref.update(
            {
                "status": body.decision,
                "reviewedBy": admin.uid,
                "rejectionReason": body.rejectionReason if body.decision == "rejected" else "",
                "reviewedAt": now,
            }
        )

    try:
        get_auth().set_custom_user_claims(uid, {"role": new_role, "dealerStatus": body.decision})
    except Exception:
        pass

    title = "Dealer Application Approved" if body.decision == "approved" else "Dealer Application Update"
    msg = (
        "Congratulations! Your AquaPurex Dealer account is approved. Log in to access wholesale pricing."
        if body.decision == "approved"
        else f"Your dealer application was not approved. Reason: {body.rejectionReason or 'Contact support.'}"
    )

    notif_res = dispatch_all_notifications(
        user_id=uid,
        email=user_data.get("email", ""),
        phone=user_data.get("phone", ""),
        name=user_data.get("name", "Dealer"),
        title=title,
        body=msg,
        notif_type="dealer_decision",
        reference_id=uid,
    )

    return {"uid": uid, "decision": body.decision, "notifications": notif_res}


@router.patch("/orders/{order_id}/status")
def update_order_status(
    order_id: str,
    body: OrderStatusUpdateRequest,
    _admin: CurrentUser = Depends(require_admin),
):
    db = get_db()
    order_ref = db.collection("orders").document(order_id)
    snap = order_ref.get()
    if not snap.exists:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Order not found.")

    data = snap.to_dict() or {}
    order_ref.update({"orderStatus": body.orderStatus, "updatedAt": datetime.now(timezone.utc)})

    dispatch_all_notifications(
        user_id=data.get("userId", ""),
        email=data.get("userEmail", ""),
        phone=data.get("userPhone", ""),
        name=data.get("userName", "Customer"),
        title="Order Status Updated",
        body=f"Order #{order_id[:8].upper()} is now {body.orderStatus.upper()}.",
        notif_type="order_status",
        reference_id=order_id,
    )
    return {"orderId": order_id, "orderStatus": body.orderStatus}


@router.patch("/service-requests/{request_id}")
def update_service_status(
    request_id: str,
    body: ServiceStatusUpdateRequest,
    _admin: CurrentUser = Depends(require_admin),
):
    db = get_db()
    ref = db.collection("service_requests").document(request_id)
    snap = ref.get()
    if not snap.exists:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Service request not found.")

    data = snap.to_dict() or {}
    ref.update({"status": body.status, "adminNotes": body.adminNotes})

    user_snap = db.collection("users").document(data.get("userId", "")).get()
    u = user_snap.to_dict() or {} if user_snap.exists else {}
    dispatch_all_notifications(
        user_id=data.get("userId", ""),
        email=u.get("email", ""),
        phone=data.get("phone", u.get("phone", "")),
        name=data.get("userName", "Customer"),
        title="Service Request Updated",
        body=f"Your service request for {data.get('productName', 'purifier')} is now {body.status.replace('_', ' ').upper()}.",
        notif_type="service_status",
        reference_id=request_id,
    )
    return {"requestId": request_id, "status": body.status}


@router.post("/products")
def create_product(
    body: ProductUpsertRequest,
    _admin: CurrentUser = Depends(require_admin),
):
    db = get_db()
    ref = db.collection("products").document()
    payload = body.model_dump()
    payload.update(
        {
            "id": ref.id,
            "ratingAvg": 4.6,
            "ratingCount": 0,
            "lastPostedAt": None,
            "createdAt": datetime.now(timezone.utc),
        }
    )
    ref.set(payload)
    return {"id": ref.id, "status": "created"}


@router.patch("/products/{product_id}")
def update_product(
    product_id: str,
    body: ProductUpsertRequest,
    _admin: CurrentUser = Depends(require_admin),
):
    db = get_db()
    ref = db.collection("products").document(product_id)
    if not ref.get().exists:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Product not found.")
    ref.update(body.model_dump())
    return {"id": product_id, "status": "updated"}
