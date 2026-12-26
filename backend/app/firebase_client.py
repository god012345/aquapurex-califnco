import json
import os
import firebase_admin
from firebase_admin import auth, credentials, firestore, messaging
from app.config import get_settings


def init_firebase() -> None:
    if firebase_admin._apps:
        return

    settings = get_settings()
    if settings.firebase_credentials_json.strip():
        cred_dict = json.loads(settings.firebase_credentials_json)
        cred = credentials.Certificate(cred_dict)
        firebase_admin.initialize_app(cred)
    elif os.path.exists(settings.firebase_credentials_path):
        cred = credentials.Certificate(settings.firebase_credentials_path)
        firebase_admin.initialize_app(cred)
    else:
        raise RuntimeError(
            "Firebase credentials not found. Set FIREBASE_CREDENTIALS_JSON or FIREBASE_CREDENTIALS_PATH."
        )


def get_db():
    init_firebase()
    return firestore.client()


def get_auth():
    init_firebase()
    return auth


def get_messaging():
    init_firebase()
    return messaging
