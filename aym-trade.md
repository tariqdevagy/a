📦 AYM Trade — Full PRD (Execution-Ready)
📁 00. Product Definition
🎯 What are we building?
نظام إدارة + POS سريع جدًا يخدم:

تجارة الخردة

التوريدات

السوبر ماركت

🎯 Core Success Metrics
فتح شاشة POS < 1 ثانية

إتمام عملية بيع < 10 ثواني

إضافة مخزون < 15 ثانية

لا يوجد أخطاء حسابية في المخزون أو الأموال

🧠 Design Principles
Speed فوق كل شيء (خصوصًا POS)

أقل عدد خطوات

كل شيء مرتبط (No isolated modules)

Fail-safe (مفيش عمليات تكسر البيانات)

📁 01. Global System Rules
ثابتة لا تتغير:
Costing Method = Average Cost

❌ لا مخزون سالب

❌ لا بيع بدون مخزون

✔ كل عملية مربوطة بـ:

User

Treasury Account

Timestamp

System-wide behaviors:
Auto Save دائم

Soft Delete فقط (Archive)

Audit Log لكل تغيير

كل Select = Searchable

📁 02. Data Model (Conceptual)
Entities:
Product

Category

Unit

Inventory Movement

Sale

Purchase (Optional Layer)

Expense

Party (Customer / Supplier)

Treasury Account

User

Role

Attachment

Audit Log

📁 03. Products Module
🎯 Purpose
تعريف الصنف فقط—بدون أي عمليات

Fields:
Basic:
Name (Required)

Category (Dynamic)

Active / Archived

Pricing:
Retail Price

Wholesale Price

Special Price (Optional)

Selling Rules:
Can Sell Retail? (Boolean)

Can Sell Wholesale? (Boolean)

Units:
Base Unit (Required)

Additional Units (Optional)

Conversion Ratio (Optional)

Allow Unit Conversion? (Boolean)

Attributes:
Is Weighted? (Boolean)

Has Expiry? (Boolean)

Barcode:
Multiple Barcodes allowed

Behavior:
No stock stored here

Price editable only by Admin

كل تعديل يتسجل في Audit Log

📁 04. Inventory Engine
🎯 Single Source of Truth
المخزون لا يُخزن—يُحسب

Inventory Movement Types:
Stock In

Sale Out

Adjustment

Stock In (Critical Screen)
Required Fields:
Product

Quantity

Purchase Price

Treasury Account

Optional:
Supplier

Attachment

Notes

System Logic:
Update Average Cost:

New Avg = (Old Qty * Old Cost + New Qty * New Cost) / Total Qty
Adjustment:
Counted Quantity

System Quantity

Difference auto-calculated

📁 05. POS Module (CRITICAL)
🎯 Must be extremely fast and simple
UI Layout (Mandatory)
Top:
Search bar (Live)

بيع بالباركود أو الاسم

Left:
Categories (quick filter)

Center:
Product grid (fast add)

Right:
Invoice panel

Add Product Flow:
Scan barcode OR type name

Instant results

Click → added to invoice

Pricing Logic:
Step 1:
User selects “Sale Type”:

Retail

Wholesale

Special (Admin only)

Step 2:
System auto-selects price

Permissions:
Role	Retail	Wholesale	Special
Cashier	✔	Optional	❌
Admin	✔	✔	✔
Invoice Features:
Change quantity

Remove item

Apply discount

Add extra charges

Party:
Optional customer selection

Quick add داخل نفس الشاشة

Payment:
Multi-method support

Default auto-selected

Performance Rules:
No loading spinners أثناء البحث

Local caching للأصناف

Keyboard-first usage

Printing:
On-demand

No blocking UI

📁 06. Parties Module
🎯 Minimal but useful
Fields:
Name (Required)

Phone

Tax ID (Optional)

National ID (Optional)

Behavior:
Optional usage everywhere

Quick create (inline)

📁 07. Expenses Module
Fields:
Category (Dynamic)

Amount

Treasury Account

Attachment

Notes

UX:
زر “صرف سريع” من أي مكان

📁 08. Treasury System
🎯 Flexible but controlled
Structure:
Type (Cash / Bank / Wallet / Custom)

Accounts under each type

Rules:
Unlimited accounts

Each transaction MUST link to one account

Default account exists

Transfers:
From Account → To Account

Logged as dual movement

📁 09. Reports
Must be simple and clear
Reports:
1. Daily Report
Total Sales

Expenses

Net Profit

Treasury Balances

2. Shift Report
Per shift summary

3. Profit:
Profit = Sales - Cost of Goods - Expenses
4. Inventory Snapshot
UX:
Date range picker

Export (PDF لاحقًا)

📁 10. Users & Permissions
🎯 Flexible without chaos
Model:
User can have:

Multiple roles
OR

Custom permissions

Key Controls:
Allowed Sale Types

Access to Reports

Access to Settings

Security:
Disable user = instant logout

📁 11. Attachments System
Unified system
Allowed on:
Inventory

Sales

Expenses

Types:
Image

PDF

UX:
Drag & Drop

Preview before upload

📁 12. Settings Module
STRICTLY SIMPLIFIED
Sections:
Company Info
Name

Address

Phone

POS Rules
Allowed sale types

Default payment method

Inventory Rules
Locked:

No negative stock

Average cost

Treasury
Manage accounts

Set default

Notifications (Telegram)
Daily report ✔

Critical alerts only ✔

Security:
Admin only

📁 13. Notifications
Rules:
No spam

Only:

Daily summary

Critical events

📁 14. Audit Logs
Immutable
Tracks:
Create

Update

Delete (Archive)

📁 15. UX / UI Standards (IMPORTANT)
RTL-first
Arabic only

Layout mirrored

Performance:
Instant feedback

No blocking actions

Forms:
أقل عدد حقول

Smart defaults

Buttons:
Primary واضح

Destructive يحتاج تأكيد

Tables:
Search

Filter

Pagination

Mobile:
Fully usable على 320px

POS usable على Tablet

PWA:
Installable

Offline-ready (POS cache)

🧠 Final Notes (Critical for Developers)
لا تبني features مش مطلوبة

السرعة أهم من “كمال الشكل”

POS لازم يشتغل حتى مع ضعف النت

أي قرار يزود خطوات المستخدم → ارفضه

✅ النتيجة
الـ PRD ده:

واضح لأي developer

مفيهوش غموض

يغطي كل use cases

يحقق Enterprise-grade بدون تعقيد



🧱 Database Design (Enterprise-Grade)
🧠 General Principles
Database: Relational (PostgreSQL/MySQL)

All tables use:

id (PK - UUID or BIGINT)

created_at

updated_at

created_by

Soft Delete:

archived_at (NULL = active)

📁 01. users
Column	Type	Notes
id	PK	
name	VARCHAR	
phone	VARCHAR	
password_hash	TEXT	
is_active	BOOLEAN	
created_at	TIMESTAMP	
updated_at	TIMESTAMP	
📁 02. roles
Column	Type
id	PK
name	VARCHAR
📁 03. user_roles
Column	Type
user_id	FK
role_id	FK
📁 04. permissions (optional granular)
Column	Type
id	PK
key	VARCHAR
📁 05. user_permissions
Column	Type
user_id	FK
permission_id	FK
📁 06. categories
Column	Type
id	PK
name	VARCHAR
parent_id	FK (self)
📁 07. products
Column	Type	Notes
id	PK	
name	VARCHAR	
category_id	FK	
is_weighted	BOOLEAN	
has_expiry	BOOLEAN	
can_sell_retail	BOOLEAN	
can_sell_wholesale	BOOLEAN	
retail_price	DECIMAL	
wholesale_price	DECIMAL	
special_price	DECIMAL NULL	
base_unit_id	FK	
allow_unit_conversion	BOOLEAN	
📁 08. units
Column	Type
id	PK
name	VARCHAR
📁 09. product_units
Column	Type
id	PK
product_id	FK
unit_id	FK
conversion_factor	DECIMAL
📁 10. product_barcodes
Column	Type
id	PK
product_id	FK
barcode	VARCHAR
📁 11. parties
Column	Type
id	PK
name	VARCHAR
phone	VARCHAR
tax_id	VARCHAR
national_id	VARCHAR
type	ENUM (customer, supplier, both)
📁 12. treasury_types
Column	Type
id	PK
name	VARCHAR
📁 13. treasury_accounts
Column	Type
id	PK
name	VARCHAR
type_id	FK
is_default	BOOLEAN
📁 14. inventory_movements
Column	Type	Notes
id	PK	
product_id	FK	
type	ENUM (in, out, adjustment)	
quantity	DECIMAL	
unit_cost	DECIMAL	only for IN
total_cost	DECIMAL	
reference_type	VARCHAR	(sale, purchase, manual)
reference_id	BIGINT	
treasury_account_id	FK	
party_id	FK NULL	
created_at	TIMESTAMP	
📁 15. inventory_balances (cached table)
Column	Type
product_id	PK
quantity	DECIMAL
avg_cost	DECIMAL
📁 16. sales
Column	Type
id	PK
party_id	FK NULL
sale_type	ENUM (retail, wholesale, special)
total	DECIMAL
discount	DECIMAL
extra_charges	DECIMAL
net_total	DECIMAL
treasury_account_id	FK
created_by	FK
created_at	TIMESTAMP
📁 17. sale_items
Column	Type
id	PK
sale_id	FK
product_id	FK
quantity	DECIMAL
price	DECIMAL
total	DECIMAL
📁 18. expenses
Column	Type
id	PK
category_id	FK
amount	DECIMAL
treasury_account_id	FK
notes	TEXT
📁 19. expense_categories
Column	Type
id	PK
name	VARCHAR
📁 20. attachments
Column	Type
id	PK
file_url	TEXT
file_type	VARCHAR
related_type	VARCHAR
related_id	BIGINT
📁 21. audit_logs
Column	Type
id	PK
user_id	FK
action	VARCHAR
entity_type	VARCHAR
entity_id	BIGINT
old_data	JSON
new_data	JSON
created_at	TIMESTAMP
📁 22. settings
Column	Type
key	PK
value	JSON
📁 23. shifts
Column	Type
id	PK
user_id	FK
opened_at	TIMESTAMP
closed_at	TIMESTAMP
📁 24. shift_reports
Column	Type
id	PK
shift_id	FK
total_sales	DECIMAL
total_expenses	DECIMAL
net	DECIMAL
⚡ Indexing Strategy
products(name)

product_barcodes(barcode)

inventory_movements(product_id, created_at)

sales(created_at)

treasury_accounts(type_id)

🔗 Relationships Summary
Product → Category

Product → Units

Product → Inventory

Sale → Sale Items → Product

Sale → Treasury

Expense → Treasury

Inventory → Treasury

🧠 Critical Notes
1. Performance
Use inventory_balances كـ cache

Recalculate async عند الحاجة

2. POS Speed
Cache products locally

Search index on name + barcode

3. Safety
كل العمليات داخل Transactions

4. Money Integrity
لا عملية بدون خزنة


🌐 API Design (Endpoints Specification)
🧠 General API Rules
Base URL:
/api/v1
Standards:
JSON only

Auth via Bearer Token (JWT)

كل request لازم يحتوي:

user_id (from token)

role permissions check

كل العمليات داخل Transaction

🔐 01. Auth APIs
Login
POST /auth/login
Body:
{
  "phone": "",
  "password": ""
}
Response:
{
  "token": "",
  "user": {}
}
Logout
POST /auth/logout
Get Profile
GET /auth/me
👤 02. Users
List Users
GET /users
Create User
POST /users
Update User
PUT /users/{id}
Disable User
PATCH /users/{id}/disable
🏷️ 03. Products
List Products (FAST SEARCH)
GET /products?search=&category=&barcode=
Create Product
POST /products
Update Product
PUT /products/{id}
Archive Product
DELETE /products/{id}
Get Product Details
GET /products/{id}
💰 04. Pricing (Internal Logic)
Update Prices (Admin only)
PATCH /products/{id}/pricing
📦 05. Inventory
Add Stock (IN)
POST /inventory/in
Body:
{
  "product_id": "",
  "quantity": 0,
  "unit_cost": 0,
  "treasury_account_id": "",
  "party_id": null,
  "attachment_id": null
}
Stock Adjustment
POST /inventory/adjust
Get Stock Report
GET /inventory/stock
Product Stock History
GET /inventory/history/{product_id}
🧾 06. POS (Sales Engine)
Create Sale (MAIN ENDPOINT)
POST /sales
Body:
{
  "party_id": null,
  "sale_type": "retail",
  "items": [
    {
      "product_id": "",
      "quantity": 0,
      "price": 0
    }
  ],
  "discount": 0,
  "extra_charges": 0,
  "treasury_account_id": ""
}
Get Sales
GET /sales?from=&to=&type=
Get Sale Details
GET /sales/{id}
Refund / Return (Future-ready)
POST /sales/{id}/refund
👥 07. Parties (Customers / Suppliers)
List Parties
GET /parties?search=&type=
Create Party
POST /parties
Update Party
PUT /parties/{id}
💸 08. Expenses
Add Expense
POST /expenses
Get Expenses
GET /expenses?from=&to=&category=
🏦 09. Treasury
List Accounts
GET /treasury/accounts
Create Account
POST /treasury/accounts
Transfer Money
POST /treasury/transfer
Body:
{
  "from_account_id": "",
  "to_account_id": "",
  "amount": 0
}
Treasury Balance
GET /treasury/balance
📊 10. Reports
Daily Report
GET /reports/daily?date=
Profit Report
GET /reports/profit?from=&to=
Inventory Report
GET /reports/inventory
Shift Report
GET /reports/shifts
⚙️ 11. Settings
Get Settings
GET /settings
Update Settings
PUT /settings
📎 12. Attachments
Upload File
POST /attachments/upload
Response:
{
  "file_id": "",
  "url": ""
}
Link Attachment
(used inside other modules)

🔔 13. Notifications
Get Notifications
GET /notifications
Mark as Read
PATCH /notifications/{id}/read
🧾 14. Audit Logs
Get Logs (Admin only)
GET /audit-logs?entity=&from=&to=
🧠 15. POS Optimization Endpoints
Quick Search (CRITICAL)
GET /pos/search?q=
Returns:
products only

optimized payload (minimal fields)

Quick Add Product (Inline POS)
POST /pos/products/quick-create
⚡ Performance Rules (IMPORTANT)
Backend MUST:
Cache products for POS

Index:

product name

barcode

Avoid heavy joins in POS endpoints

Use pagination everywhere

🔐 Permissions Layer
Each endpoint requires:

Role check OR

Permission key check

Example:

sales.create
products.update
settings.edit
🧠 Critical Design Notes
1. POS is isolated service logic
No heavy DB queries

Must be fastest endpoint

2. Inventory is event-driven
Every sale/purchase creates movement automatically

3. Treasury is mandatory everywhere
No transaction without account

4. Audit logging is automatic middleware
🚀 Final Output Guarantee
This API design ensures:

Clean separation of concerns

High performance POS

Full financial traceability

Enterprise-level auditability

Future scalability (multi-branch ready)

🚀 DevOps Architecture & Deployment Design (Production Grade)
🧠 01. System Architecture
🔷 Frontend
Next.js 16.2.4

Mode: Standalone build

Deployment: PM2 OR Node process

Features:

PWA

RTL-first UI

Mobile-first + POS optimization

🔷 Backend
NestJS (Fastify adapter)

Architecture:

Modular monolith (initial)

Event-driven internally (later microservices-ready)

🔷 Databases
PostgreSQL 16 (Primary DB)

Redis (Cache + Queue + Sessions)

🔷 Queue System
BullMQ

Uses Redis

Used for:

Notifications

Telegram reports

Background calculations

Audit batching

🧱 02. Deployment Model
🟢 Single Server (Recommended start)
Each instance contains:

Frontend (Next.js)

Backend (NestJS)

PostgreSQL DB (per tenant or shared DB with schema separation)

Redis shared or isolated

🟡 Multi-Instance Model
Each client/company:

/opt/aymtrade-{client}
Contains:

Independent DB

Independent PM2 process

Independent .env

Independent Redis namespace (optional)

⚙️ 03. Process Architecture
Frontend Process
next start OR standalone server.js
PM2 config:

1 instance (start)

auto restart

memory limit enforced

Backend Process
nestjs + fastify
PM2 config:

1-2 instances (CPU dependent)

stateless design

Worker Process (BullMQ)
node dist/worker.js
Responsibilities:

Telegram reports

notifications batching

heavy calculations

🔐 04. Environment Strategy
Rule:
❌ No secrets in code
✔ Everything in .env.production

Required Variables:
Core
DATABASE_URL=
REDIS_URL=
NODE_ENV=production
Security
AUTH_SECRET=
ENCRYPTION_KEY=
URLs
FRONTEND_URL=
BACKEND_URL=
Notifications
TELEGRAM_BOT_TOKEN=
🧠 05. Performance Strategy
Frontend Optimization
Next.js:

Standalone output

Image optimization ON

Static caching

ISR for reports pages

Backend Optimization
Fastify (not Express)

Disable unnecessary middlewares

Use DTO validation caching

Avoid heavy joins in hot paths (POS)

Database Optimization
Indexes on:

product.name

barcode

sales.created_at

inventory.product_id

Use:

materialized views (reports)

cached inventory table

Redis Usage
POS cache

Session storage

Queue system

Rate limiting

🔁 06. Queue System (BullMQ)
Queues:
1. notifications
Telegram messages

Daily reports

2. reports
Daily aggregation

profit calculations

3. inventory-sync
stock recalculation

Rule:
❌ No heavy task inside API request
✔ Everything async via queue

📊 07. Observability
Logging:
Winston structured logs

Log separation:

API logs

Error logs

POS logs

Financial logs

Metrics (optional upgrade):
request latency

POS performance time

DB query slow logs

Error Tracking:
Sentry ready

optional enable via env

🔐 08. Security Model
API Security:
JWT auth

Role-based access control (RBAC)

Permission-based fallback (fine-grained)

Data Protection:
Encryption at rest (sensitive fields)

Audit logs immutable

Soft delete only

POS Security:
No admin endpoints exposed

Cashier restricted by:

pricing rules

sale types

🚀 09. Deployment Strategy
Step 1: Build
Frontend:

npm run build
Backend:

nest build
Step 2: Start Processes
PM2 ecosystem:

frontend

backend

worker

Step 3: Health Checks
Required endpoints:

Frontend:

/api/health
Backend:

/health
Step 4: Reverse Proxy
CyberPanel / OpenLiteSpeed:

Proxy frontend port

Proxy backend API

Enable WebSockets

📦 10. CI/CD Strategy (Future-ready)
Flow:
Git push → build → deploy script → restart PM2 → health check
Optional:
GitHub Actions

auto deploy via SSH

zero-downtime restart (future)

🧠 11. Critical System Rules
POS Rule:
MUST NOT fail under load

MUST work offline-cache (partial PWA)

Inventory Rule:
Every stock change = event log

Money Rule:
Every transaction MUST be linked to treasury

Data Rule:
No hard delete

Everything is reversible (archived)

⚡ 12. Scalability Design
Phase 1:
Monolith (NestJS)

Single DB

Phase 2:
Queue-heavy architecture

Redis scaling

Phase 3:
Multi-tenant SaaS

DB per client

🧩 13. Dev Philosophy
POS = fastest possible path

Admin = structured & safe

Backend = stateless

DB = source of truth

Redis = speed layer only

🚀 FINAL RESULT
هذا الـ DevOps design يضمن:

✔ تشغيل فعلي على سيرفر production
✔ قابل للتوسع لعدة شركات
✔ أداء عالي في POS
✔ فصل واضح بين النظام والـ infra
✔ جاهز لفريق DevOps محترف بدون أي تخمين

🖥️ POS UI System Design (Screen-by-Screen)
Enterprise Retail / Wholesale / Inventory-Driven POS
🧠 Design Principles (IMPORTANT)
⚡ السرعة أهم من الشكل

📱 Mobile-first (320px → Desktop → TV screens)

🇸🇦 RTL-first (Arabic default)

⛔ Zero friction checkout (أقل عدد خطوات للبيع)

🔎 Search-first UX (barcode + live search)

🧊 No page reloads (SPA behavior)

🧠 كل شيء Keyboard + Touch friendly

🧭 POS System Structure
POS مكوّن من 5 طبقات رئيسية:

🛒 Sales Screen (Main POS)

🔍 Product Finder (Search Layer)

💳 Checkout & Payment

📦 Cart Management

📊 Shift / Daily Close

🖥️ 01. POS MAIN SCREEN (Core Screen)
🎯 الهدف:
تنفيذ البيع بالكامل في أقل من 10 ثواني

🧱 Layout
┌────────────────────────────────────────────┐
│ 🔎 Search Bar + Barcode Scanner            │
├───────────────┬────────────────────────────┤
│ 📂 Categories  │ 🛒 Cart (Live)            │
│               │                            │
│ - خردة         │  Product × Qty × Price   │
│ - أخشاب        │  Discount                │
│ - سيارات       │  Total                  │
│               │                            │
├───────────────┴────────────────────────────┤
│ 💳 Payment Bar (Cash / Bank / Wallet)     │
└────────────────────────────────────────────┘
🔎 Search Bar (Critical Component)
Barcode scan input (auto focus)

Live search (debounced 150ms)

Supports:

product name

barcode

category shortcut

⚡ Quick Actions
⭐ Add to favorites

🔁 Repeat last sale

🧾 Hold cart

🗑 Clear cart

📦 Open stock view (admin only)

🧺 02. CART SYSTEM
📌 Each Item Row:
Field	UI
Product Name	bold
Quantity	stepper (+ / -)
Price	editable (role-based)
Total	auto
Delete	icon
🧠 Smart Behaviors:
Auto group same product

Auto calculate average cost profit hint (admin only)

Prevent negative stock instantly

Warn before low stock checkout

🧾 03. PRODUCT QUICK VIEW PANEL
📦 When clicking product:
Name
Category
Stock available
Average cost (admin only)
Retail / Wholesale / Special price
🔒 Role-based pricing:
Role	Allowed Prices
Cashier	Retail only
Supervisor	Retail + Wholesale
Admin	All + special
💳 04. PAYMENT SCREEN (Checkout Overlay)
💰 Layout:
TOTAL: 1500 EGP

[ Cash ]
[ Bank Transfer ]
[ Vodafone Cash ]
[ InstaPay ]
[ Split Payment ]

[ Confirm Sale ]
🧠 Features:
Split payment support

Multiple treasury selection

Auto change calculation

Optional invoice attachment

🏦 05. TREASURY SELECTION
📌 Each sale MUST choose:
Cash box

Bank account

Wallet (Vodafone / InstaPay)

Or mixed

🧠 UI:
Dropdown grouped:

💵 Cash
🏦 Banks
📱 Wallets
📂 06. CATEGORY PANEL
Left Sidebar:
Expandable tree

Infinite categories support

Fast filter mode

UX Rule:
Clicking category instantly filters products

No page reload

Smooth animation only

📦 07. HOLD / SUSPEND CART
Use case:
Customer left / delayed payment

UI:
Save cart

Restore later

Name optional (customer name)

🧾 08. SHIFT CONTROL SCREEN
Open Shift:
Cash in drawer: ___
User: cashier name
Start time: auto
Close Shift:
Total Sales
Cash total
Bank total
Wallet total
Expenses
Net profit
Difference check
Output:
PDF report

Telegram auto report

📊 09. DAILY SUMMARY WIDGET (Top Bar)
Always visible:

Today sales

Today profit

Active shift time

Cash in drawer

🔍 10. PRODUCT SEARCH OVERLAY (GLOBAL)
Triggered by:

Ctrl + K

Barcode scan

Click search

Features:
Instant search (<100ms feel)

Keyboard navigation

Arrow selection

Enter → add to cart

🧠 11. SMART UX FEATURES
Auto Focus System:
Always focus search bar after action

Auto return to cart

Keyboard shortcuts:
Key	Action
F2	Search
F4	Checkout
F9	Hold cart
ESC	Clear / back
Touch optimization:
Big buttons

Thumb-friendly layout

Minimal scrolling

⚡ 12. PERFORMANCE RULES
No API call per keystroke heavy payload

Product cache in memory

Debounced search only

Preloaded categories

📱 13. RESPONSIVE BEHAVIOR
Mobile (320px):
Stack layout

Cart bottom sheet

Tablet:
Split view default

Desktop:
Full 2-column layout

TV Mode:
Large buttons + kiosk mode

🔐 14. SECURITY UX
Cashier cannot:

change prices (unless allowed)

delete sales

access settings

Admin override requires confirmation modal

🧾 15. ERROR STATES UX
Out of stock → red badge + block

Price mismatch → warning modal

Payment failure → retry overlay

Network offline → queue mode (PWA)

🧠 16. BUSINESS LOGIC FLOW
Scan/Search Product
        ↓
Add to Cart
        ↓
Apply Pricing Rules (role-based)
        ↓
Select Payment Method
        ↓
Select Treasury Account
        ↓
Confirm Sale
        ↓
Inventory Movement Created
        ↓
Treasury Updated
        ↓
Audit Log Written
        ↓
Telegram Report Triggered
🚀 FINAL RESULT
هذا الـ POS Design يحقق:

✔ أسرع checkout ممكن
✔ مناسب سوبرماركت + خردة + جملة
✔ يقلل الأخطاء البشرية
✔ قابل للتوسع لمئات الأصناف بدون تهنيج
✔ Enterprise-grade UX فعلي

🏗️ Backend Module Architecture (NestJS + Fastify)
Enterprise-Grade Structure + Security + RBAC
🧠 Design Philosophy
🧩 Modular Monolith (first stage)

⚡ Fastify adapter for performance

🔐 Security-first architecture

🧠 Domain-driven structure (DDD-lite)

📦 Feature-based modules (not technical grouping)

🚫 No business logic in controllers

🧾 Everything traceable (audit-first)

📁 01. ROOT STRUCTURE
src/
 ├── main.ts
 ├── app.module.ts
 ├── config/
 ├── common/
 ├── database/
 ├── modules/
 ├── integrations/
 ├── security/
 ├── jobs/
 ├── utils/
 └── health/
🧱 02. CORE LAYERS
🔷 1. Modules (Business Domains)
Each module = isolated business unit

📦 modules/
modules/
 ├── auth/
 ├── users/
 ├── roles/
 ├── products/
 ├── inventory/
 ├── sales/
 ├── treasury/
 ├── expenses/
 ├── parties/
 ├── reports/
 ├── pos/
 ├── settings/
 └── audit/
🔐 03. SECURITY ARCHITECTURE
📁 security/
security/
 ├── jwt.strategy.ts
 ├── permissions.guard.ts
 ├── roles.guard.ts
 ├── rbac.service.ts
 ├── auth.middleware.ts
 ├── encryption.service.ts
 ├── audit.interceptor.ts
 └── policies/
🧠 Security Model
1. Authentication
JWT (access token)

Refresh token (optional)

Device-based sessions (future)

2. Authorization (RBAC + Permissions)
Role-based:
ADMIN

MANAGER

CASHIER

ACCOUNTANT

Permission-based:
sales.create
sales.refund
products.edit
inventory.adjust
settings.manage
🧱 Guard Flow
Request
  ↓
JWT Validation
  ↓
User Active Check
  ↓
Role Guard
  ↓
Permission Guard
  ↓
Route Execution
🔒 Hard Rules:
❌ No access without token

❌ No role bypass

❌ No settings access except ADMIN

❌ Cashier cannot modify pricing

❌ Every action logged

👤 04. AUTH MODULE
auth/
 ├── auth.controller.ts
 ├── auth.service.ts
 ├── dto/
 ├── strategies/
 └── guards/
Features:
Login

Logout

Refresh token

Session tracking

👥 05. USERS MODULE
users/
 ├── users.controller.ts
 ├── users.service.ts
 ├── dto/
 ├── entities/
Responsibilities:
Create users

Activate/deactivate

Assign roles

Track activity

🏷️ 06. PRODUCTS MODULE
products/
 ├── products.controller.ts
 ├── products.service.ts
 ├── pricing.service.ts
 ├── dto/
 ├── entities/
Logic:
Retail / Wholesale / Special pricing

Barcode handling

Unit conversions

Stock rules enforcement

📦 07. INVENTORY MODULE (CRITICAL)
inventory/
 ├── inventory.controller.ts
 ├── inventory.service.ts
 ├── movement.service.ts
 ├── dto/
 ├── entities/
🧠 Rules:
Every stock change = movement record

No silent updates

Average cost calculation centralized

No negative stock allowed

Flow:
Purchase → IN movement
Sale → OUT movement
Adjustment → AUDIT movement
🧾 08. SALES MODULE (POS ENGINE CORE)
sales/
 ├── sales.controller.ts
 ├── sales.service.ts
 ├── pricing.engine.ts
 ├── dto/
 ├── entities/
🔥 Rules:
POS is the fastest module

No heavy DB joins

All pricing resolved in-memory service

Inventory check before commit

Flow:
Cart → Validation → Pricing Engine → Inventory Check → Commit Transaction
💳 09. TREASURY MODULE
treasury/
 ├── treasury.controller.ts
 ├── treasury.service.ts
 ├── accounts.service.ts
 ├── dto/
 ├── entities/
Supports:
Cash

Bank accounts

Wallets (Vodafone / InstaPay)

Unlimited accounts

Rule:
💰 Every sale MUST hit treasury

💸 10. EXPENSES MODULE
expenses/
 ├── expenses.controller.ts
 ├── expenses.service.ts
 ├── dto/
 ├── entities/
Salaries

Rent

Utilities

Custom categories

👥 11. PARTIES MODULE
parties/
 ├── customers
 ├── suppliers
 ├── mixed
Fields:
Name

Phone

Tax ID (optional)

National ID (optional)

📊 12. REPORTS MODULE
reports/
 ├── daily.report.ts
 ├── profit.report.ts
 ├── inventory.report.ts
 ├── shift.report.ts
Rules:
Read-only module

Heavy aggregation cached

Telegram integration enabled

🧾 13. POS MODULE (SPECIALIZED LAYER)
 ├── pos.controller.ts
 ├── pos.service.ts
 ├── cart.service.ts
 ├── search.service.ts
Optimizations:
In-memory product cache

Ultra-fast search

No DB calls in hot path

Keyboard-first design support

🧠 14. SETTINGS MODULE
 ├── settings.controller.ts
 ├── settings.service.ts
Controls:
Company info

POS rules

Pricing rules

Feature toggles

🧾 15. AUDIT MODULE (IMMUTABLE SYSTEM)
 ├── audit.controller.ts
 ├── audit.service.ts
 ├── logger.service.ts
Rule:
❌ No delete allowed

✔ Only archive

✔ Full trace every action

⚙️ 16. COMMON MODULE
 ├── decorators/
 ├── filters/
 ├── interceptors/
 ├── pipes/
 ├── dto/
Includes:
Response wrapper

Error handler

Validation pipes

Logging interceptors

🔁 17. JOBS (BACKGROUND SYSTEM)
 ├── queues/
 ├── processors/
 ├── workers/
BullMQ Queues:
notifications

reports

inventory-sync

telegram-sync

🔐 18. ENCRYPTION LAYER
security/encryption.service.ts
Protects:
National IDs

Tax IDs

Sensitive notes

Tokens

📡 19. INTEGRATIONS
integrations/
 ├── telegram/
 ├── whatsapp/
 ├── email/
 └── future-eta/
⚡ 20. PERFORMANCE RULES
POS = zero lag priority

Redis cache for hot data

Avoid nested DB queries

Batch writes for reports

Async everything non-critical

🔥 21. CRITICAL SYSTEM GUARANTEES
Financial integrity:
Every sale = transaction block

No partial commit allowed

Inventory integrity:
No stock bypass

Every movement logged

Security integrity:
Every action authenticated

Every admin action audited

🧠 FINAL RESULT
هذا التصميم يضمن:

✔ نظام scalable enterprise
✔ POS سريع جدًا بدون bottleneck
✔ أمن عالي (RBAC + audit + encryption)
✔ جاهز للتحول لـ microservices لاحقًا
✔ قابل للتوسع لشركات متعددة

⚡ Full Event-Driven Flow Architecture
(Sale → Inventory → Treasury → Reports)
🧠 Core Idea
النظام هنا مش “طلبات API وخلاص”
لكن Event-Driven System:

كل عملية = Event
وكل Event بيولد Events تانية بشكل آمن ومرتب

🧩 01. EVENT CORE PRINCIPLE
🧾 أي عملية في النظام تتحول إلى:
Command → Domain Event → Handlers → Side Effects
مثال:
Create Sale
  ↓
SaleCreatedEvent
  ↓
InventoryUpdatedEvent
  ↓
TreasuryUpdatedEvent
  ↓
ReportAggregatedEvent
  ↓
NotificationSentEvent
🧱 02. EVENT TYPES (GLOBAL SYSTEM EVENTS)
💰 Sales Events
SaleCreated

SaleCancelled

SaleRefunded

📦 Inventory Events
StockIn

StockOut

StockAdjusted

StockLowWarning

💳 Treasury Events
MoneyIn

MoneyOut

TransferCompleted

📊 Reporting Events
DailyReportGenerated

ShiftClosed

ProfitCalculated

🔔 Notification Events
TelegramMessageQueued

AlertTriggered

🧾 03. MAIN FLOW (SALE FLOW)
🛒 STEP 1: CREATE SALE (COMMAND)
POST /sales
Input:
cart items

prices

payment method

treasury account

⚙️ STEP 2: DOMAIN PROCESSOR
SalesService.createSale()
Produces:

SaleCreatedEvent
📦 04. INVENTORY FLOW (AUTOMATIC)
Trigger:
SaleCreatedEvent
Handler:
InventoryService.handleSaleCreated()
Actions:
Reduce stock

Validate availability

Create INVENTORY OUT movement

Update cached stock table

Output Event:
InventoryUpdatedEvent
💳 05. TREASURY FLOW
Trigger:
SaleCreatedEvent
Handler:
TreasuryService.handleSaleCreated()
Actions:
Determine payment split

Add money to treasury account

Record transaction ledger

Prevent mismatch

Output Event:
TreasuryUpdatedEvent
📊 06. REPORTING FLOW
Trigger Events:
SaleCreatedEvent

InventoryUpdatedEvent

TreasuryUpdatedEvent

Handler:
ReportService.aggregate()
Actions:
Update daily sales total

Update profit calculation

Update inventory valuation

Cache results in Redis

Output Event:
DailyReportUpdatedEvent
🔔 07. NOTIFICATION FLOW (TELEGRAM)
Trigger:
SaleCreatedEvent

ShiftClosedEvent

StockLowWarningEvent

Handler:
NotificationService.sendTelegram()
Actions:
Queue message in BullMQ

Batch messages hourly

Send summary reports

🔁 08. EVENT PIPELINE (FULL SYSTEM)
[SALE CREATED]
      ↓
SaleCreatedEvent
      ↓
├── Inventory Handler
│       ↓
│   InventoryUpdatedEvent
│
├── Treasury Handler
│       ↓
│   TreasuryUpdatedEvent
│
├── Report Handler
│       ↓
│   DailyReportUpdatedEvent
│
└── Notification Handler
        ↓
    TelegramQueuedEvent
🧠 09. EVENT BUS DESIGN
Internal Event Bus:
In-process first (NestJS EventEmitter)

Upgrade path → Redis Pub/Sub (distributed)

Structure:
EventBus.emit(event)
EventBus.on(event, handler)
Future upgrade:
Redis Streams / Kafka (optional scale phase)
🧱 10. TRANSACTION SAFETY MODEL
CRITICAL RULE:
Sale is ONE atomic transaction

Flow:
BEGIN TRANSACTION
  → Create Sale
  → Deduct Inventory
  → Update Treasury
COMMIT
If failure:
ROLLBACK EVERYTHING
No partial state allowed
⚡ 11. PERFORMANCE STRATEGY
POS Path (Ultra Fast):
No event delay in response

Events processed async after commit

Redis queue for heavy tasks

Strategy:
User Action → DB Commit → Return Response → Async Events
📦 12. INVENTORY CONSISTENCY MODEL
Source of truth:
inventory_movements table

Cache layer:
inventory_balances table (fast reads)

Sync rule:
Every event updates:
- movements (truth)
- balances (cache)
💳 13. TREASURY CONSISTENCY MODEL
Ledger-based system:
Every transaction = immutable record

Rule:
No balance is manually edited
Only transactions affect balances
📊 14. REPORTING STRATEGY
Problem:
Reports are expensive queries

Solution:
Real-time aggregation events
Every Sale → Update Redis counters
Every Shift → Persist snapshot
Daily → Flush to DB report tables
🔔 15. NOTIFICATION STRATEGY
Problem:
Telegram spam + delay

Solution:
Queue batching (BullMQ)

Hourly summaries

Priority alerts only in real-time

Example:
Sale → queued message
Low stock → immediate alert
Daily report → scheduled batch
🔐 16. SAFETY & RELIABILITY
Guarantees:
No duplicate events (idempotency keys)

Retry mechanism for failed jobs

Dead-letter queue for failures

🧠 17. IDEMPOTENCY RULE
Every event must have:

event_id (unique UUID)
Prevents:

double stock deduction

double treasury update

duplicate notifications

⚡ 18. SYSTEM BENEFITS
✔ POS fast (no waiting for side effects)
✔ Inventory always consistent
✔ Treasury fully traceable
✔ Reports near real-time
✔ Scalable to millions of events

🚀 FINAL ARCHITECTURE SUMMARY
USER ACTION
   ↓
COMMAND (API)
   ↓
DOMAIN SERVICE
   ↓
DATABASE TRANSACTION
   ↓
EVENT EMITTED
   ↓
ASYNC HANDLERS:
   ├── Inventory
   ├── Treasury
   ├── Reports
   └── Notifications
🔥 النتيجة النهائية
أنت الآن عندك:

✔ ERP-level event system
✔ POS سريع بدون تعقيد
✔ Financial-grade consistency
✔ Audit-ready architecture
✔ قابل للتحول لـ microservices لاحقًا

Pricing Engine Deep Design (Enterprise POS Core)
🧠 01. Philosophy
Pricing في النظام ده مش مجرد سعر في جدول.

هو:

🎯 Rule Engine + Role Engine + Context Engine + Business Strategy Engine

🧱 02. Pricing Layers (Hierarchy)
السعر بيتحدد بالترتيب ده:
1. Special Price (Manual override - Admin)
2. Customer-specific price
3. Role-based price (Cashier / Admin / Manager)
4. Sale Type price (Retail / Wholesale)
5. Default product price
6. Margin-based fallback (optional rule)
🧠 03. Sale Context Engine
كل عملية بيع لها Context:

{
  user_role: "CASHIER | ADMIN",
  customer_type: "walk-in | registered | wholesale",
  sale_type: "retail | wholesale | special",
  branch_id: "",
  time: "",
}
⚙️ 04. Pricing Engine Core
Input:
product_id
quantity
context
Output:
{
  unit_price,
  total_price,
  applied_rule,
  discount,
  override_flag
}
🧠 05. RULE ENGINE (CORE LOGIC)
Rule evaluation:
if (special_price exists AND user is ADMIN)
   → use special_price

else if (customer has custom price)
   → use customer price

else if (role == CASHIER)
   → retail price only

else if (sale_type == wholesale)
   → wholesale price

else
   → default retail price
🧾 06. DISCOUNT SYSTEM
Types:
Line discount (per item)

Cart discount (total)

Manual override (admin only)

Rules:
Discount cannot exceed max margin

All discounts logged in audit

📉 07. MARGIN CONTROL ENGINE
min_margin = settings.min_margin
If:

cost_price > selling_price
→ BLOCK SALE (unless admin override)

🧠 08. AVG COST INTEGRATION
Pricing engine uses:

moving average cost

last purchase cost

weighted cost (optional mode)

🔐 09. ROLE-BASED PRICING MATRIX
Role	Retail	Wholesale	Special
Cashier	✔	❌	❌
Manager	✔	✔	❌
Admin	✔	✔	✔
📦 10. BRANCH-AWARE PRICING
Each branch can override:

pricing rules

discounts

wholesale eligibility

⚡ 11. PERFORMANCE RULE
Pricing MUST:

run in < 2ms

be memory-cached per product

avoid DB hits during POS

🧠 12. CACHING STRATEGY
Redis:
- product pricing cache
- role pricing map
- branch pricing rules
📊 13. AUDIT REQUIREMENT
Every pricing decision logs:

rule applied

user

timestamp

branch

override status

🚀 RESULT
✔ POS fast
✔ Pricing controlled
✔ Anti-loss system
✔ Enterprise-grade rule engine


Admin Dashboard UX (Enterprise SaaS UI Design)
🧠 01. UX Philosophy
📊 Data-first dashboard

⚡ fast navigation

🧠 minimal clicks

📱 responsive (mobile → desktop → TV)

🧩 modular widgets

🧱 02. DASHBOARD STRUCTURE
Sidebar + Topbar + Main Widgets Area
📊 03. MAIN DASHBOARD (HOME)
Widgets:
💰 Daily Sales

📉 Profit Today

📦 Low Stock Alerts

🧾 Recent Sales

🏦 Treasury Summary

📊 Branch Comparison

🧭 04. SIDEBAR STRUCTURE
Dashboard
POS
Sales
Inventory
Products
Pricing
Treasury
Expenses
Reports
Branches
Users
Settings
Audit Logs
🧾 05. SALES SCREEN (ADMIN VIEW)
full filter

return/refund

edit permissions (role-based)

export PDF / Excel

📦 06. INVENTORY SCREEN
stock levels

movement history

import/export stock

adjustment logs

💰 07. TREASURY SCREEN
multi account view

cash vs bank vs wallet

transfer logs

reconciliation tool

🧠 08. PRICING CONTROL PANEL
edit product pricing

bulk pricing rules

branch override

role-based pricing matrix UI

👥 09. USERS & ROLES UI
assign roles

multi-role per user

permissions matrix grid UI

📊 10. REPORTS DASHBOARD
date range selector

profit analytics

inventory valuation

branch comparison

🔔 11. NOTIFICATIONS CENTER
Telegram logs

alerts

system warnings

stock alerts

🧾 12. AUDIT LOG VIEWER
timeline view

filter by user / module

immutable logs

📱 13. MOBILE UX
collapsible sidebar

swipe navigation

quick POS access button

floating action menu

⚡ 14. PERFORMANCE UX RULES
skeleton loaders

instant navigation

optimistic UI updates

cached widgets (Redis)

🧠 15. ROLE-BASED UI
Cashier:
POS only

no reports

no pricing edit

Manager:
reports

inventory

limited treasury

Admin:
full system

🧩 16. ENTERPRISE FEATURES
branch switching

global search bar (Ctrl+K)

command palette

activity feed live

dark mode

🚀 RESULT
✔ ERP-level dashboard
✔ SaaS-ready UI
✔ scalable to thousands of users
✔ fast operational control


🏢 Multi-Company / Multi-Branch SaaS Architecture
🧠 01. MODEL TYPE
SaaS Multi-Tenant System:
One platform → many companies → many branches
🏢 02. STRUCTURE
Entities:
Company (Tenant)

Branch (Location)

User

Role

Data scope

🧱 03. DATA ISOLATION MODEL
Option A (Recommended):
Shared DB + Tenant Column
company_id on every table
branch_id on operational tables
Option B:
DB per company (enterprise clients)
full isolation

higher cost

used for premium SaaS tier

🔐 04. ACCESS SCOPE RULES
User → belongs to Company
User → optionally belongs to Branch
User → role scoped per branch/company
🧠 05. REQUEST CONTEXT MIDDLEWARE
Every API request injects:

{
  company_id,
  branch_id,
  user_id,
  role
}
📦 06. DATA FILTERING RULE
EVERY query MUST include:

WHERE company_id = CURRENT_COMPANY
🏪 07. BRANCH SYSTEM
Each branch has:

inventory

treasury accounts

sales

pricing overrides

💰 08. PRICING PER BRANCH
Branches can override:

retail price

wholesale rules

discounts

📊 09. REPORTING LEVELS
Global (company-wide)

Branch-level

User-level

🔐 10. SECURITY ISOLATION
cross-company access forbidden

JWT includes company context

middleware enforces isolation

⚡ 11. SCALABILITY MODEL
Phase 1:
single DB multi-tenant

Phase 2:
Redis cache layer per company

Phase 3:
shard DB per company

Phase 4:
microservices per domain

💳 12. SaaS BILLING MODEL
per company subscription

per branch pricing tiers

usage-based optional (future)

🚀 FINAL RESULT
✔ True SaaS ERP system
✔ scalable to hundreds of companies
✔ branch-level control
✔ enterprise isolation
✔ ready for commercial deployment

🔥 END RESULT OVERVIEW
أنت الآن عندك:

✔ Pricing Engine (enterprise rule engine)
✔ Admin Dashboard (ERP UI system)
✔ Multi-tenant SaaS architecture
✔ Multi-branch isolation model
✔ Full scalability design
