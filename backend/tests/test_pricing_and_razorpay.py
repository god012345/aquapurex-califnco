import hashlib
import hmac
import pytest
from app.services.pricing import PricingError, compute_order_totals
from app.services.razorpay_service import verify_razorpay_signature

SAMPLE_PRODUCTS = {
    "p1": {
        "name": "AquaPurex Pro RO+UV",
        "retailPrice": 14999.0,
        "wholesalePrice": 10500.0,
        "minOrderQty": 3,
        "tierDiscounts": [
            {"minQty": 5, "discountPercent": 5},
            {"minQty": 10, "discountPercent": 10},
        ],
        "stock": 25,
        "isActive": True,
        "images": ["https://example.com/p1.jpg"],
    },
    "p2": {
        "name": "AquaPurex Sediment Filter",
        "retailPrice": 499.0,
        "wholesalePrice": 280.0,
        "minOrderQty": 10,
        "tierDiscounts": [],
        "stock": 100,
        "isActive": True,
        "images": ["https://example.com/p2.jpg"],
    },
}


def test_customer_retail_pricing_with_percent_coupon():
    coupon = {
        "isActive": True,
        "discountType": "percent",
        "value": 10,
        "minOrderAmount": 1000,
        "maxDiscount": 1000,
    }
    totals = compute_order_totals([("p1", 1)], SAMPLE_PRODUCTS, is_approved_dealer=False, coupon=coupon)
    assert totals.subtotal == 14999.0
    assert totals.discount == 1000.0
    assert totals.total_amount == 13999.0


def test_dealer_moq_enforced():
    with pytest.raises(PricingError, match="minimum order quantity"):
        compute_order_totals([("p1", 2)], SAMPLE_PRODUCTS, is_approved_dealer=True)


def test_dealer_tier_discount_applied():
    totals = compute_order_totals([("p1", 10)], SAMPLE_PRODUCTS, is_approved_dealer=True)
    # 10500 * 0.90 = 9450 per unit * 10 = 94500
    assert totals.items[0].unit_price == 9450.0
    assert totals.total_amount == 94500.0


def test_insufficient_stock_rejected():
    with pytest.raises(PricingError, match="Insufficient stock"):
        compute_order_totals([("p1", 30)], SAMPLE_PRODUCTS, is_approved_dealer=False)


def test_razorpay_hmac_verification():
    secret = "test_secret_123"
    order_id = "order_ABC123"
    payment_id = "pay_XYZ789"
    sig = hmac.new(secret.encode(), f"{order_id}|{payment_id}".encode(), hashlib.sha256).hexdigest()

    assert verify_razorpay_signature(order_id, payment_id, sig, secret=secret) is True
    assert verify_razorpay_signature(order_id, payment_id, "tampered_sig", secret=secret) is False
