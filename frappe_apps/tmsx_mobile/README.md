# TMSX Mobile

Frappe backend package untuk aplikasi Flutter TMSX Hub. App ini dipasang ke
setiap site ERPNext yang ingin dipakai dari mobile.

> Catatan multi-site: install dan migrate harus dijalankan per site. Setting,
> role, permission, dan data master tetap mengikuti site ERPNext aktif.

## Prasyarat

- Frappe Bench dengan Frappe/ERPNext v15 atau v16.
  Package ini mendeklarasikan dependency `frappe >=15.0.0` dan
  `erpnext >=15.0.0`, jadi tidak dikunci hanya untuk v15.
- Akses terminal ke server bench.
- App folder ini tersedia di server:
  `frappe_apps/tmsx_mobile`
- User bench punya akses menjalankan `bench`.

## Coba di ERP local dari GitHub

Repo Flutter dan app Frappe ada di satu GitHub:
`https://github.com/tmsx-system/tsmx_app.git`

`bench get-app` membaca folder yang berisi `hooks.py`. Folder itu ada di
`frappe_apps/tmsx_mobile`, jadi clone dulu, lalu arahkan bench ke folder itu.

Ganti `site.local` dengan nama site di bench lokal. Di desk yang sedang
berjalan di `127.0.0.1:8001`, nama site biasanya terlihat di
`sites/currentsite.txt` atau `bench --site all list-apps`.

```bash
cd ~/frappe-bench
git clone https://github.com/tmsx-system/tsmx_app.git apps/tsmx_app
bench get-app apps/tsmx_app/frappe_apps/tmsx_mobile
bench --site site.local install-app tmsx_mobile
bench --site site.local migrate
bench --site site.local clear-cache
bench restart
```

Setelah login desk, buka workspace **TMSX App**. Pengaturan on/off ada di
**TMSX Mobile Settings**, bagian **Fitur TMSX App**.

Production memakai perintah yang sama, dengan path bench dan nama site production.
Jangan install ke production sebelum site lokal sudah migrate tanpa error.

## Install dari folder lokal

Jalankan dari server ERPNext/Frappe:

```bash
cd /path/to/frappe-bench
bench get-app /path/to/tmsx_app/frappe_apps/tmsx_mobile
bench --site nama-site install-app tmsx_mobile
bench --site nama-site migrate
bench --site nama-site clear-cache
bench --site nama-site clear-website-cache
bench restart
```

Contoh:

```bash
cd ~/frappe-bench
bench get-app /home/frappe/tmsx_app/frappe_apps/tmsx_mobile
bench --site jakarta.willshine.id install-app tmsx_mobile
bench --site jakarta.willshine.id migrate
bench --site jakarta.willshine.id clear-cache
bench --site jakarta.willshine.id clear-website-cache
bench restart
```

Kalau app sudah berada di folder `apps/tmsx_mobile`, cukup install ke site:

```bash
cd /path/to/frappe-bench
bench --site nama-site install-app tmsx_mobile
bench --site nama-site migrate
bench --site nama-site clear-cache
bench restart
```

## Update Site Yang Sudah Terpasang

Jika app sudah pernah dipasang dan ada perubahan DocType/permission/setup:

```bash
cd /path/to/frappe-bench
bench --site nama-site migrate
bench --site nama-site execute tmsx_mobile.setup.after_install
bench --site nama-site clear-cache
bench --site nama-site clear-website-cache  
bench restart
```

`after_install` aman dijalankan ulang karena setup dibuat idempotent:
role/permission/custom field yang sudah ada akan diperbarui, bukan diduplikasi.

## Validasi Setelah Install

Pastikan app terpasang:

```bash
bench --site nama-site list-apps
```

Pastikan setup bisa dijalankan tanpa error:

```bash
bench --site nama-site execute tmsx_mobile.setup.after_install
```

Lalu cek di Desk ERPNext:

- DocType `TMSX Mobile Settings` ada.
- DocType `NOO Request` ada.
- DocType `Promo Request` dan `Promo Request Item` ada.
- DocType `Sales Visit` punya field `Employee Checkin IN` dan
  `Employee Checkin OUT`.
- DocType SPG ada: `SPG Assignment`, `Store Target By SPG`, `SPG Visit`,
  `SPG Daily Activity`, dan `SPG Daily Report`.
- Field custom `Sales Order.noted` ada.

## Setup Wajib Di ERPNext Setelah Install

1. Buka `TMSX Mobile Settings`.
2. Di bagian **Fitur TMSX App**, nyalakan atau matikan Sales, SPG, Collection, Purchase, Warehouse, Quality Control, Logistics, dan To-do.
3. Atur `TMSX Mobile Role Module` untuk menentukan menu mobile per role.
4. Buka Role Permission Manager, pastikan role yang dipakai user punya akses
   ke DocType yang diperlukan.
5. Untuk user Sales/SPG/Driver, isi relasi `Employee.user_id` dengan email
   login user.
6. Untuk SPG, submit `SPG Assignment` dengan Sales Person, customer, dan employee.
   Submit `Store Target By SPG` agar Item Group di Daily Report terkunci.
7. Untuk item yang boleh dijual, centang `Allow Sales` / `is_sales_item` di
   master Item.
8. Jika fitur lokasi dipakai, isi latitude/longitude/radius pada Customer atau
   Address sesuai field yang dibuat setup.

## Permission Minimum Per Fitur

Permission tetap dikendalikan dari ERPNext Role Permission Manager.

Sales / Sales User:

- `Sales Order`, `Sales Invoice`, `Delivery Note`
- `Customer`, `Customer Group`, `Item`, `Item Price`, `UOM`
- `Sales Person`, `Address`, `File`
- `Sales Visit`, `Employee Checkin`
- `NOO Request`
- `Promo Request`, `Promo Request Item`

SPG:

- `SPG Assignment`, `Store Target By SPG`
- `SPG Visit`
- `SPG Daily Activity`, `SPG Daily Activity Photo`
- `SPG Daily Report`, `SPG Daily Report Item`
- `Customer`, `Employee`, `Item`, `UOM`, `File`, `Employee Checkin`

Role admin/developer:

- Tambahkan role `System Manager`, `Developer`, atau role admin internal.
- Jalankan ulang:

```bash
bench --site nama-site execute tmsx_mobile.setup.after_install
bench --site nama-site clear-cache
```

## Main API

```text
/api/method/tmsx_mobile.api.auth.get_mobile_boot
```

Flutter app memakai endpoint ini setelah login untuk membaca user aktif, roles,
default company, allowed companies, warehouse scope, dan menu mobile aktif.

Jika app ini belum dipasang pada suatu site, Flutter app masih bisa fallback ke
API standar ERPNext, tetapi menu custom seperti NOO, Promo, Visit, dan SPG tidak
akan lengkap.

## Mobile Boot Contract

`get_mobile_boot` minimal mengembalikan bentuk seperti ini:

```json
{
  "app": {
    "name": "TMSX Hub",
    "tagline": "Mobile ERP"
  },
  "role": "Sales",
  "roles": ["Sales User"],
  "default_company": "Company A",
  "companies": ["Company A"],
  "warehouses": ["Stores - A"],
  "modules": ["dashboard", "sales"],
  "menus": [
    {
      "module": "dashboard",
      "label": "Beranda",
      "icon": "dashboard",
      "order": 10
    },
    {
      "module": "sales",
      "label": "Sales",
      "icon": "point_of_sale",
      "order": 20
    }
  ]
}
```

## Installed Configuration

DocType yang dibawa atau disiapkan app:

- `TMSX Mobile Settings`
- `TMSX Mobile Role Module`
- `Sales Visit`
- `Sales Visit Competitor`
- `Sales Visit Potential Order`
- `NOO Request`
- `Promo Request`
- `Promo Request Item`
- `SPG Assignment`
- `SPG Assignment Item`
- `Store Target By SPG`
- `Store Target Item By SPG`
- `SPG Visit`
- `SPG Daily Activity`
- `SPG Daily Activity Photo`
- `SPG Daily Report`
- `SPG Daily Report Item`
- `Delivery Activity Log`

Custom field yang dibuat setup:

- `Sales Order.noted`
- Field lokasi/radius pada `Customer` dan `Address` untuk validasi kunjungan.

Hook app:

- `before_install = tmsx_mobile.setup.setup_mobile_roles`
- `after_install = tmsx_mobile.setup.after_install`
- `after_migrate = tmsx_mobile.setup.after_install`

Artinya setiap `bench migrate` juga menjalankan sinkronisasi setup mobile.

## Troubleshooting

Jika DocType custom tidak muncul:

```bash
bench --site nama-site migrate
bench --site nama-site execute tmsx_mobile.setup.after_install
bench --site nama-site clear-cache
bench restart
```

Jika mobile mendapat error permission:

- Pastikan role user benar di User / Role Profile.
- Pastikan role tersebut punya `Read` dan `Select` untuk DocType yang dibaca.
- Pastikan punya `Create` dan `Write` untuk halaman create/edit.
- Jalankan ulang setup dan clear cache:

```bash
bench --site nama-site execute tmsx_mobile.setup.after_install
bench --site nama-site clear-cache
```

Jika user SPG tidak melihat customer schedule:

- Pastikan `Employee.user_id` sama dengan email login user.
- Pastikan `SPG Assignment` sudah di-submit dan employee itu ada di baris assignment.

Jika item tidak muncul di search Sales Order/SPG:

- Pastikan Item aktif.
- Pastikan field `is_sales_item` / `Allow Sales` aktif.
- Pastikan user punya `Read` dan `Select` ke `Item` dan `UOM`.
