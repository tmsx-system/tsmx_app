import frappe


WORKSPACE_LOGO = "/assets/tmsx_mobile/images/logo.png"

MOBILE_ROLES = [
    "Developer",
    "Company Administrator",
    "Director",
    "Sales",
    "Admin Sales",
    "Sales Admin",
    "Sales Manager",
    "Sales User",
    "Collection Admin",
    "Collection Manager",
    "Collection User",
    "Purchase Admin",
    "Purchase Manager",
    "Purchase User",
    "Buying Manager",
    "Buying User",
    "Warehouse Admin",
    "Warehouse Manager",
    "Warehouse User",
    "Quality Control Admin",
    "Quality Control Manager",
    "Quality Control User",
    "Logistics Admin",
    "Logistics Manager",
    "Logistics User",
    "Driver",
    "Finance Admin",
    "Finance Manager",
    "Finance User",
    "Accounting Admin",
    "Accounting Manager",
    "Accounting User",
    "Plantation Admin",
    "Plantation Manager",
    "Plantation Supervisor",
    "SPG",
]

DEFAULT_ROLE_MODULES = {
    "Administrator": ["dashboard", "sales", "spg", "purchase", "stock", "warehouse", "logistics", "finance", "accounting", "approvals"],
    "System Manager": ["dashboard", "sales", "spg", "purchase", "stock", "warehouse", "logistics", "finance", "accounting", "approvals"],
    "Developer": ["dashboard", "sales", "spg", "purchase", "stock", "warehouse", "logistics", "finance", "accounting", "approvals"],
    "Admin Sales": ["dashboard", "sales", "spg", "approvals"],
    "Sales Admin": ["dashboard", "sales", "spg", "approvals"],
    "Sales Manager": ["dashboard", "sales", "spg", "approvals"],
    "Sales User": ["dashboard", "sales"],
    "Sales": ["dashboard", "sales"],
    "SPG": ["dashboard", "spg"],
    "Collection Admin": ["dashboard", "sales", "approvals"],
    "Collection Manager": ["dashboard", "sales", "approvals"],
    "Collection User": ["dashboard", "sales"],
    "Purchase Admin": ["dashboard", "purchase", "approvals"],
    "Purchase Manager": ["dashboard", "purchase", "approvals"],
    "Purchase": ["dashboard", "purchase"],
    "Purchase User": ["dashboard", "purchase"],
    "Buying Manager": ["dashboard", "purchase", "approvals"],
    "Buying User": ["dashboard", "purchase"],
    "Warehouse Admin": ["dashboard", "stock", "warehouse", "approvals"],
    "Warehouse Manager": ["dashboard", "stock", "warehouse", "approvals"],
    "Warehouse User": ["dashboard", "stock", "warehouse"],
    "Stock Manager": ["dashboard", "stock", "warehouse"],
    "Stock User": ["dashboard", "stock", "warehouse"],
    "Warehouse": ["dashboard", "stock", "warehouse"],
    "Quality Control Admin": ["dashboard", "stock", "warehouse", "quality_control", "approvals"],
    "Quality Control Manager": ["dashboard", "stock", "warehouse", "quality_control", "approvals"],
    "Quality Control User": ["dashboard", "stock", "warehouse", "quality_control"],
    "Quality Control": ["dashboard", "stock", "warehouse", "quality_control"],
    "Logistics Admin": ["dashboard", "logistics", "approvals"],
    "Logistics Manager": ["dashboard", "logistics", "approvals"],
    "Logistics User": ["dashboard", "logistics"],
    "Logistics": ["dashboard", "logistics"],
    "Driver": ["dashboard", "logistics"],
    "Finance Admin": ["dashboard", "finance", "approvals"],
    "Finance Manager": ["dashboard", "finance", "approvals"],
    "Finance User": ["dashboard", "finance"],
    "Accounting Admin": ["dashboard", "accounting", "approvals"],
    "Accounting Manager": ["dashboard", "accounting", "approvals"],
    "Accounting User": ["dashboard", "accounting"],
    "Plantation Admin": ["dashboard", "plantation", "approvals"],
    "Plantation Manager": ["dashboard", "plantation", "approvals"],
    "Plantation Supervisor": ["dashboard", "plantation"],
    "Delivery User": ["dashboard", "logistics"],
}

WORKSPACE_SHORTCUTS = [
    {"label": "TMSX Mobile Settings", "type": "DocType", "link_to": "TMSX Mobile Settings", "color": "Green", "icon": "settings"},
    {"label": "Sales Visit", "type": "DocType", "link_to": "Sales Visit", "color": "Green", "icon": "map-pin"},
    {"label": "NOO Request", "type": "DocType", "link_to": "NOO Request", "color": "Green", "icon": "file-plus"},
    {"label": "Promo Request", "type": "DocType", "link_to": "Promo Request", "color": "Green", "icon": "tag"},
    {"label": "SPG Assignment", "type": "DocType", "link_to": "SPG Assignment", "color": "Green", "icon": "users"},
    {"label": "Store Target By SPG", "type": "DocType", "link_to": "Store Target By SPG", "color": "Green", "icon": "target"},
    {"label": "SPG Visit", "type": "DocType", "link_to": "SPG Visit", "color": "Green", "icon": "footprints"},
    {"label": "SPG Daily Activity", "type": "DocType", "link_to": "SPG Daily Activity", "color": "Green", "icon": "calendar"},
    {"label": "SPG Daily Report", "type": "DocType", "link_to": "SPG Daily Report", "color": "Green", "icon": "clipboard"},
    {"label": "Users", "type": "DocType", "link_to": "User", "color": "Grey", "icon": "user"},
    {"label": "Roles", "type": "DocType", "link_to": "Role", "color": "Grey", "icon": "shield"},
    {"label": "Companies", "type": "DocType", "link_to": "Company", "color": "Grey", "icon": "building"},
    {"label": "Warehouses", "type": "DocType", "link_to": "Warehouse", "color": "Grey", "icon": "warehouse"},
]

WORKSPACE_LINK_GROUPS = [
    {
        "label": "Mobile Configuration",
        "icon": "setting-gear",
        "links": [
            ("TMSX Mobile Settings", "DocType", "TMSX Mobile Settings"),
            ("Role Module Mapping", "DocType", "TMSX Mobile Settings"),
            ("User", "DocType", "User"),
            ("Role", "DocType", "Role"),
            ("Role Profile", "DocType", "Role Profile"),
            ("Workflow", "DocType", "Workflow"),
            ("Workflow Action", "DocType", "Workflow Action"),
        ],
    },
    {
        "label": "Site Scope & Master Data",
        "icon": "organization",
        "links": [
            ("Company", "DocType", "Company"),
            ("Warehouse", "DocType", "Warehouse"),
            ("Item", "DocType", "Item"),
            ("Item Group", "DocType", "Item Group"),
            ("Customer", "DocType", "Customer"),
            ("Customer Group", "DocType", "Customer Group"),
            ("Supplier", "DocType", "Supplier"),
            ("Supplier Group", "DocType", "Supplier Group"),
            ("Employee", "DocType", "Employee"),
        ],
    },
    {
        "label": "Sales Mobile",
        "icon": "sales",
        "links": [
            ("Sales Visit", "DocType", "Sales Visit"),
            ("SPG Visit", "DocType", "SPG Visit"),
            ("SPG Assignment", "DocType", "SPG Assignment"),
            ("Store Target By SPG", "DocType", "Store Target By SPG"),
            ("SPG Daily Activity", "DocType", "SPG Daily Activity"),
            ("SPG Daily Report", "DocType", "SPG Daily Report"),
            ("Sales Order", "DocType", "Sales Order"),
            ("Sales Invoice", "DocType", "Sales Invoice"),
            ("Delivery Note", "DocType", "Delivery Note"),
            ("Payment Entry", "DocType", "Payment Entry"),
            ("Sales Analytics", "Report", "Sales Analytics"),
            ("Item-wise Sales Register", "Report", "Item-wise Sales Register"),
            ("Sales Order Analysis", "Report", "Sales Order Analysis"),
            ("Accounts Receivable", "Report", "Accounts Receivable"),
        ],
    },
    {
        "label": "Purchase Mobile",
        "icon": "buying",
        "links": [
            ("Material Request", "DocType", "Material Request"),
            ("Purchase Order", "DocType", "Purchase Order"),
            ("Purchase Receipt", "DocType", "Purchase Receipt"),
            ("Purchase Invoice", "DocType", "Purchase Invoice"),
            ("Supplier Quotation", "DocType", "Supplier Quotation"),
            ("Purchase Analytics", "Report", "Purchase Analytics"),
            ("Purchase Order Analysis", "Report", "Purchase Order Analysis"),
            ("Supplier Quotation Comparison", "Report", "Supplier Quotation Comparison"),
            ("Accounts Payable", "Report", "Accounts Payable"),
        ],
    },
    {
        "label": "Warehouse & Stock Mobile",
        "icon": "stock",
        "links": [
            ("Stock Entry", "DocType", "Stock Entry"),
            ("Stock Reconciliation", "DocType", "Stock Reconciliation"),
            ("Bin", "DocType", "Bin"),
            ("Batch", "DocType", "Batch"),
            ("Serial No", "DocType", "Serial No"),
            ("Stock Balance", "Report", "Stock Balance"),
            ("Stock Ledger", "Report", "Stock Ledger"),
            ("Stock Analytics", "Report", "Stock Analytics"),
            ("Item Shortage Report", "Report", "Item Shortage Report"),
        ],
    },
    {
        "label": "Logistics & QC Mobile",
        "icon": "truck",
        "links": [
            ("Delivery Trip", "DocType", "Delivery Trip"),
            ("Vehicle", "DocType", "Vehicle"),
            ("Driver", "DocType", "Driver"),
            ("Quality Inspection", "DocType", "Quality Inspection"),
            ("Quality Inspection Template", "DocType", "Quality Inspection Template"),
            ("Quality Goal", "DocType", "Quality Goal"),
            ("Quality Procedure", "DocType", "Quality Procedure"),
        ],
    },
    {
        "label": "Finance & Accounting Reports",
        "icon": "accounting",
        "links": [
            ("General Ledger", "Report", "General Ledger"),
            ("Trial Balance", "Report", "Trial Balance"),
            ("Profit and Loss Statement", "Report", "Profit and Loss Statement"),
            ("Balance Sheet", "Report", "Balance Sheet"),
            ("Cash Flow", "Report", "Cash Flow"),
            ("Payment Ledger", "Report", "Payment Ledger"),
        ],
    },
]


def after_install():
    setup_mobile_roles()
    setup_mobile_custom_fields()
    setup_sales_visit_doctype()
    setup_noo_request_doctype()
    setup_promo_request_doctype()
    setup_mobile_permissions()
    setup_mobile_settings()
    setup_mobile_workspace()


def setup_mobile_roles():
    if not frappe.db.exists("DocType", "Role"):
        return

    for role in MOBILE_ROLES:
        if frappe.db.exists("Role", role):
            continue
        doc = frappe.new_doc("Role")
        doc.role_name = role
        if doc.meta.has_field("desk_access"):
            doc.desk_access = 1
        if doc.meta.has_field("is_custom"):
            doc.is_custom = 1
        doc.insert(ignore_permissions=True)
    frappe.db.commit()


def setup_mobile_custom_fields():
    """Create small ERPNext custom fields used by the mobile app."""
    if not frappe.db.exists("DocType", "Custom Field"):
        return

    for doctype in ("Address", "Customer"):
        if not frappe.db.exists("DocType", doctype):
            continue
        _ensure_custom_field(
            doctype,
            {
                "fieldname": "custom_visit_location_section",
                "label": "Mobile Visit Location",
                "fieldtype": "Section Break",
                "insert_after": "disabled" if doctype == "Customer" else "email_id",
            },
        )
        _ensure_custom_field(
            doctype,
            {
                "fieldname": "custom_latitude",
                "label": "Latitude",
                "fieldtype": "Float",
                "insert_after": "custom_visit_location_section",
            },
        )
        _ensure_custom_field(
            doctype,
            {
                "fieldname": "custom_longitude",
                "label": "Longitude",
                "fieldtype": "Float",
                "insert_after": "custom_latitude",
            },
        )
        _ensure_custom_field(
            doctype,
            {
                "fieldname": "custom_geofence_radius",
                "label": "Geofence Radius (meter)",
                "fieldtype": "Float",
                "default": "250",
                "insert_after": "custom_longitude",
            },
        )

    if frappe.db.exists("DocType", "Sales Order"):
        _ensure_custom_field(
            "Sales Order",
            {
                "fieldname": "noted",
                "label": "Noted",
                "fieldtype": "Small Text",
                "insert_after": "represents_company",
            },
        )
    frappe.db.commit()


def _ensure_custom_field(doctype, values):
    fieldname = values["fieldname"]
    name = f"{doctype}-{fieldname}"
    if frappe.db.exists("Custom Field", name):
        doc = frappe.get_doc("Custom Field", name)
        changed = False
        for key, value in values.items():
            if getattr(doc, key, None) != value:
                setattr(doc, key, value)
                changed = True
        if changed:
            doc.save(ignore_permissions=True)
        return

    doc = frappe.new_doc("Custom Field")
    doc.dt = doctype
    for key, value in values.items():
        setattr(doc, key, value)
    doc.insert(ignore_permissions=True)


def setup_sales_visit_doctype():
    """Keep Sales Visit compatible with Employee Checkin based mobile visits."""
    if not frappe.db.exists("DocType", "Sales Visit"):
        return

    doc = frappe.get_doc("DocType", "Sales Visit")
    changed = False
    fields = {field.fieldname: field for field in doc.fields or []}
    desired = [
        {
            "fieldname": "employee",
            "label": "Employee",
            "fieldtype": "Link",
            "options": "Employee",
            "insert_after": "sales_person",
        },
        {
            "fieldname": "employee_checkin_in",
            "label": "Employee Checkin IN",
            "fieldtype": "Link",
            "options": "Employee Checkin",
            "read_only": 1,
            "insert_after": "employee",
        },
        {
            "fieldname": "employee_checkin_out",
            "label": "Employee Checkin OUT",
            "fieldtype": "Link",
            "options": "Employee Checkin",
            "read_only": 1,
            "insert_after": "employee_checkin_in",
        },
    ]
    for field_values in desired:
        fieldname = field_values["fieldname"]
        if fieldname in fields:
            field = fields[fieldname]
            for key, value in field_values.items():
                if key == "insert_after":
                    continue
                if getattr(field, key, None) != value:
                    setattr(field, key, value)
                    changed = True
            continue
        doc.append("fields", field_values)
        fields[fieldname] = doc.fields[-1]
        changed = True

    if changed:
        doc.save(ignore_permissions=True)
        frappe.clear_cache(doctype="Sales Visit")
        frappe.db.commit()


def setup_noo_request_doctype():
    """Keep NOO Request focused on the fields needed before Customer creation."""
    if not frappe.db.exists("DocType", "NOO Request"):
        return

    allowed_fields = {
        "naming_series",
        "request_date",
        "status",
        "company",
        "sales_person",
        "customer_section",
        "customer_name",
        "customer_type",
        "customer_group",
        "mobile_no",
        "address_line1",
    }
    doc = frappe.get_doc("DocType", "NOO Request")
    original_count = len(doc.fields or [])
    doc.set(
        "fields",
        [field for field in doc.fields if field.fieldname in allowed_fields],
    )
    if len(doc.fields or []) != original_count:
        doc.save(ignore_permissions=True)
        frappe.clear_cache(doctype="NOO Request")
        frappe.db.commit()


def setup_promo_request_doctype():
    """Keep Promo Request compatible with the mobile create flow."""
    changed = False

    if frappe.db.exists("DocType", "Promo Request"):
        doc = frappe.get_doc("DocType", "Promo Request")
        for field in doc.fields or []:
            if field.fieldname in {"sales_person", "amended_from"} and getattr(field, "reqd", 0):
                field.reqd = 0
                changed = True
        if changed:
            doc.save(ignore_permissions=True)
            frappe.clear_cache(doctype="Promo Request")

    item_changed = False
    if frappe.db.exists("DocType", "Promo Request Item"):
        item_doc = frappe.get_doc("DocType", "Promo Request Item")
        for field in item_doc.fields or []:
            if field.fieldname == "requested_rate" and getattr(field, "reqd", 0):
                field.reqd = 0
                item_changed = True
        if item_changed:
            item_doc.save(ignore_permissions=True)
            frappe.clear_cache(doctype="Promo Request Item")

    if changed or item_changed:
        frappe.db.commit()


MOBILE_ROLE_DOCTYPE_PERMISSIONS = {
    "Sales": {
        "Company": {"read": 1, "select": 1},
        "Customer": {"read": 1, "select": 1},
        "Address": {"read": 1, "select": 1},
        "Customer Group": {"read": 1, "select": 1},
        "Territory": {"read": 1, "select": 1},
        "Employee": {"read": 1, "select": 1},
        "Sales Person": {"read": 1, "select": 1},
        "Sales Team": {"read": 1, "select": 1},
        "Item": {"read": 1, "select": 1},
        "Item Group": {"read": 1, "select": 1},
        "Warehouse": {"read": 1, "select": 1},
        "Price List": {"read": 1, "select": 1},
        "Item Price": {"read": 1, "select": 1},
        "Sales Order": {"read": 1, "select": 1, "create": 1, "write": 1},
        "Sales Order Item": {"read": 1, "select": 1},
        "Delivery Note": {"read": 1, "select": 1},
        "Delivery Note Item": {"read": 1, "select": 1},
        "Sales Invoice": {"read": 1, "select": 1},
        "Sales Invoice Item": {"read": 1, "select": 1},
        "Payment Entry": {"read": 1, "select": 1, "create": 1, "write": 1},
        "Employee Checkin": {"read": 1, "select": 1, "create": 1, "write": 1},
        "File": {"read": 1, "select": 1, "create": 1, "write": 1},
        "Sales Visit": {"read": 1, "select": 1, "create": 1, "write": 1},
        "NOO Request": {"read": 1, "select": 1, "create": 1, "write": 1},
        "Promo Request": {"read": 1, "select": 1, "create": 1, "write": 1},
        "Promo Request Item": {"read": 1, "select": 1, "create": 1, "write": 1},
    },
    "Sales User": {
        "Company": {"read": 1, "select": 1},
        "Customer": {"read": 1, "select": 1},
        "Address": {"read": 1, "select": 1},
        "Customer Group": {"read": 1, "select": 1},
        "Territory": {"read": 1, "select": 1},
        "Employee": {"read": 1, "select": 1},
        "Sales Person": {"read": 1, "select": 1},
        "Sales Team": {"read": 1, "select": 1},
        "Item": {"read": 1, "select": 1},
        "Item Group": {"read": 1, "select": 1},
        "Warehouse": {"read": 1, "select": 1},
        "Price List": {"read": 1, "select": 1},
        "Item Price": {"read": 1, "select": 1},
        "Sales Order": {"read": 1, "select": 1, "create": 1, "write": 1},
        "Sales Order Item": {"read": 1, "select": 1},
        "Delivery Note": {"read": 1, "select": 1},
        "Delivery Note Item": {"read": 1, "select": 1},
        "Sales Invoice": {"read": 1, "select": 1},
        "Sales Invoice Item": {"read": 1, "select": 1},
        "Payment Entry": {"read": 1, "select": 1, "create": 1, "write": 1},
        "Employee Checkin": {"read": 1, "select": 1, "create": 1, "write": 1},
        "File": {"read": 1, "select": 1, "create": 1, "write": 1},
        "Sales Visit": {"read": 1, "select": 1, "create": 1, "write": 1},
        "NOO Request": {"read": 1, "select": 1, "create": 1, "write": 1},
        "Promo Request": {"read": 1, "select": 1, "create": 1, "write": 1},
        "Promo Request Item": {"read": 1, "select": 1, "create": 1, "write": 1},
    },
    "Sales Manager": {
        "Company": {"read": 1, "select": 1},
        "Customer": {"read": 1, "select": 1},
        "Address": {"read": 1, "select": 1},
        "Customer Group": {"read": 1, "select": 1},
        "Territory": {"read": 1, "select": 1},
        "Employee": {"read": 1, "select": 1},
        "Sales Person": {"read": 1, "select": 1},
        "Sales Team": {"read": 1, "select": 1},
        "Item": {"read": 1, "select": 1},
        "Warehouse": {"read": 1, "select": 1},
        "Sales Order": {"read": 1, "select": 1, "create": 1, "write": 1, "submit": 1},
        "Delivery Note": {"read": 1, "select": 1},
        "Sales Invoice": {"read": 1, "select": 1},
        "Payment Entry": {"read": 1, "select": 1, "create": 1, "write": 1},
        "Employee Checkin": {"read": 1, "select": 1, "create": 1, "write": 1, "report": 1},
        "File": {"read": 1, "select": 1, "create": 1, "write": 1},
        "Sales Visit": {"read": 1, "select": 1, "create": 1, "write": 1, "report": 1},
        "NOO Request": {"read": 1, "select": 1, "create": 1, "write": 1, "report": 1},
        "Promo Request": {"read": 1, "select": 1, "create": 1, "write": 1, "report": 1},
        "Promo Request Item": {"read": 1, "select": 1, "create": 1, "write": 1},
    },
    "Sales Admin": {
        "Company": {"read": 1, "select": 1},
        "Customer": {"read": 1, "select": 1},
        "Address": {"read": 1, "select": 1},
        "Customer Group": {"read": 1, "select": 1},
        "Territory": {"read": 1, "select": 1},
        "Employee": {"read": 1, "select": 1},
        "Sales Person": {"read": 1, "select": 1},
        "Sales Team": {"read": 1, "select": 1},
        "Item": {"read": 1, "select": 1},
        "Warehouse": {"read": 1, "select": 1},
        "Sales Order": {"read": 1, "select": 1, "create": 1, "write": 1, "submit": 1, "cancel": 1},
        "Delivery Note": {"read": 1, "select": 1},
        "Sales Invoice": {"read": 1, "select": 1},
        "Payment Entry": {"read": 1, "select": 1, "create": 1, "write": 1},
        "Employee Checkin": {"read": 1, "select": 1, "create": 1, "write": 1, "delete": 1, "report": 1},
        "File": {"read": 1, "select": 1, "create": 1, "write": 1, "delete": 1},
        "Sales Visit": {"read": 1, "select": 1, "create": 1, "write": 1, "delete": 1, "report": 1},
        "NOO Request": {"read": 1, "select": 1, "create": 1, "write": 1, "delete": 1, "report": 1},
        "Promo Request": {"read": 1, "select": 1, "create": 1, "write": 1, "delete": 1, "report": 1},
        "Promo Request Item": {"read": 1, "select": 1, "create": 1, "write": 1, "delete": 1},
    },
    "Admin Sales": {
        "Company": {"read": 1, "select": 1},
        "Customer": {"read": 1, "select": 1},
        "Address": {"read": 1, "select": 1},
        "Customer Group": {"read": 1, "select": 1},
        "Territory": {"read": 1, "select": 1},
        "Employee": {"read": 1, "select": 1},
        "Sales Person": {"read": 1, "select": 1},
        "Sales Team": {"read": 1, "select": 1},
        "Item": {"read": 1, "select": 1},
        "Warehouse": {"read": 1, "select": 1},
        "Sales Order": {"read": 1, "select": 1, "create": 1, "write": 1, "submit": 1, "cancel": 1},
        "Delivery Note": {"read": 1, "select": 1},
        "Sales Invoice": {"read": 1, "select": 1},
        "Payment Entry": {"read": 1, "select": 1, "create": 1, "write": 1},
        "Employee Checkin": {"read": 1, "select": 1, "create": 1, "write": 1, "delete": 1, "report": 1},
        "File": {"read": 1, "select": 1, "create": 1, "write": 1, "delete": 1},
        "Sales Visit": {"read": 1, "select": 1, "create": 1, "write": 1, "delete": 1, "report": 1},
        "NOO Request": {"read": 1, "select": 1, "create": 1, "write": 1, "delete": 1, "report": 1},
        "Promo Request": {"read": 1, "select": 1, "create": 1, "write": 1, "delete": 1, "report": 1},
        "Promo Request Item": {"read": 1, "select": 1, "create": 1, "write": 1, "delete": 1},
    },
    "SPG": {
        "Company": {"read": 1, "select": 1},
        "Customer": {"read": 1, "select": 1},
        "Address": {"read": 1, "select": 1},
        "Employee": {"read": 1, "select": 1},
        "Item": {"read": 1, "select": 1},
        "UOM": {"read": 1, "select": 1},
        "Employee Checkin": {"read": 1, "select": 1, "create": 1, "write": 1},
        "File": {"read": 1, "select": 1, "create": 1, "write": 1},
        "SPG Assignment": {"read": 1, "select": 1},
        "SPG Assignment Item": {"read": 1, "select": 1},
        "Store Target By SPG": {"read": 1, "select": 1},
        "Store Target Item By SPG": {"read": 1, "select": 1},
        "SPG Visit": {"read": 1, "select": 1, "create": 1, "write": 1},
        "SPG Daily Activity": {"read": 1, "select": 1, "create": 1, "write": 1},
        "SPG Daily Activity Photo": {"read": 1, "select": 1, "create": 1, "write": 1},
        "SPG Daily Report": {"read": 1, "select": 1, "create": 1, "write": 1},
        "SPG Daily Report Item": {"read": 1, "select": 1, "create": 1, "write": 1},
    },
    "Purchase User": {
        "Company": {"read": 1, "select": 1},
        "Supplier": {"read": 1, "select": 1},
        "Supplier Group": {"read": 1, "select": 1},
        "Item": {"read": 1, "select": 1},
        "Item Group": {"read": 1, "select": 1},
        "Warehouse": {"read": 1, "select": 1},
        "Price List": {"read": 1, "select": 1},
        "Item Price": {"read": 1, "select": 1},
        "Material Request": {"read": 1, "select": 1, "create": 1, "write": 1},
        "Material Request Item": {"read": 1, "select": 1},
        "Purchase Order": {"read": 1, "select": 1, "create": 1, "write": 1},
        "Purchase Order Item": {"read": 1, "select": 1},
        "Purchase Receipt": {"read": 1, "select": 1, "create": 1, "write": 1},
        "Purchase Receipt Item": {"read": 1, "select": 1},
        "Purchase Invoice": {"read": 1, "select": 1, "create": 1, "write": 1},
        "Purchase Invoice Item": {"read": 1, "select": 1},
        "Supplier Quotation": {"read": 1, "select": 1},
        "Quality Inspection": {"read": 1, "select": 1, "create": 1, "write": 1},
        "File": {"read": 1, "select": 1, "create": 1, "write": 1},
    },
    "Purchase Manager": {
        "Company": {"read": 1, "select": 1},
        "Supplier": {"read": 1, "select": 1},
        "Item": {"read": 1, "select": 1},
        "Warehouse": {"read": 1, "select": 1},
        "Material Request": {"read": 1, "select": 1, "create": 1, "write": 1, "submit": 1},
        "Purchase Order": {"read": 1, "select": 1, "create": 1, "write": 1, "submit": 1},
        "Purchase Receipt": {"read": 1, "select": 1, "create": 1, "write": 1, "submit": 1},
        "Purchase Invoice": {"read": 1, "select": 1, "create": 1, "write": 1, "submit": 1},
        "Supplier Quotation": {"read": 1, "select": 1},
        "Quality Inspection": {"read": 1, "select": 1, "create": 1, "write": 1},
        "File": {"read": 1, "select": 1, "create": 1, "write": 1},
    },
    "Purchase Admin": {
        "Company": {"read": 1, "select": 1},
        "Supplier": {"read": 1, "select": 1},
        "Item": {"read": 1, "select": 1},
        "Warehouse": {"read": 1, "select": 1},
        "Material Request": {"read": 1, "select": 1, "create": 1, "write": 1, "submit": 1, "cancel": 1},
        "Purchase Order": {"read": 1, "select": 1, "create": 1, "write": 1, "submit": 1, "cancel": 1},
        "Purchase Receipt": {"read": 1, "select": 1, "create": 1, "write": 1, "submit": 1, "cancel": 1},
        "Purchase Invoice": {"read": 1, "select": 1, "create": 1, "write": 1, "submit": 1, "cancel": 1},
        "Supplier Quotation": {"read": 1, "select": 1},
        "Quality Inspection": {"read": 1, "select": 1, "create": 1, "write": 1},
        "File": {"read": 1, "select": 1, "create": 1, "write": 1},
    },
    "Finance User": {
        "Company": {"read": 1, "select": 1},
        "Account": {"read": 1, "select": 1},
        "GL Entry": {"read": 1, "select": 1},
        "Payment Entry": {"read": 1, "select": 1, "create": 1, "write": 1},
        "Sales Invoice": {"read": 1, "select": 1},
        "Purchase Invoice": {"read": 1, "select": 1},
        "Journal Entry": {"read": 1, "select": 1},
    },
    "Finance Manager": {
        "Company": {"read": 1, "select": 1},
        "Account": {"read": 1, "select": 1},
        "GL Entry": {"read": 1, "select": 1},
        "Payment Entry": {"read": 1, "select": 1, "create": 1, "write": 1, "submit": 1},
        "Sales Invoice": {"read": 1, "select": 1},
        "Purchase Invoice": {"read": 1, "select": 1},
        "Journal Entry": {"read": 1, "select": 1, "create": 1, "write": 1, "submit": 1},
    },
    "Finance Admin": {
        "Company": {"read": 1, "select": 1},
        "Account": {"read": 1, "select": 1},
        "GL Entry": {"read": 1, "select": 1},
        "Payment Entry": {"read": 1, "select": 1, "create": 1, "write": 1, "submit": 1, "cancel": 1},
        "Sales Invoice": {"read": 1, "select": 1},
        "Purchase Invoice": {"read": 1, "select": 1},
        "Journal Entry": {"read": 1, "select": 1, "create": 1, "write": 1, "submit": 1, "cancel": 1},
    },
    "Accounting User": {
        "Company": {"read": 1, "select": 1},
        "Account": {"read": 1, "select": 1},
        "GL Entry": {"read": 1, "select": 1},
        "Journal Entry": {"read": 1, "select": 1, "create": 1, "write": 1},
        "Payment Entry": {"read": 1, "select": 1},
        "Sales Invoice": {"read": 1, "select": 1},
        "Purchase Invoice": {"read": 1, "select": 1},
    },
    "Accounting Manager": {
        "Company": {"read": 1, "select": 1},
        "Account": {"read": 1, "select": 1},
        "GL Entry": {"read": 1, "select": 1},
        "Journal Entry": {"read": 1, "select": 1, "create": 1, "write": 1, "submit": 1},
        "Payment Entry": {"read": 1, "select": 1},
        "Sales Invoice": {"read": 1, "select": 1},
        "Purchase Invoice": {"read": 1, "select": 1},
    },
    "Accounting Admin": {
        "Company": {"read": 1, "select": 1},
        "Account": {"read": 1, "select": 1},
        "GL Entry": {"read": 1, "select": 1},
        "Journal Entry": {"read": 1, "select": 1, "create": 1, "write": 1, "submit": 1, "cancel": 1},
        "Payment Entry": {"read": 1, "select": 1},
        "Sales Invoice": {"read": 1, "select": 1},
        "Purchase Invoice": {"read": 1, "select": 1},
    },
    "Logistics User": {
        "Company": {"read": 1, "select": 1},
        "Customer": {"read": 1, "select": 1},
        "Delivery Note": {"read": 1, "select": 1},
        "Delivery Note Item": {"read": 1, "select": 1},
        "File": {"read": 1, "select": 1, "create": 1, "write": 1},
    },
    "Logistics Manager": {
        "Company": {"read": 1, "select": 1},
        "Customer": {"read": 1, "select": 1},
        "Delivery Note": {"read": 1, "select": 1},
        "Delivery Note Item": {"read": 1, "select": 1},
        "File": {"read": 1, "select": 1, "create": 1, "write": 1},
    },
    "Logistics Admin": {
        "Company": {"read": 1, "select": 1},
        "Customer": {"read": 1, "select": 1},
        "Delivery Note": {"read": 1, "select": 1},
        "Delivery Note Item": {"read": 1, "select": 1},
        "File": {"read": 1, "select": 1, "create": 1, "write": 1},
    },
    "Driver": {
        "Company": {"read": 1, "select": 1},
        "Customer": {"read": 1, "select": 1},
        "Delivery Note": {"read": 1, "select": 1},
        "Delivery Note Item": {"read": 1, "select": 1},
        "File": {"read": 1, "select": 1, "create": 1, "write": 1},
    },
}

_PRIVILEGED_FINANCE_PERMISSIONS = {
    "Company": {"read": 1, "select": 1},
    "Account": {"read": 1, "select": 1},
    "GL Entry": {"read": 1, "select": 1},
    "Payment Entry": {"read": 1, "select": 1, "create": 1, "write": 1, "submit": 1, "cancel": 1},
    "Sales Invoice": {"read": 1, "select": 1},
    "Purchase Invoice": {"read": 1, "select": 1},
    "Journal Entry": {"read": 1, "select": 1, "create": 1, "write": 1, "submit": 1, "cancel": 1},
}

_PRIVILEGED_OPERATION_PERMISSIONS = {
    "Address": {"read": 1, "select": 1},
    "Employee Checkin": {"read": 1, "select": 1, "create": 1, "write": 1, "delete": 1, "report": 1},
    "File": {"read": 1, "select": 1, "create": 1, "write": 1, "delete": 1},
    "Sales Visit": {"read": 1, "select": 1, "create": 1, "write": 1, "delete": 1, "report": 1},
    "NOO Request": {"read": 1, "select": 1, "create": 1, "write": 1, "delete": 1, "report": 1},
    "Promo Request": {"read": 1, "select": 1, "create": 1, "write": 1, "delete": 1, "report": 1},
    "Promo Request Item": {"read": 1, "select": 1, "create": 1, "write": 1, "delete": 1},
    "SPG Assignment": {"read": 1, "select": 1, "create": 1, "write": 1, "delete": 1, "submit": 1, "report": 1},
    "SPG Assignment Item": {"read": 1, "select": 1, "create": 1, "write": 1, "delete": 1},
    "Store Target By SPG": {"read": 1, "select": 1, "create": 1, "write": 1, "delete": 1, "submit": 1, "report": 1},
    "Store Target Item By SPG": {"read": 1, "select": 1, "create": 1, "write": 1, "delete": 1},
    "SPG Visit": {"read": 1, "select": 1, "create": 1, "write": 1, "delete": 1, "report": 1},
    "SPG Daily Activity": {"read": 1, "select": 1, "create": 1, "write": 1, "delete": 1, "report": 1},
    "SPG Daily Activity Photo": {"read": 1, "select": 1, "create": 1, "write": 1, "delete": 1},
    "SPG Daily Report": {"read": 1, "select": 1, "create": 1, "write": 1, "delete": 1, "report": 1},
    "SPG Daily Report Item": {"read": 1, "select": 1, "create": 1, "write": 1, "delete": 1},
}

for _role in ("Developer", "System Manager", "Administrator", "Company Administrator", "Director"):
    MOBILE_ROLE_DOCTYPE_PERMISSIONS.setdefault(_role, {}).update(
        _PRIVILEGED_FINANCE_PERMISSIONS
    )
    MOBILE_ROLE_DOCTYPE_PERMISSIONS.setdefault(_role, {}).update(
        _PRIVILEGED_OPERATION_PERMISSIONS
    )

MOBILE_REPORT_ROLES = {
    "Sales Analytics": ["Sales", "Sales User", "Sales Manager", "Sales Admin", "Admin Sales"],
    "Sales Order Analysis": ["Sales", "Sales User", "Sales Manager", "Sales Admin", "Admin Sales"],
    "Item-wise Sales Register": ["Sales", "Sales User", "Sales Manager", "Sales Admin", "Admin Sales"],
    "Accounts Receivable": ["Sales Manager", "Sales Admin", "Admin Sales", "Collection User", "Collection Manager", "Collection Admin"],
    "Purchase Analytics": ["Purchase User", "Purchase Manager", "Purchase Admin", "Buying User", "Buying Manager"],
    "Purchase Order Analysis": ["Purchase User", "Purchase Manager", "Purchase Admin", "Buying User", "Buying Manager"],
    "Supplier Quotation Comparison": ["Purchase User", "Purchase Manager", "Purchase Admin", "Buying User", "Buying Manager"],
    "Accounts Payable": ["Purchase Manager", "Purchase Admin", "Finance User", "Finance Manager", "Finance Admin", "Developer", "System Manager", "Administrator"],
    "General Ledger": ["Finance User", "Finance Manager", "Finance Admin", "Accounting User", "Accounting Manager", "Accounting Admin", "Developer", "System Manager", "Administrator", "Company Administrator", "Director"],
    "Profit and Loss Statement": ["Finance Manager", "Finance Admin", "Accounting User", "Accounting Manager", "Accounting Admin", "Developer", "System Manager", "Administrator", "Company Administrator", "Director"],
    "Balance Sheet": ["Finance Manager", "Finance Admin", "Accounting User", "Accounting Manager", "Accounting Admin", "Developer", "System Manager", "Administrator", "Company Administrator", "Director"],
    "Cash Flow": ["Finance User", "Finance Manager", "Finance Admin", "Accounting Manager", "Accounting Admin", "Developer", "System Manager", "Administrator", "Company Administrator", "Director"],
}


def setup_mobile_permissions():
    if not frappe.db.exists("DocType", "Custom DocPerm"):
        return

    for role, doctypes in MOBILE_ROLE_DOCTYPE_PERMISSIONS.items():
        if not frappe.db.exists("Role", role):
            continue
        for doctype, permissions in doctypes.items():
            _ensure_custom_docperm(doctype, role, permissions)

    for report_name, roles in MOBILE_REPORT_ROLES.items():
        _ensure_report_roles(report_name, roles)

    frappe.clear_cache()
    frappe.db.commit()


def _ensure_custom_docperm(doctype, role, permissions):
    if not frappe.db.exists("DocType", doctype):
        return

    filters = {"parent": doctype, "role": role, "permlevel": 0}
    name = frappe.db.exists("Custom DocPerm", filters)
    doc = frappe.get_doc("Custom DocPerm", name) if name else frappe.new_doc("Custom DocPerm")
    doc.parent = doctype
    doc.parenttype = "DocType"
    doc.parentfield = "permissions"
    doc.role = role
    doc.permlevel = 0

    for field in (
        "read",
        "select",
        "create",
        "write",
        "submit",
        "cancel",
        "amend",
        "delete",
        "report",
        "export",
        "print",
        "email",
        "share",
    ):
        if doc.meta.has_field(field):
            doc.set(field, int(permissions.get(field, 0)))

    if name:
        doc.save(ignore_permissions=True)
    else:
        doc.insert(ignore_permissions=True)


def _ensure_report_roles(report_name, roles):
    if not frappe.db.exists("Report", report_name):
        return
    report = frappe.get_doc("Report", report_name)
    if not report.meta.has_field("roles"):
        return

    existing = {
        row.role
        for row in frappe.get_all(
            "Has Role",
            filters={
                "parent": report_name,
                "parenttype": "Report",
                "parentfield": "roles",
            },
            fields=["role"],
        )
    }
    for role in roles:
        if not frappe.db.exists("Role", role) or role in existing:
            continue
        doc = frappe.new_doc("Has Role")
        doc.parent = report_name
        doc.parenttype = "Report"
        doc.parentfield = "roles"
        doc.role = role
        doc.insert(ignore_permissions=True)
        existing.add(role)


def setup_mobile_settings():
    if not frappe.db.exists("DocType", "TMSX Mobile Settings"):
        return

    settings = frappe.get_single("TMSX Mobile Settings")
    settings.enabled = 1
    settings.default_modules = frappe.as_json(["dashboard"])
    settings.use_employee_company_scope = 1
    settings.allow_all_companies_for_system_manager = 1
    if settings.meta.has_field("features_initialized") and not settings.features_initialized:
        for fieldname in (
            "enable_sales",
            "enable_spg",
            "enable_collection",
            "enable_purchase",
            "enable_warehouse",
            "enable_quality_control",
            "enable_logistics",
            "enable_approvals",
        ):
            if settings.meta.has_field(fieldname):
                settings.set(fieldname, 1)
        settings.features_initialized = 1

    existing_rows = {row.role: row for row in settings.role_modules or []}
    for role, modules in DEFAULT_ROLE_MODULES.items():
        if not frappe.db.exists("Role", role):
            continue
        if role in existing_rows:
            existing_rows[role].modules = frappe.as_json(modules)
            continue
        settings.append(
            "role_modules",
            {
                "role": role,
                "modules": frappe.as_json(modules),
            },
        )

    settings.save(ignore_permissions=True)
    frappe.db.commit()


def setup_mobile_workspace():
    if not frappe.db.exists("DocType", "Workspace"):
        return

    workspace, is_new = _get_or_create_workspace()
    workspace.title = "TMSX App"
    workspace.label = "TMSX App"
    workspace.module = "TMSX Mobile"
    workspace.parent_page = ""
    workspace.public = 1
    workspace.is_hidden = 0
    workspace.icon = "leaf"
    if workspace.meta.has_field("logo"):
        workspace.logo = ""
    if workspace.meta.has_field("image"):
        workspace.image = ""
    workspace.indicator_color = "green"
    workspace.sequence_id = 999

    _reset_child_table(workspace, "shortcuts")
    _reset_child_table(workspace, "links")

    shortcut_labels = []
    for shortcut in WORKSPACE_SHORTCUTS:
        if _append_shortcut(workspace, shortcut):
            shortcut_labels.append(shortcut["label"])

    card_labels = []
    for group in WORKSPACE_LINK_GROUPS:
        if _append_link_group(workspace, group):
            card_labels.append(group["label"])

    workspace.content = frappe.as_json(
        _workspace_content(shortcut_labels, card_labels)
    )

    if is_new:
        workspace.insert(ignore_permissions=True)
    else:
        workspace.save(ignore_permissions=True)
    try:
        _setup_desktop_icon()
        _setup_shared_sidebar()
    except Exception:
        frappe.log_error(title="TMSX App icon and sidebar setup")
    frappe.db.commit()


def _setup_desktop_icon():
    """Use one green leaf icon on the desk, the same style as Frappe HR."""
    if not frappe.db.exists("DocType", "Desktop Icon"):
        return

    names = set(
        frappe.get_all(
            "Desktop Icon",
            or_filters=[
                ["label", "in", ["TMSX App", "TMSX Mobile"]],
                ["link_to", "in", ["TMSX App", "TMSX Mobile"]],
            ],
            pluck="name",
        )
    )
    if not names:
        icon = frappe.new_doc("Desktop Icon")
        icon.label = "TMSX App"
        if icon.meta.has_field("link_type"):
            icon.link_type = "Workspace"
        if icon.meta.has_field("link_to"):
            icon.link_to = "TMSX App"
        _apply_leaf_icon(icon)
        icon.insert(ignore_permissions=True)
        return

    for name in names:
        icon = frappe.get_doc("Desktop Icon", name)
        icon.label = "TMSX App"
        _apply_leaf_icon(icon)
        icon.save(ignore_permissions=True)


def _apply_leaf_icon(icon):
    if icon.meta.has_field("icon"):
        icon.icon = "leaf"
    if icon.meta.has_field("icon_type"):
        icon.icon_type = "Icon"
    if icon.meta.has_field("color"):
        icon.color = "Green"
    for fieldname in ("logo", "logo_url", "image"):
        if icon.meta.has_field(fieldname):
            icon.set(fieldname, "")


def _setup_shared_sidebar():
    """Keep the workspace page and the settings page on the same left menu."""
    if not frappe.db.exists("DocType", "Workspace Sidebar"):
        return

    items = [
        shortcut
        for shortcut in WORKSPACE_SHORTCUTS
        if _link_target_exists(shortcut["type"], shortcut["link_to"])
    ]
    names = set(
        frappe.get_all(
            "Workspace Sidebar",
            or_filters=[
                ["name", "in", ["TMSX App", "TMSX Mobile"]],
                ["title", "in", ["TMSX App", "TMSX Mobile"]],
            ],
            pluck="name",
        )
    )
    if frappe.get_meta("Workspace Sidebar").has_field("module"):
        names.update(
            frappe.get_all(
                "Workspace Sidebar",
                filters={"module": "TMSX Mobile"},
                pluck="name",
            )
        )

    if not names:
        sidebar = frappe.new_doc("Workspace Sidebar")
        sidebar.title = "TMSX App"
        _fill_sidebar(sidebar, items)
        sidebar.insert(ignore_permissions=True)
        return

    for name in names:
        sidebar = frappe.get_doc("Workspace Sidebar", name)
        if sidebar.meta.has_field("title"):
            sidebar.title = "TMSX App"
        _fill_sidebar(sidebar, items)
        sidebar.save(ignore_permissions=True)


def _fill_sidebar(sidebar, items):
    if sidebar.meta.has_field("header_icon"):
        sidebar.header_icon = "leaf"
    if sidebar.meta.has_field("module") and not sidebar.module:
        sidebar.module = "TMSX Mobile"
    if sidebar.meta.has_field("app") and not sidebar.app:
        sidebar.app = "tmsx_mobile"
    child_field = "items" if sidebar.meta.has_field("items") else ""
    if not child_field:
        return
    sidebar.set(child_field, [])
    child_doctype = sidebar.meta.get_field(child_field).options
    child_meta = frappe.get_meta(child_doctype) if child_doctype else None
    for shortcut in items:
        row = {"label": shortcut["label"]}
        if child_meta and child_meta.has_field("type"):
            row["type"] = "Link"
        if child_meta and child_meta.has_field("link_type"):
            row["link_type"] = shortcut["type"]
        if child_meta and child_meta.has_field("link_to"):
            row["link_to"] = shortcut["link_to"]
        if child_meta and child_meta.has_field("icon"):
            row["icon"] = shortcut.get("icon") or "leaf"
        sidebar.append(child_field, row)


def _get_or_create_workspace():
    for name in ("TMSX App", "TMSX Mobile"):
        if frappe.db.exists("Workspace", name):
            return frappe.get_doc("Workspace", name), False
    workspace = frappe.new_doc("Workspace")
    workspace.name = "TMSX App"
    workspace.label = "TMSX App"
    return workspace, True


def _reset_child_table(doc, fieldname):
    if doc.meta.has_field(fieldname):
        doc.set(fieldname, [])


def _append_if_table_exists(doc, fieldname, row):
    if doc.meta.has_field(fieldname):
        doc.append(fieldname, row)


def _append_shortcut(workspace, shortcut):
    if not workspace.meta.has_field("shortcuts"):
        return False
    if not _link_target_exists(shortcut["type"], shortcut["link_to"]):
        return False
    row = {
        "label": shortcut["label"],
        "type": shortcut["type"],
        "link_to": shortcut["link_to"],
        "color": shortcut.get("color", "Grey"),
        "doc_view": shortcut.get("doc_view", "List"),
        "stats_filter": shortcut.get("stats_filter", ""),
        "format": shortcut.get("format", ""),
    }
    if shortcut.get("icon") and frappe.get_meta("Workspace Shortcut").has_field("icon"):
        row["icon"] = shortcut["icon"]
    workspace.append("shortcuts", row)
    return True


def _append_link_group(workspace, group):
    if not workspace.meta.has_field("links"):
        return False

    valid_links = [
        link
        for link in group["links"]
        if _link_target_exists(link[1], link[2])
    ]
    if not valid_links:
        return False

    workspace.append(
        "links",
        {
            "type": "Card Break",
            "label": group["label"],
            "icon": group.get("icon", ""),
            "hidden": 0,
            "link_count": len(valid_links),
        },
    )
    for label, link_type, link_to in valid_links:
        workspace.append(
            "links",
            {
                "type": "Link",
                "label": label,
                "link_type": link_type,
                "link_to": link_to,
                "hidden": 0,
                "onboard": 0,
                "is_query_report": 1 if link_type == "Report" else 0,
            },
        )
    return True


def _link_target_exists(link_type, link_to):
    if link_type == "DocType":
        if not frappe.db.exists("DocType", link_to):
            return False
        return not bool(frappe.db.get_value("DocType", link_to, "istable"))
    if link_type == "Report":
        return frappe.db.exists("Report", link_to)
    if link_type == "Page":
        return frappe.db.exists("Page", link_to)
    return True


def _workspace_content(shortcut_labels, card_labels):
    content = [
        {
            "id": "tmsx_mobile_header",
            "type": "header",
            "data": {"text": "TMSX App", "col": 12},
        },
        {
            "id": "tmsx_mobile_spacer_1",
            "type": "spacer",
            "data": {"col": 12},
        },
        {
            "id": "tmsx_mobile_shortcut_header",
            "type": "header",
            "data": {"text": "Quick Setup", "col": 12},
        },
    ]

    for index, label in enumerate(shortcut_labels):
        content.append(
            {
                "id": f"tmsx_mobile_shortcut_{index}",
                "type": "shortcut",
                "data": {"shortcut_name": label, "col": 3},
            }
        )

    content.extend(
        [
            {
                "id": "tmsx_mobile_spacer_2",
                "type": "spacer",
                "data": {"col": 12},
            },
            {
                "id": "tmsx_mobile_card_header",
                "type": "header",
                "data": {"text": "Mobile ERP Workspace", "col": 12},
            },
        ]
    )

    for index, label in enumerate(card_labels):
        content.append(
            {
                "id": f"tmsx_mobile_card_{index}",
                "type": "card",
                "data": {"card_name": label, "col": 4},
            }
        )
    return content
