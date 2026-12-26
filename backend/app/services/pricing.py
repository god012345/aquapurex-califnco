from dataclasses import dataclass
from typing import Any


class PricingError(ValueError):
    pass


@dataclass
class ComputedLineItem:
    product_id: str
    name: str
    image_url: str
    qty: int
    unit_price: float
    line_total: float


@dataclass
class ComputedOrderTotals:
    items: list[ComputedLineItem]
    subtotal: float
    discount: float
    total_amount: float


def _best_tier_discount_percent(tier_discounts: list[dict[str, Any]], qty: int) -> float:
    best = 0.0
    for tier in tier_discounts or []:
        min_qty = int(tier.get("minQty", 0))
        pct = float(tier.get("discountPercent", 0))
        if qty >= min_qty and pct > best:
            best = pct
    return min(best, 50.0)


def compute_order_totals(
    requested_items: list[tuple[str, int]],
    products_by_id: dict[str, dict[str, Any]],
    is_approved_dealer: bool,
    coupon: dict[str, Any] | None = None,
) -> ComputedOrderTotals:
    if not requested_items:
        raise PricingError("Order must contain at least one item.")

    line_items: list[ComputedLineItem] = []
    subtotal = 0.0

    for product_id, qty in requested_items:
        if qty <= 0:
            raise PricingError(f"Quantity for {product_id} must be positive.")

        product = products_by_id.get(product_id)
        if not product or not product.get("isActive", True):
            raise PricingError(f"Product {product_id} is unavailable.")

        stock = int(product.get("stock", 0))
        if stock < qty:
            raise PricingError(f"Insufficient stock for {product.get('name', product_id)} (available: {stock}).")

        if is_approved_dealer:
            moq = int(product.get("minOrderQty", 1))
            if qty < moq:
                raise PricingError(
                    f"Dealer minimum order quantity for {product.get('name', product_id)} is {moq}."
                )
            base_price = float(product.get("wholesalePrice", product["retailPrice"]))
            tier_pct = _best_tier_discount_percent(product.get("tierDiscounts", []), qty)
            unit_price = round(base_price * (1.0 - tier_pct / 100.0), 2)
        else:
            unit_price = round(float(product["retailPrice"]), 2)

        line_total = round(unit_price * qty, 2)
        subtotal = round(subtotal + line_total, 2)
        images = product.get("images") or []
        line_items.append(
            ComputedLineItem(
                product_id=product_id,
                name=product.get("name", product_id),
                image_url=images[0] if images else "",
                qty=qty,
                unit_price=unit_price,
                line_total=line_total,
            )
        )

    discount = 0.0
    if coupon and coupon.get("isActive", False):
        min_order = float(coupon.get("minOrderAmount", 0))
        if subtotal < min_order:
            raise PricingError(f"Coupon requires minimum order of ₹{min_order:.0f}.")
        c_type = coupon.get("discountType", "flat")
        c_val = float(coupon.get("value", 0))
        if c_type == "percent":
            discount = round(subtotal * (c_val / 100.0), 2)
            max_disc = coupon.get("maxDiscount")
            if max_disc is not None:
                discount = min(discount, float(max_disc))
        else:
            discount = round(c_val, 2)
        discount = min(discount, subtotal)

    total_amount = round(max(subtotal - discount, 1.0), 2)
    return ComputedOrderTotals(
        items=line_items,
        subtotal=subtotal,
        discount=discount,
        total_amount=total_amount,
    )
