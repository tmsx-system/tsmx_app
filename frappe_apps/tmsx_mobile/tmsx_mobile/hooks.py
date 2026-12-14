app_name = "tmsx_mobile"
app_title = "TMSX App"
app_publisher = "TMSX"
app_description = "Mobile backend bridge for the TMSX ERP Flutter app"
app_email = "admin@example.com"
app_license = "MIT"

required_apps = ["frappe", "erpnext"]

before_install = "tmsx_mobile.setup.setup_mobile_roles"
after_install = "tmsx_mobile.setup.after_install"
after_migrate = "tmsx_mobile.setup.after_install"

doc_events = {
    "ToDo": {
        "after_insert": "tmsx_mobile.api.push.notify_todo_assignment",
    }
}

fixtures = [
    {
        "dt": "DocType",
        "filters": [
            [
                "name",
                "in",
                [
                    "TMSX Mobile Settings",
                    "TMSX Mobile Role Module",
                    "Sales Visit",
                    "Sales Visit Competitor",
                    "Sales Visit Potential Order",
                    "SPG Assignment",
                    "SPG Assignment Item",
                    "Store Target By SPG",
                    "Store Target Item By SPG",
                ],
            ]
        ],
    }
]
