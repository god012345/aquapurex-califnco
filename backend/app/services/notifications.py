import logging
import smtplib
from datetime import datetime, timezone
from email.message import EmailMessage
import httpx
from app.config import get_settings
from app.firebase_client import get_db, get_messaging

logger = logging.getLogger(__name__)


def save_in_app_notification(
    user_id: str,
    title: str,
    body: str,
    notif_type: str,
    reference_id: str = "",
) -> None:
    try:
        db = get_db()
        ref = db.collection("notifications").document()
        ref.set(
            {
                "id": ref.id,
                "userId": user_id,
                "title": title,
                "body": body,
                "type": notif_type,
                "referenceId": reference_id,
                "isRead": False,
                "createdAt": datetime.now(timezone.utc),
            }
        )
    except Exception as exc:
        logger.warning("Failed to save in-app notification: %s", exc)


def send_fcm_push(user_id: str, title: str, body: str, data: dict[str, str] | None = None) -> int:
    try:
        db = get_db()
        user_snap = db.collection("users").document(user_id).get()
        if not user_snap.exists:
            return 0
        tokens = (user_snap.to_dict() or {}).get("fcmTokens") or []
        if not tokens:
            return 0

        msg_mod = get_messaging()
        sent = 0
        for token in tokens[:10]:
            try:
                message = msg_mod.Message(
                    notification=msg_mod.Notification(title=title, body=body),
                    data=data or {},
                    token=token,
                )
                msg_mod.send(message)
                sent += 1
            except Exception as token_exc:
                logger.warning("FCM send failed for token %s...: %s", token[:10], token_exc)
        return sent
    except Exception as exc:
        logger.warning("FCM dispatch error: %s", exc)
        return 0


def send_email_emailjs(to_email: str, to_name: str, subject: str, message: str) -> bool:
    settings = get_settings()
    if not (settings.emailjs_service_id and settings.emailjs_template_id and settings.emailjs_public_key and to_email):
        return False

    payload = {
        "service_id": settings.emailjs_service_id,
        "template_id": settings.emailjs_template_id,
        "user_id": settings.emailjs_public_key,
        "template_params": {
            "to_email": to_email,
            "to_name": to_name or "Customer",
            "subject": subject,
            "message": message,
        },
    }
    if settings.emailjs_private_key:
        payload["accessToken"] = settings.emailjs_private_key

    try:
        with httpx.Client(timeout=8.0) as client:
            resp = client.post("https://api.emailjs.com/api/v1.0/email/send", json=payload)
            return resp.status_code in (200, 201)
    except Exception as exc:
        logger.warning("EmailJS send failed: %s", exc)
        return False


def send_email_smtp(to_email: str, to_name: str, subject: str, message: str) -> bool:
    settings = get_settings()
    if not (settings.smtp_user and settings.smtp_password and to_email):
        return False

    msg = EmailMessage()
    msg["Subject"] = subject
    msg["From"] = settings.smtp_user
    msg["To"] = to_email
    msg.set_content(f"Hi {to_name or 'Customer'},\n\n{message}\n\n— AquaPurex Team")

    try:
        with smtplib.SMTP(settings.smtp_host, settings.smtp_port, timeout=10) as server:
            server.starttls()
            server.login(settings.smtp_user, settings.smtp_password)
            server.send_message(msg)
        return True
    except Exception as exc:
        logger.warning("SMTP email send failed: %s", exc)
        return False


def send_sms_textbee(phone: str, message: str) -> bool:
    settings = get_settings()
    if not (settings.textbee_api_key and settings.textbee_device_id and phone):
        return False

    url = f"https://api.textbee.dev/api/v1/gateway/devices/{settings.textbee_device_id}/send-sms"
    headers = {"x-api-key": settings.textbee_api_key}
    payload = {"recipients": [phone], "message": message}
    try:
        with httpx.Client(timeout=8.0) as client:
            resp = client.post(url, json=payload, headers=headers)
            return resp.status_code in (200, 201)
    except Exception as exc:
        logger.warning("TextBee SMS send failed: %s", exc)
        return False


def dispatch_all_notifications(
    user_id: str,
    email: str,
    phone: str,
    name: str,
    title: str,
    body: str,
    notif_type: str,
    reference_id: str = "",
) -> dict[str, bool | int]:
    save_in_app_notification(user_id, title, body, notif_type, reference_id)
    fcm_count = send_fcm_push(user_id, title, body, {"type": notif_type, "referenceId": reference_id})
    email_ok = send_email_smtp(email, name, title, body) or send_email_emailjs(email, name, title, body)
    sms_ok = send_sms_textbee(phone, f"{title}: {body}")
    return {"fcmSent": fcm_count, "emailSent": email_ok, "smsSent": sms_ok}
