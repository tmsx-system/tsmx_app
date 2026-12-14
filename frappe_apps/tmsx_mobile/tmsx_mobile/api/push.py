import json
import time
from base64 import urlsafe_b64encode

import frappe
import requests
from frappe.utils import now_datetime

_FCM_SCOPE = "https://www.googleapis.com/auth/firebase.messaging"
_DEFAULT_KEY_PATH = "/home/tmsx/secrets/firebase-service-account.json"


@frappe.whitelist()
def register_push_token(token, platform="android"):
    user = frappe.session.user
    if not user or user == "Guest":
        frappe.throw("Login diperlukan untuk menyimpan token notifikasi.")
    token = (token or "").strip()
    if not token:
        frappe.throw("FCM token wajib diisi.")
    platform = "ios" if (platform or "").strip().lower() == "ios" else "android"

    existing = frappe.db.get_value("Mobile Push Token", {"fcm_token": token}, "name")
    if existing:
        frappe.db.set_value(
            "Mobile Push Token",
            existing,
            {
                "user": user,
                "platform": platform,
                "enabled": 1,
                "last_seen": now_datetime(),
            },
            update_modified=True,
        )
    else:
        frappe.get_doc(
            {
                "doctype": "Mobile Push Token",
                "user": user,
                "fcm_token": token,
                "platform": platform,
                "enabled": 1,
                "last_seen": now_datetime(),
            }
        ).insert(ignore_permissions=True)
    frappe.db.commit()
    return {"ok": True}


@frappe.whitelist()
def unregister_push_token(token):
    user = frappe.session.user
    token = (token or "").strip()
    if not user or user == "Guest" or not token:
        return {"ok": True}
    name = frappe.db.get_value(
        "Mobile Push Token",
        {"fcm_token": token, "user": user},
        "name",
    )
    if name:
        frappe.db.set_value("Mobile Push Token", name, "enabled", 0, update_modified=True)
        frappe.db.commit()
    return {"ok": True}


def notify_todo_assignment(doc, method=None):
    try:
        if (doc.status or "") != "Open":
            return
        user = (doc.allocated_to or "").strip()
        reference_type = (doc.reference_type or "").strip()
        reference_name = (doc.reference_name or "").strip()
        if not user or user in ("Guest", "Administrator") or not reference_name:
            return
        title = "Todo approval menunggu"
        body = f"{reference_type} {reference_name} perlu ditindaklanjuti."
        send_to_user(
            user,
            title,
            body,
            {
                "target": "approval_todo",
                "doctype": reference_type,
                "name": reference_name,
            },
        )
    except Exception:
        frappe.log_error(frappe.get_traceback(), "TMSX FCM todo notification")


def send_to_user(user, title, body, data=None):
    tokens = frappe.get_all(
        "Mobile Push Token",
        filters={"user": user, "enabled": 1},
        pluck="fcm_token",
    )
    if not tokens:
        return
    access_token, project_id = _fcm_access()
    if not access_token:
        return
    for token in tokens:
        _send_message(access_token, project_id, token, title, body, data or {})


def _service_account():
    path = frappe.conf.get("tmsx_fcm_service_account") or _DEFAULT_KEY_PATH
    try:
        with open(path, encoding="utf-8") as handle:
            return json.load(handle)
    except OSError:
        frappe.log_error(
            f"Firebase service account tidak ditemukan di {path}",
            "TMSX FCM",
        )
        return None


def _fcm_access():
    cached = frappe.cache().get_value("tmsx_fcm_access")
    if isinstance(cached, dict) and cached.get("exp", 0) > time.time() + 60:
        return cached.get("token"), cached.get("project_id")

    account = _service_account()
    if not account:
        return None, None
    try:
        from cryptography.hazmat.primitives import hashes, serialization
        from cryptography.hazmat.primitives.asymmetric import padding
    except ImportError:
        frappe.log_error(
            "Package Python cryptography belum terpasang di bench.",
            "TMSX FCM",
        )
        return None, None

    issued = int(time.time())
    header = _b64(json.dumps({"alg": "RS256", "typ": "JWT"}).encode())
    claim = _b64(
        json.dumps(
            {
                "iss": account["client_email"],
                "scope": _FCM_SCOPE,
                "aud": "https://oauth2.googleapis.com/token",
                "iat": issued,
                "exp": issued + 3600,
            }
        ).encode()
    )
    signing_input = f"{header}.{claim}".encode()
    private_key = serialization.load_pem_private_key(
        account["private_key"].encode(),
        password=None,
    )
    signature = private_key.sign(signing_input, padding.PKCS1v15(), hashes.SHA256())
    assertion = f"{header}.{claim}.{_b64(signature)}"
    response = requests.post(
        "https://oauth2.googleapis.com/token",
        data={
            "grant_type": "urn:ietf:params:oauth:grant-type:jwt-bearer",
            "assertion": assertion,
        },
        timeout=20,
    )
    response.raise_for_status()
    token = response.json()["access_token"]
    project_id = account["project_id"]
    frappe.cache().set_value(
        "tmsx_fcm_access",
        {"token": token, "project_id": project_id, "exp": issued + 3300},
    )
    return token, project_id


def _send_message(access_token, project_id, token, title, body, data):
    payload = {
        "message": {
            "token": token,
            "notification": {"title": title, "body": body},
            "data": {key: str(value) for key, value in data.items() if value},
            "android": {
                "priority": "HIGH",
                "notification": {"channel_id": "approval_todo"},
            },
            "apns": {"payload": {"aps": {"sound": "default"}}},
        }
    }
    response = requests.post(
        f"https://fcm.googleapis.com/v1/projects/{project_id}/messages:send",
        headers={
            "Authorization": f"Bearer {access_token}",
            "Content-Type": "application/json",
        },
        json=payload,
        timeout=20,
    )
    if response.status_code in (404, 400) and "UNREGISTERED" in response.text:
        name = frappe.db.get_value("Mobile Push Token", {"fcm_token": token}, "name")
        if name:
            frappe.db.set_value(
                "Mobile Push Token",
                name,
                "enabled",
                0,
                update_modified=True,
            )
        return
    if response.status_code >= 400:
        frappe.log_error(response.text[:1000], "TMSX FCM send")


def _b64(raw):
    return urlsafe_b64encode(raw).rstrip(b"=").decode()
