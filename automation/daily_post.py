"""
AquaPurex Daily AI Instagram (+ optional WAHA WhatsApp Status) Automation.
1. Prevents duplicate posts for the same UTC date.
2. Picks the least-recently-posted active in-stock product from Firestore.
3. Generates caption & hashtags with Google Gemini Flash (free tier).
4. Generates studio product image with Cloudflare Workers AI FLUX.1-schnell (fallback: Pollinations.ai).
5. Uploads JPEG (1080x1080) to Cloudinary.
6. Publishes via Instagram Graph API 2-step media container workflow.
7. Optionally posts to WhatsApp Status via WAHA.
8. Logs full execution & errors to Firestore `automation_logs`.
"""
import io
import json
import logging
import os
import sys
import time
from datetime import datetime, timezone
from typing import Any
from urllib.parse import quote

import cloudinary
import cloudinary.uploader
import httpx
from dotenv import load_dotenv
from PIL import Image

sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "backend")))
load_dotenv()

from app.firebase_client import get_db  # noqa: E402

logging.basicConfig(level=logging.INFO, format="%(asctime)s [%(levelname)s] %(message)s")
logger = logging.getLogger("aquapurex.automation")


def with_retry(fn, attempts: int = 3, base_delay: float = 2.0):
    last_exc = None
    for i in range(attempts):
        try:
            return fn()
        except Exception as exc:
            last_exc = exc
            if i < attempts - 1:
                sleep_s = base_delay * (2**i)
                logger.warning("Attempt %d failed (%s). Retrying in %.1fs...", i + 1, exc, sleep_s)
                time.sleep(sleep_s)
    raise last_exc


def already_posted_today(db, run_date: str) -> bool:
    docs = (
        db.collection("automation_logs")
        .where("runDate", "==", run_date)
        .where("status", "==", "success")
        .limit(1)
        .stream()
    )
    return any(True for _ in docs)


def select_next_product(db) -> dict[str, Any]:
    docs = db.collection("products").where("isActive", "==", True).stream()
    candidates = []
    for d in docs:
        data = d.to_dict() or {}
        if int(data.get("stock", 0)) > 0:
            candidates.append(data)
    if not candidates:
        raise RuntimeError("No active in-stock products found in Firestore.")
    candidates.sort(key=lambda p: str(p.get("lastPostedAt") or ""))
    return candidates[0]


def generate_caption_and_hashtags(product: dict[str, Any]) -> tuple[str, str]:
    api_key = os.getenv("GEMINI_API_KEY", "").strip()
    name = product["name"]
    desc = product.get("description", "")
    price = product.get("retailPrice", 0)

    if not api_key:
        caption = f"Upgrade to pure, healthy hydration with {name}! {desc} Starting at ₹{price:.0f}."
        hashtags = "#AquaPurex #WaterPurifier #CleanWater #ROPurifier #HealthyLiving #PureWater #SmartHome"
        return caption, hashtags

    prompt = (
        f"Write a crisp, high-converting Instagram post caption (2-3 sentences, no markdown) for an Indian water purifier brand 'AquaPurex'.\n"
        f"Product: {name}\nPrice: ₹{price:.0f}\nDetails: {desc}\n"
        f"Return JSON strictly with keys 'caption' and 'hashtags' (12 relevant hashtags in one string)."
    )
    url = f"https://generativelanguage.googleapis.com/v1beta/models/gemini-2.0-flash:generateContent?key={api_key}"

    def _call():
        with httpx.Client(timeout=20.0) as client:
            r = client.post(
                url,
                json={
                    "contents": [{"parts": [{"text": prompt}]}],
                    "generationConfig": {"responseMimeType": "application/json"},
                },
            )
            r.raise_for_status()
            text = r.json()["candidates"][0]["content"]["parts"][0]["text"]
            parsed = json.loads(text)
            return parsed["caption"].strip(), parsed["hashtags"].strip()

    return with_retry(_call)


def generate_product_image_bytes(product: dict[str, Any]) -> bytes:
    cf_account = os.getenv("CLOUDFLARE_ACCOUNT_ID", "").strip()
    cf_token = os.getenv("CLOUDFLARE_API_TOKEN", "").strip()
    prompt = (
        f"Clean studio commercial product photography of {product['name']}, modern sleek water purifier "
        f"with crystal clear water droplets on minimalist white marble countertop, soft teal studio lighting, 4k photorealistic"
    )

    if cf_account and cf_token:
        url = f"https://api.cloudflare.com/client/v4/accounts/{cf_account}/ai/run/@cf/black-forest-labs/flux-1-schnell"

        def _call_cf():
            with httpx.Client(timeout=60.0) as client:
                r = client.post(
                    url,
                    headers={"Authorization": f"Bearer {cf_token}"},
                    json={"prompt": prompt},
                )
                r.raise_for_status()
                if r.headers.get("content-type", "").startswith("application/json"):
                    import base64

                    b64 = r.json()["result"]["image"]
                    return base64.b64decode(b64)
                return r.content

        try:
            raw = with_retry(_call_cf, attempts=2)
            return _normalize_jpeg_1080(raw)
        except Exception as exc:
            logger.warning("Cloudflare Workers AI failed (%s); falling back to Pollinations.", exc)

    poll_url = f"https://image.pollinations.ai/prompt/{quote(prompt)}?width=1080&height=1080&nologo=true"

    def _call_poll():
        with httpx.Client(timeout=60.0, follow_redirects=True) as client:
            r = client.get(poll_url)
            r.raise_for_status()
            return r.content

    raw = with_retry(_call_poll, attempts=2)
    return _normalize_jpeg_1080(raw)


def _normalize_jpeg_1080(raw_bytes: bytes) -> bytes:
    img = Image.open(io.BytesIO(raw_bytes)).convert("RGB")
    img = img.resize((1080, 1080), Image.Resampling.LANCZOS)
    out = io.BytesIO()
    img.save(out, format="JPEG", quality=90)
    return out.getvalue()


def upload_to_cloudinary(jpeg_bytes: bytes, public_id: str) -> str:
    cloudinary.config(
        cloud_name=os.environ["CLOUDINARY_CLOUD_NAME"],
        api_key=os.environ["CLOUDINARY_API_KEY"],
        api_secret=os.environ["CLOUDINARY_API_SECRET"],
        secure=True,
    )
    res = cloudinary.uploader.upload(
        io.BytesIO(jpeg_bytes),
        folder="aquapurex_daily",
        public_id=public_id,
        format="jpg",
        overwrite=True,
    )
    return res["secure_url"]


def publish_to_instagram(image_url: str, full_caption: str) -> tuple[str, str]:
    ig_user_id = os.environ["IG_USER_ID"]
    access_token = os.environ["IG_ACCESS_TOKEN"]
    base = "https://graph.facebook.com/v21.0"

    def _create_container():
        with httpx.Client(timeout=20.0) as client:
            r = client.post(
                f"{base}/{ig_user_id}/media",
                data={"image_url": image_url, "caption": full_caption, "access_token": access_token},
            )
            r.raise_for_status()
            return r.json()["id"]

    container_id = with_retry(_create_container)
    time.sleep(5)

    def _publish():
        with httpx.Client(timeout=20.0) as client:
            r = client.post(
                f"{base}/{ig_user_id}/media_publish",
                data={"creation_id": container_id, "access_token": access_token},
            )
            r.raise_for_status()
            return r.json()["id"]

    media_id = with_retry(_publish)
    return container_id, media_id


def post_whatsapp_status_waha(image_url: str, caption: str) -> str:
    waha_url = os.getenv("WAHA_BASE_URL", "").strip()
    if not waha_url:
        return "skipped"
    session = os.getenv("WAHA_SESSION", "default")
    api_key = os.getenv("WAHA_API_KEY", "")
    headers = {"X-Api-Key": api_key} if api_key else {}
    try:
        with httpx.Client(timeout=15.0) as client:
            r = client.post(
                f"{waha_url.rstrip('/')}/api/{session}/status/image",
                headers=headers,
                json={"file": {"url": image_url}, "caption": caption},
            )
            r.raise_for_status()
            return "posted"
    except Exception as exc:
        logger.warning("WAHA WhatsApp Status failed: %s", exc)
        return "failed"


def run_daily_automation() -> dict[str, Any]:
    db = get_db()
    now = datetime.now(timezone.utc)
    run_date = now.strftime("%Y-%m-%d")

    if already_posted_today(db, run_date):
        logger.info("Already posted for %s. Skipping duplicate run.", run_date)
        return {"status": "skipped_duplicate", "runDate": run_date}

    log_ref = db.collection("automation_logs").document()
    product: dict[str, Any] = {}
    image_url = ""
    caption = ""
    hashtags = ""
    container_id = ""
    media_id = ""
    waha_status = "skipped"

    try:
        product = select_next_product(db)
        logger.info("Selected product: %s (%s)", product["name"], product["id"])

        caption, hashtags = generate_caption_and_hashtags(product)
        jpeg_bytes = generate_product_image_bytes(product)
        image_url = upload_to_cloudinary(jpeg_bytes, f"{run_date}_{product['id']}")
        full_caption = f"{caption}\n\n{hashtags}"

        container_id, media_id = publish_to_instagram(image_url, full_caption)
        waha_status = post_whatsapp_status_waha(image_url, full_caption)

        db.collection("products").document(product["id"]).update({"lastPostedAt": now})
        result = {
            "logId": log_ref.id,
            "runDate": run_date,
            "productId": product["id"],
            "productName": product["name"],
            "generatedImageUrl": image_url,
            "caption": caption,
            "hashtags": hashtags,
            "igContainerId": container_id,
            "igMediaId": media_id,
            "whatsappStatus": waha_status,
            "status": "success",
            "errorMessage": "",
            "createdAt": now,
        }
        log_ref.set(result)
        logger.info("Daily post succeeded! IG Media ID: %s", media_id)
        return result
    except Exception as exc:
        logger.error("Daily automation failed: %s", exc)
        log_ref.set(
            {
                "logId": log_ref.id,
                "runDate": run_date,
                "productId": product.get("id", ""),
                "productName": product.get("name", ""),
                "generatedImageUrl": image_url,
                "caption": caption,
                "hashtags": hashtags,
                "igContainerId": container_id,
                "igMediaId": media_id,
                "whatsappStatus": waha_status,
                "status": "failed",
                "errorMessage": str(exc),
                "createdAt": now,
            }
        )
        raise


if __name__ == "__main__":
    run_daily_automation()
