from datetime import datetime, timezone
from fastapi import APIRouter, Depends, HTTPException, status
from firebase_admin import firestore
from app.config import get_settings
from app.deps import CurrentUser, require_buyer
from app.firebase_client import get_db
from app.schemas import CreatePaymentOrderRequest, VerifyPaymentRequest
from app.services.notifications import dispatch_all_notifications
from app.services.pricing import PricingError, compute_order_totals
from app.services.razorpay_service import create_razorpay_order, verify_razorpay_signature

router = APIRouter(prefix="/api/v1/orders", tags=["orders"])


@router.post("/create-payment")
def create_payment_order(
    body: CreatePaymentOrderRequest,
    user: CurrentUser = Depends(require_buyer),
):
    db = get_db()
    settings = get_settings()

    existing_q = (
        db.collection("orders")
        .where("userId", "==", user.uid)
        .where("idempotencyKey", "==", body.idempotencyKey)
        .limit(1)
        .stream()
    )
    for doc in existing_q:
        data = doc.to_dict() or {}
        return {
            "orderId": doc.id,
            "razorpayOrderId": data.get("razorpayOrderId"),
            "amountPaise": int(round(float(data.get("totalAmount", 0)) * 100)),
            "currency": "INR",
            "keyId": settings.razorpay_key_id,
            "reused": True,
        }

    products_by_id: dict[str, dict] = {}
    for item in body.items:
        p_snap = db.collection("products").document(item.productId).get()
        if p_snap.exists:
            products_by_id[item.productId] = p_snap.to_dict() or {}

    coupon_data = None
    if body.couponCode:
        c_snap = db.collection("coupons").document(body.couponCode.strip().upper()).get()
        if not c_snap.exists:
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Invalid coupon code.")
        coupon_data = c_snap.to_dict()

    is_approved_dealer = user.role == "dealer" and user.dealer_status == "approved"
    try:
        totals = compute_order_totals(
            requested_items=[(i.productId, i.qty) for i in body.items],
            products_by_id=products_by_id,
            is_approved_dealer=is_approved_dealer,
            coupon=coupon_data,
        )
    except PricingError as exc:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(exc)) from exc

    order_ref = db.collection("orders").document()
    try:
        rzp_order = create_razorpay_order(totals.total_amount, receipt=order_ref.id)
    except Exception as exc:
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail=f"Razorpay order creation failed: {exc}",
        ) from exc

    now = datetime.now(timezone.utc)
    order_ref.set(
        {
            "orderId": order_ref.id,
            "userId": user.uid,
            "userName": user.name,
            "userEmail": user.email,
            "userPhone": user.phone,
            "userRole": "dealer" if is_approved_dealer else "customer",
            "items": [
                {
                    "productId": li.product_id,
                    "name": li.name,
                    "imageUrl": li.image_url,
                    "qty": li.qty,
                    "unitPrice": li.unit_price,
                    "lineTotal": li.line_total,
                }
                for li in totals.items
            ],
            "subtotal": totals.subtotal,
            "discount": totals.discount,
            "totalAmount": totals.total_amount,
            "shippingAddress": body.shippingAddress.model_dump(),
            "paymentMethod": "razorpay_test",
            "razorpayOrderId": rzp_order["id"],
            "razorpayPaymentId": "",
            "paymentStatus": "pending",
            "orderStatus": "placed",
            "idempotencyKey": body.idempotencyKey,
            "createdAt": now,
            "updatedAt": now,
        }
    )

    return {
        "orderId": order_ref.id,
        "razorpayOrderId": rzp_order["id"],
        "amountPaise": rzp_order["amount"],
        "currency": "INR",
        "keyId": settings.razorpay_key_id,
        "reused": False,
    }


@router.post("/verify-payment")
def verify_payment(
    body: VerifyPaymentRequest,
    user: CurrentUser = Depends(require_buyer),
):
    db = get_db()
    order_ref = db.collection("orders").document(body.orderId)
    order_snap = order_ref.get()
    if not order_snap.exists:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Order not found.")

    order_data = order_snap.to_dict() or {}
    if order_data.get("userId") != user.uid:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Not authorized for this order.")

    if order_data.get("paymentStatus") == "paid":
        return {"status": "paid", "orderId": body.orderId, "alreadyVerified": True}

    if order_data.get("razorpayOrderId") != body.razorpayOrderId:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Razorpay order ID mismatch.")

    is_valid = verify_razorpay_signature(
        body.razorpayOrderId,
        body.razorpayPaymentId,
        body.razorpaySignature,
    )
    if not is_valid:
        order_ref.update({"paymentStatus": "failed", "updatedAt": datetime.now(timezone.utc)})
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Invalid Razorpay signature.")

    @firestore.transactional
    def confirm_in_transaction(transaction):
        snap = order_ref.get(transaction=transaction)
        data = snap.to_dict() or {}
        if data.get("paymentStatus") == "paid":
            return
        for item in data.get("items", []):
            p_ref = db.collection("products").document(item["productId"])
            p_snap = p_ref.get(transaction=transaction)
            if p_snap.exists:
                curr_stock = int((p_snap.to_dict() or {}).get("stock", 0))
                new_stock = max(curr_stock - int(item["qty"]), 0)
                transaction.update(p_ref, {"stock": new_stock})
        transaction.update(
            order_ref,
            {
                "paymentStatus": "paid",
                "orderStatus": "confirmed",
                "razorpayPaymentId": body.razorpayPaymentId,
                "updatedAt": datetime.now(timezone.utc),
            },
        )

    confirm_in_transaction(db.transaction())

    notif_result = dispatch_all_notifications(
        user_id=user.uid,
        email=user.email,
        phone=user.phone,
        name=user.name,
        title="Order Confirmed — AquaPurex",
        body=f"Your order #{body.orderId[:8].upper()} for ₹{order_data.get('totalAmount', 0):.2f} is confirmed!",
        notif_type="order_confirmed",
        reference_id=body.orderId,
    )

    return {"status": "paid", "orderId": body.orderId, "notifications": notif_result}
