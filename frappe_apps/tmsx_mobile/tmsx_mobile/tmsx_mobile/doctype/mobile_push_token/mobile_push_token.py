import frappe
from frappe.model.document import Document


class MobilePushToken(Document):
    def validate(self):
        self.user = (self.user or "").strip()
        self.fcm_token = (self.fcm_token or "").strip()
        if not self.user or not self.fcm_token:
            frappe.throw("User dan FCM token wajib diisi.")
