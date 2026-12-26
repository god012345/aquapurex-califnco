from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from slowapi import Limiter, _rate_limit_exceeded_handler
from slowapi.errors import RateLimitExceeded
from slowapi.util import get_remote_address
from app.config import get_settings
from app.routers import admin, auth, dealers, orders, services

settings = get_settings()
limiter = Limiter(key_func=get_remote_address, default_limits=["120/minute"])

app = FastAPI(
    title="AquaPurex E-Commerce API",
    version="1.0.0",
    description="Califnco Round 1 — FastAPI Backend for Customer, Dealer, Admin & AI Automation",
)

app.state.limiter = limiter
app.add_exception_handler(RateLimitExceeded, _rate_limit_exceeded_handler)

app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.cors_origin_list,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(auth.router)
app.include_router(dealers.router)
app.include_router(orders.router)
app.include_router(services.router)
app.include_router(admin.router)


@app.get("/health")
def health():
    return {"status": "ok", "service": "aquapurex-api"}
