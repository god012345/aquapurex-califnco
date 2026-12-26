from typing import Any, Literal
from pydantic import BaseModel, Field


class RegisterProfileRequest(BaseModel):
    name: str = Field(min_length=2, max_length=100)
    phone: str = Field(default="", max_length=20)
    fcmToken: str | None = None


class DealerApplyRequest(BaseModel):
    businessName: str = Field(min_length=2, max_length=120)
    gstNumber: str = Field(default="", max_length=25)
    businessAddress: str = Field(min_length=5, max_length=300)
    phone: str = Field(min_length=8, max_length=20)


class DealerDecisionRequest(BaseModel):
    decision: Literal["approved", "rejected"]
    rejectionReason: str = Field(default="", max_length=300)


class OrderItemInput(BaseModel):
    productId: str = Field(min_length=1)
    qty: int = Field(ge=1, le=5000)


class ShippingAddress(BaseModel):
    label: str = "Home"
    fullAddress: str = Field(min_length=5, max_length=400)
    city: str = Field(default="", max_length=80)
    pincode: str = Field(default="", max_length=12)
    lat: float | None = None
    lng: float | None = None


class CreatePaymentOrderRequest(BaseModel):
    items: list[OrderItemInput] = Field(min_length=1)
    couponCode: str | None = None
    shippingAddress: ShippingAddress
    idempotencyKey: str = Field(min_length=8, max_length=100)


class VerifyPaymentRequest(BaseModel):
    orderId: str = Field(min_length=1)
    razorpayOrderId: str = Field(min_length=1)
    razorpayPaymentId: str = Field(min_length=1)
    razorpaySignature: str = Field(min_length=1)


class OrderStatusUpdateRequest(BaseModel):
    orderStatus: Literal["placed", "confirmed", "packed", "shipped", "delivered", "cancelled"]


class ServiceRequestCreate(BaseModel):
    productId: str = ""
    productName: str = Field(min_length=2, max_length=150)
    serviceType: Literal["installation", "filter_change", "repair", "amc"]
    preferredDate: str = Field(min_length=4, max_length=40)
    address: str = Field(min_length=5, max_length=400)
    notes: str = Field(default="", max_length=500)


class ServiceStatusUpdateRequest(BaseModel):
    status: Literal["pending", "assigned", "in_progress", "completed", "cancelled"]
    adminNotes: str = Field(default="", max_length=400)


class ProductUpsertRequest(BaseModel):
    sku: str = Field(min_length=2, max_length=40)
    name: str = Field(min_length=2, max_length=160)
    categoryId: str = Field(min_length=1)
    categoryName: str = Field(min_length=1)
    description: str = Field(min_length=5, max_length=2000)
    specifications: dict[str, Any] = Field(default_factory=dict)
    images: list[str] = Field(default_factory=list)
    retailPrice: float = Field(gt=0)
    wholesalePrice: float = Field(gt=0)
    minOrderQty: int = Field(default=1, ge=1)
    tierDiscounts: list[dict[str, Any]] = Field(default_factory=list)
    stock: int = Field(ge=0)
    lowStockThreshold: int = Field(default=5, ge=0)
    isActive: bool = True
