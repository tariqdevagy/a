# CLAUDE.md — AYM Trade SaaS ERP
# تعليمات لـ Claude Code — اقرأ الملف ده قبل أي حاجة تانية

## ⚠️ قواعد عامة لازم تتبعها بدون استثناء

1. **لا ترجعلي** — نفذ كل حاجة بناءً على الـ PRD و SPEC الموجودة
2. **لو في قرار technical** — اختار الأسرع والأبسط
3. **لا تعمل features مش في الـ spec** — zero gold plating
4. **اكتب TypeScript strict** — مفيش any
5. **كل API route** لازم يحتوي على: tenant check + auth check + permission check
6. **مفيش hard delete** — كل حاجة soft delete (archivedAt)
7. **كل mutation** تكتب في audit_logs

---

## 🏢 هوية المنتج

```
Company:     COD AYM
Product:     AYM Trade — SaaS ERP
Model:       Multi-Tenant (subdomain per company)
Subdomain:   {slug}.aymtrade.com
Language:    Arabic (RTL)
```

---

## 🗄️ Database Schema (Prisma — PostgreSQL 16)

اكتب الـ schema بالكامل في `prisma/schema.prisma`:

```prisma
// ─── Core Multi-Tenant ────────────────────────────────────────────────────

model Plan {
  id          String    @id @default(cuid())
  name        String    // Basic / Pro / Enterprise
  maxBranches Int       @default(1)
  maxUsers    Int       @default(5)
  priceMonthly Decimal  @db.Decimal(10,2)
  isActive    Boolean   @default(true)
  companies   Company[]
  createdAt   DateTime  @default(now())
}

model Company {
  id          String    @id @default(cuid())
  name        String
  slug        String    @unique   // subdomain key
  planId      String?
  plan        Plan?     @relation(fields: [planId], references: [id])
  isActive    Boolean   @default(true)
  suspendedAt DateTime?
  archivedAt  DateTime?
  settings    Json?     @default("{}")
  telegramBotToken String?
  createdAt   DateTime  @default(now())
  updatedAt   DateTime  @updatedAt

  branches    Branch[]
  users       User[]
  products    Product[]
  categories  Category[]
  parties     Party[]
  treasuryTypes TreasuryType[]
  treasuryAccounts TreasuryAccount[]
  sales       Sale[]
  expenses    Expense[]
  expenseCategories ExpenseCategory[]
  inventoryMovements InventoryMovement[]
  inventoryBalances  InventoryBalance[]
  auditLogs   AuditLog[]
  attachments Attachment[]
  shifts      Shift[]
  notifications Notification[]
}

model Branch {
  id          String    @id @default(cuid())
  companyId   String
  company     Company   @relation(fields: [companyId], references: [id])
  name        String
  address     String?
  isDefault   Boolean   @default(false)
  archivedAt  DateTime?
  createdAt   DateTime  @default(now())

  users       User[]
  sales       Sale[]
  inventoryMovements InventoryMovement[]
  inventoryBalances  InventoryBalance[]
  treasuryAccounts TreasuryAccount[]
  shifts      Shift[]

  @@index([companyId])
}

// ─── Users & Auth ─────────────────────────────────────────────────────────

model User {
  id          String    @id @default(cuid())
  companyId   String
  company     Company   @relation(fields: [companyId], references: [id])
  branchId    String?
  branch      Branch?   @relation(fields: [branchId], references: [id])
  name        String
  phone       String
  passwordHash String
  role        UserRole  @default(CASHIER)
  permissions Json?     @default("[]")   // extra permission keys
  isActive    Boolean   @default(true)
  archivedAt  DateTime?
  createdAt   DateTime  @default(now())
  updatedAt   DateTime  @updatedAt

  sales       Sale[]
  shifts      Shift[]
  auditLogs   AuditLog[]

  @@unique([companyId, phone])
  @@index([companyId])
}

enum UserRole {
  SUPERADMIN   // COD AYM internal only — no companyId
  ADMIN
  MANAGER
  CASHIER
  ACCOUNTANT
}

// ─── Products ─────────────────────────────────────────────────────────────

model Category {
  id          String    @id @default(cuid())
  companyId   String
  company     Company   @relation(fields: [companyId], references: [id])
  name        String
  parentId    String?
  parent      Category? @relation("CategoryTree", fields: [parentId], references: [id])
  children    Category[] @relation("CategoryTree")
  archivedAt  DateTime?

  products    Product[]

  @@index([companyId])
}

model Unit {
  id          String    @id @default(cuid())
  companyId   String
  name        String
  archivedAt  DateTime?

  products         Product[]
  productUnits     ProductUnit[]

  @@index([companyId])
}

model Product {
  id                String    @id @default(cuid())
  companyId         String
  company           Company   @relation(fields: [companyId], references: [id])
  categoryId        String?
  category          Category? @relation(fields: [categoryId], references: [id])
  name              String
  isWeighted        Boolean   @default(false)
  hasExpiry         Boolean   @default(false)
  canSellRetail     Boolean   @default(true)
  canSellWholesale  Boolean   @default(false)
  retailPrice       Decimal   @db.Decimal(10,2)
  wholesalePrice    Decimal?  @db.Decimal(10,2)
  specialPrice      Decimal?  @db.Decimal(10,2)
  baseUnitId        String?
  baseUnit          Unit?     @relation(fields: [baseUnitId], references: [id])
  allowUnitConversion Boolean @default(false)
  archivedAt        DateTime?
  createdAt         DateTime  @default(now())
  updatedAt         DateTime  @updatedAt

  barcodes          ProductBarcode[]
  units             ProductUnit[]
  inventoryMovements InventoryMovement[]
  inventoryBalance  InventoryBalance?
  saleItems         SaleItem[]

  @@index([companyId])
  @@index([companyId, name])
}

model ProductBarcode {
  id          String    @id @default(cuid())
  productId   String
  product     Product   @relation(fields: [productId], references: [id])
  barcode     String

  @@unique([productId, barcode])
  @@index([barcode])
}

model ProductUnit {
  id               String    @id @default(cuid())
  productId        String
  product          Product   @relation(fields: [productId], references: [id])
  unitId           String
  unit             Unit      @relation(fields: [unitId], references: [id])
  conversionFactor Decimal   @db.Decimal(10,4)
}

// ─── Parties ──────────────────────────────────────────────────────────────

model Party {
  id          String      @id @default(cuid())
  companyId   String
  company     Company     @relation(fields: [companyId], references: [id])
  name        String
  phone       String?
  taxId       String?     // encrypted
  nationalId  String?     // encrypted
  type        PartyType   @default(CUSTOMER)
  archivedAt  DateTime?
  createdAt   DateTime    @default(now())

  sales       Sale[]
  inventoryMovements InventoryMovement[]

  @@index([companyId])
}

enum PartyType { CUSTOMER SUPPLIER BOTH }

// ─── Treasury ─────────────────────────────────────────────────────────────

model TreasuryType {
  id          String    @id @default(cuid())
  companyId   String
  company     Company   @relation(fields: [companyId], references: [id])
  name        String    // Cash / Bank / Wallet / Custom

  accounts    TreasuryAccount[]

  @@index([companyId])
}

model TreasuryAccount {
  id          String    @id @default(cuid())
  companyId   String
  company     Company   @relation(fields: [companyId], references: [id])
  branchId    String?
  branch      Branch?   @relation(fields: [branchId], references: [id])
  typeId      String
  type        TreasuryType @relation(fields: [typeId], references: [id])
  name        String
  isDefault   Boolean   @default(false)
  archivedAt  DateTime?
  createdAt   DateTime  @default(now())

  salesIn     Sale[]    @relation("SaleTreasury")
  expensesOut Expense[]
  transfersFrom TreasuryTransfer[] @relation("TransferFrom")
  transfersTo   TreasuryTransfer[] @relation("TransferTo")
  inventoryMovements InventoryMovement[]

  @@index([companyId])
}

model TreasuryTransfer {
  id              String    @id @default(cuid())
  companyId       String
  fromAccountId   String
  fromAccount     TreasuryAccount @relation("TransferFrom", fields: [fromAccountId], references: [id])
  toAccountId     String
  toAccount       TreasuryAccount @relation("TransferTo", fields: [toAccountId], references: [id])
  amount          Decimal   @db.Decimal(10,2)
  notes           String?
  createdById     String
  createdAt       DateTime  @default(now())

  @@index([companyId])
}

// ─── Inventory ────────────────────────────────────────────────────────────

model InventoryMovement {
  id                  String          @id @default(cuid())
  companyId           String
  company             Company         @relation(fields: [companyId], references: [id])
  branchId            String?
  branch              Branch?         @relation(fields: [branchId], references: [id])
  productId           String
  product             Product         @relation(fields: [productId], references: [id])
  type                MovementType
  quantity            Decimal         @db.Decimal(10,3)
  unitCost            Decimal?        @db.Decimal(10,2)  // only for IN
  totalCost           Decimal?        @db.Decimal(10,2)
  referenceType       String?         // sale / purchase / manual / adjustment
  referenceId         String?
  treasuryAccountId   String?
  treasuryAccount     TreasuryAccount? @relation(fields: [treasuryAccountId], references: [id])
  partyId             String?
  party               Party?          @relation(fields: [partyId], references: [id])
  notes               String?
  attachmentId        String?
  createdById         String
  createdAt           DateTime        @default(now())

  @@index([companyId, productId])
  @@index([companyId, createdAt])
}

enum MovementType { IN OUT ADJUSTMENT }

model InventoryBalance {
  productId   String    @id
  product     Product   @relation(fields: [productId], references: [id])
  companyId   String
  company     Company   @relation(fields: [companyId], references: [id])
  branchId    String?
  branch      Branch?   @relation(fields: [branchId], references: [id])
  quantity    Decimal   @db.Decimal(10,3)
  avgCost     Decimal   @db.Decimal(10,2)
  updatedAt   DateTime  @updatedAt

  @@index([companyId])
}

// ─── Sales ────────────────────────────────────────────────────────────────

model Sale {
  id                  String    @id @default(cuid())
  companyId           String
  company             Company   @relation(fields: [companyId], references: [id])
  branchId            String?
  branch              Branch?   @relation(fields: [branchId], references: [id])
  partyId             String?
  party               Party?    @relation(fields: [partyId], references: [id])
  saleType            SaleType  @default(RETAIL)
  subtotal            Decimal   @db.Decimal(10,2)
  discount            Decimal   @db.Decimal(10,2) @default(0)
  extraCharges        Decimal   @db.Decimal(10,2) @default(0)
  netTotal            Decimal   @db.Decimal(10,2)
  treasuryAccountId   String
  treasuryAccount     TreasuryAccount @relation("SaleTreasury", fields: [treasuryAccountId], references: [id])
  shiftId             String?
  shift               Shift?    @relation(fields: [shiftId], references: [id])
  createdById         String
  createdBy           User      @relation(fields: [createdById], references: [id])
  archivedAt          DateTime?
  createdAt           DateTime  @default(now())

  items               SaleItem[]

  @@index([companyId, createdAt])
}

enum SaleType { RETAIL WHOLESALE SPECIAL }

model SaleItem {
  id          String    @id @default(cuid())
  saleId      String
  sale        Sale      @relation(fields: [saleId], references: [id])
  productId   String
  product     Product   @relation(fields: [productId], references: [id])
  quantity    Decimal   @db.Decimal(10,3)
  price       Decimal   @db.Decimal(10,2)
  total       Decimal   @db.Decimal(10,2)
}

// ─── Expenses ─────────────────────────────────────────────────────────────

model ExpenseCategory {
  id          String    @id @default(cuid())
  companyId   String
  company     Company   @relation(fields: [companyId], references: [id])
  name        String
  archivedAt  DateTime?

  expenses    Expense[]

  @@index([companyId])
}

model Expense {
  id                String    @id @default(cuid())
  companyId         String
  company           Company   @relation(fields: [companyId], references: [id])
  categoryId        String?
  category          ExpenseCategory? @relation(fields: [categoryId], references: [id])
  amount            Decimal   @db.Decimal(10,2)
  treasuryAccountId String
  treasuryAccount   TreasuryAccount @relation(fields: [treasuryAccountId], references: [id])
  notes             String?
  attachmentId      String?
  createdById       String
  archivedAt        DateTime?
  createdAt         DateTime  @default(now())

  @@index([companyId, createdAt])
}

// ─── Shifts ───────────────────────────────────────────────────────────────

model Shift {
  id          String    @id @default(cuid())
  companyId   String
  company     Company   @relation(fields: [companyId], references: [id])
  branchId    String?
  branch      Branch?   @relation(fields: [branchId], references: [id])
  userId      String
  user        User      @relation(fields: [userId], references: [id])
  openedAt    DateTime  @default(now())
  closedAt    DateTime?
  cashOpen    Decimal   @db.Decimal(10,2) @default(0)
  totalSales  Decimal?  @db.Decimal(10,2)
  totalExpenses Decimal? @db.Decimal(10,2)
  net         Decimal?  @db.Decimal(10,2)

  sales       Sale[]

  @@index([companyId])
}

// ─── Attachments ──────────────────────────────────────────────────────────

model Attachment {
  id            String    @id @default(cuid())
  companyId     String
  company       Company   @relation(fields: [companyId], references: [id])
  fileUrl       String
  fileType      String    // image/pdf
  relatedType   String    // inventory / sale / expense
  relatedId     String
  createdAt     DateTime  @default(now())

  @@index([companyId, relatedType, relatedId])
}

// ─── Audit Logs ───────────────────────────────────────────────────────────

model AuditLog {
  id          String    @id @default(cuid())
  companyId   String
  company     Company   @relation(fields: [companyId], references: [id])
  userId      String?
  user        User?     @relation(fields: [userId], references: [id])
  action      String    // create / update / archive
  entityType  String
  entityId    String
  oldData     Json?
  newData     Json?
  createdAt   DateTime  @default(now())

  @@index([companyId, createdAt])
  @@index([companyId, entityType, entityId])
}

// ─── Notifications ────────────────────────────────────────────────────────

model Notification {
  id          String    @id @default(cuid())
  companyId   String
  company     Company   @relation(fields: [companyId], references: [id])
  type        String
  message     String
  isRead      Boolean   @default(false)
  createdAt   DateTime  @default(now())

  @@index([companyId])
}
```

---

## 🌐 Middleware — Tenant Resolver (middleware.ts)

```typescript
import { NextRequest, NextResponse } from 'next/server'
import { jwtVerify } from 'jose'

export async function middleware(req: NextRequest) {
  const hostname = req.headers.get('host') || ''
  const rootDomain = process.env.ROOT_DOMAIN || 'aymtrade.com'
  
  // Extract subdomain slug
  const slug = hostname.replace(`.${rootDomain}`, '').split(':')[0]
  
  const isSuperAdmin = slug === 'admin' || slug === 'www' || slug === rootDomain.split('.')[0]
  const isMainDomain = hostname === rootDomain || hostname === `www.${rootDomain}`
  
  const res = NextResponse.next()
  res.headers.set('x-tenant-slug', isSuperAdmin || isMainDomain ? '' : slug)
  res.headers.set('x-hostname', hostname)
  
  return res
}

export const config = {
  matcher: ['/((?!_next/static|_next/image|favicon.ico).*)'],
}
```

---

## 🔑 Auth Pattern (كل API route)

```typescript
// src/middleware/withTenantAuth.ts
import { prisma } from '@/lib/prisma'
import { verifyToken } from '@/lib/auth'
import { NextRequest } from 'next/server'

export async function getTenantContext(req: NextRequest) {
  // 1. Get tenant slug from middleware header
  const slug = req.headers.get('x-tenant-slug')
  if (!slug) throw new Error('NO_TENANT')
  
  // 2. Resolve company
  const company = await prisma.company.findUnique({
    where: { slug, isActive: true, archivedAt: null }
  })
  if (!company) throw new Error('COMPANY_NOT_FOUND')
  
  // 3. Verify JWT
  const token = req.headers.get('authorization')?.replace('Bearer ', '')
  if (!token) throw new Error('UNAUTHORIZED')
  
  const payload = await verifyToken(token)
  
  // 4. Load user (must belong to this company)
  const user = await prisma.user.findFirst({
    where: { id: payload.userId, companyId: company.id, isActive: true }
  })
  if (!user) throw new Error('FORBIDDEN')
  
  return { company, user }
}

// Usage in any route:
export async function GET(req: NextRequest) {
  try {
    const { company, user } = await getTenantContext(req)
    // All queries MUST include: where: { companyId: company.id }
    const products = await prisma.product.findMany({
      where: { companyId: company.id, archivedAt: null }
    })
    return Response.json(products)
  } catch (e: any) {
    if (e.message === 'UNAUTHORIZED') return Response.json({}, { status: 401 })
    if (e.message === 'FORBIDDEN') return Response.json({}, { status: 403 })
    return Response.json({ error: 'Server error' }, { status: 500 })
  }
}
```

---

## ⭐ Pricing Engine (src/lib/pricing-engine.ts)

```typescript
export type PricingContext = {
  userRole: 'ADMIN' | 'MANAGER' | 'CASHIER' | 'ACCOUNTANT'
  saleType: 'RETAIL' | 'WHOLESALE' | 'SPECIAL'
  product: {
    retailPrice: number
    wholesalePrice?: number | null
    specialPrice?: number | null
    canSellRetail: boolean
    canSellWholesale: boolean
  }
}

export type PricingResult = {
  unitPrice: number
  appliedRule: string
  allowed: boolean
  reason?: string
}

// Must run in < 2ms — NO async, NO DB calls
export function resolvePrice(ctx: PricingContext): PricingResult {
  const { userRole, saleType, product } = ctx

  // Special price — Admin only
  if (saleType === 'SPECIAL') {
    if (userRole !== 'ADMIN') {
      return { unitPrice: 0, appliedRule: 'BLOCKED', allowed: false, reason: 'Special price requires ADMIN role' }
    }
    if (!product.specialPrice) {
      return { unitPrice: product.retailPrice, appliedRule: 'RETAIL_FALLBACK', allowed: true }
    }
    return { unitPrice: product.specialPrice, appliedRule: 'SPECIAL', allowed: true }
  }

  // Wholesale
  if (saleType === 'WHOLESALE') {
    if (userRole === 'CASHIER') {
      return { unitPrice: 0, appliedRule: 'BLOCKED', allowed: false, reason: 'Cashier cannot use wholesale price' }
    }
    if (!product.canSellWholesale || !product.wholesalePrice) {
      return { unitPrice: product.retailPrice, appliedRule: 'RETAIL_FALLBACK', allowed: true }
    }
    return { unitPrice: product.wholesalePrice, appliedRule: 'WHOLESALE', allowed: true }
  }

  // Retail (default)
  if (!product.canSellRetail) {
    return { unitPrice: 0, appliedRule: 'BLOCKED', allowed: false, reason: 'Product cannot be sold retail' }
  }
  return { unitPrice: product.retailPrice, appliedRule: 'RETAIL', allowed: true }
}
```

---

## ⭐ POS Cache (src/lib/pos-cache.ts)

```typescript
import { redis } from './redis'

const CACHE_KEY = (companyId: string) => `pos:products:${companyId}`
const CACHE_TTL = 300 // 5 minutes

export type POSProduct = {
  id: string
  name: string
  categoryId: string | null
  retailPrice: number
  wholesalePrice: number | null
  specialPrice: number | null
  canSellRetail: boolean
  canSellWholesale: boolean
  barcodes: string[]
  stock: number
  avgCost: number
}

export async function getPOSProducts(companyId: string): Promise<POSProduct[]> {
  const cached = await redis.get(CACHE_KEY(companyId))
  if (cached) return JSON.parse(cached)
  return []
}

export async function invalidatePOSCache(companyId: string) {
  await redis.del(CACHE_KEY(companyId))
}

export async function warmPOSCache(companyId: string, products: POSProduct[]) {
  await redis.set(CACHE_KEY(companyId), JSON.stringify(products), 'EX', CACHE_TTL)
}
```

---

## 📦 Inventory Engine (src/lib/inventory-engine.ts)

```typescript
import { prisma } from './prisma'
import { Prisma } from '@prisma/client'

// Average Cost Update Formula:
// New Avg = (Old Qty × Old Avg + New Qty × New Cost) / (Old Qty + New Qty)
export async function processStockIn(tx: Prisma.TransactionClient, {
  companyId, branchId, productId, quantity, unitCost,
  treasuryAccountId, partyId, createdById, referenceType, referenceId
}: {
  companyId: string, branchId?: string, productId: string
  quantity: number, unitCost: number, treasuryAccountId: string
  partyId?: string, createdById: string
  referenceType?: string, referenceId?: string
}) {
  const totalCost = quantity * unitCost

  // 1. Create movement record (source of truth)
  await tx.inventoryMovement.create({
    data: {
      companyId, branchId, productId, type: 'IN',
      quantity, unitCost, totalCost, referenceType, referenceId,
      treasuryAccountId, partyId, createdById
    }
  })

  // 2. Update balance cache (upsert)
  const current = await tx.inventoryBalance.findUnique({ where: { productId } })
  const oldQty = current ? Number(current.quantity) : 0
  const oldAvg = current ? Number(current.avgCost) : 0
  const newQty = oldQty + quantity
  const newAvg = newQty > 0 ? (oldQty * oldAvg + quantity * unitCost) / newQty : unitCost

  await tx.inventoryBalance.upsert({
    where: { productId },
    create: { productId, companyId, branchId, quantity: newQty, avgCost: newAvg },
    update: { quantity: newQty, avgCost: newAvg }
  })
}

export async function processStockOut(tx: Prisma.TransactionClient, {
  companyId, branchId, productId, quantity, createdById, referenceType, referenceId
}: {
  companyId: string, branchId?: string, productId: string
  quantity: number, createdById: string
  referenceType?: string, referenceId?: string
}) {
  // Check stock first
  const balance = await tx.inventoryBalance.findUnique({ where: { productId } })
  const currentQty = balance ? Number(balance.quantity) : 0

  if (currentQty < quantity) {
    throw new Error(`INSUFFICIENT_STOCK:${productId}`)
  }

  const avgCost = balance ? Number(balance.avgCost) : 0

  await tx.inventoryMovement.create({
    data: {
      companyId, branchId, productId, type: 'OUT',
      quantity, unitCost: avgCost, totalCost: avgCost * quantity,
      referenceType, referenceId, createdById
    }
  })

  await tx.inventoryBalance.update({
    where: { productId },
    data: { quantity: currentQty - quantity }
  })
}
```

---

## 🔐 RBAC Permissions

```typescript
// src/lib/permissions.ts
export type Permission =
  | 'sales.create' | 'sales.refund' | 'sales.view'
  | 'products.create' | 'products.edit' | 'products.archive'
  | 'products.pricing'
  | 'inventory.in' | 'inventory.adjust' | 'inventory.view'
  | 'treasury.view' | 'treasury.transfer'
  | 'expenses.create' | 'expenses.view'
  | 'reports.view' | 'reports.export'
  | 'users.manage'
  | 'settings.manage'
  | 'audit.view'

const ROLE_PERMISSIONS: Record<string, Permission[]> = {
  ADMIN: [/* all */],
  MANAGER: [
    'sales.create', 'sales.view',
    'products.create', 'products.edit', 'products.view',
    'inventory.in', 'inventory.adjust', 'inventory.view',
    'treasury.view', 'treasury.transfer',
    'expenses.create', 'expenses.view',
    'reports.view',
  ],
  CASHIER: [
    'sales.create', 'sales.view',
    'inventory.view',
    'expenses.create',
  ],
  ACCOUNTANT: [
    'sales.view', 'treasury.view', 'expenses.view', 'reports.view',
  ],
}

export function hasPermission(user: { role: string; permissions?: string[] | null }, permission: Permission): boolean {
  if (user.role === 'ADMIN') return true
  const rolePerms = ROLE_PERMISSIONS[user.role] || []
  const extraPerms = (user.permissions as Permission[]) || []
  return rolePerms.includes(permission) || extraPerms.includes(permission)
}
```

---

## 🏗️ نقاط مهمة في البناء

### Super Admin Flow
- Super Admin مفيهوش `companyId` — يتوصف بـ `role: SUPERADMIN`
- يوصل عبر `admin.aymtrade.com`
- يقدر ينشئ شركة جديدة → يحدد slug → system ينشئ subomain تلقائيًا

### Company Creation Flow
```typescript
// POST /api/superadmin/companies
// 1. Create Company with slug
// 2. Create default Branch
// 3. Create default TreasuryType (Cash)
// 4. Create default TreasuryAccount (الخزنة الرئيسية)
// 5. Create Admin user for the company
// 6. Seed default Categories + ExpenseCategories
```

### Sale Transaction (Atomic)
```typescript
// POST /api/sales
// Inside prisma.$transaction([...]):
// 1. Validate all items (stock check)
// 2. Create Sale
// 3. Create SaleItems
// 4. processStockOut() for each item
// 5. Update TreasuryAccount balance (via ledger)
// 6. Emit SaleCreatedEvent (async — BullMQ)
// 7. Write AuditLog
// COMMIT — or ROLLBACK all
```

---

## 🎨 UI Rules

- RTL-first: `<html lang="ar" dir="rtl">`
- Tailwind classes: يستخدم `start`/`end` بدل `left`/`right` (e.g. `ps-4`, `me-2`)
- Font: `font-sans` مع Noto Sans Arabic أو Cairo
- Colors: استخدم CSS variables
- كل Select = `SearchableSelect` component
- Tables: لازم فيها search + filter + pagination
- Destructive actions = confirm modal دايمًا

---

## 📱 PWA Config (public/manifest.json)

```json
{
  "name": "AYM Trade",
  "short_name": "AYM",
  "start_url": "/pos",
  "display": "standalone",
  "background_color": "#ffffff",
  "theme_color": "#1a1a2e",
  "icons": [
    { "src": "/icons/icon-192.png", "sizes": "192x192", "type": "image/png" },
    { "src": "/icons/icon-512.png", "sizes": "512x512", "type": "image/png" }
  ]
}
```

---

## 📡 BullMQ Queues

```typescript
// src/lib/queues/index.ts
import { Queue } from 'bullmq'
import { redis } from '../redis'

export const notificationQueue = new Queue('notifications', { connection: redis })
export const reportQueue = new Queue('reports', { connection: redis })
export const inventoryQueue = new Queue('inventory-sync', { connection: redis })

// After sale commit:
await notificationQueue.add('sale-created', {
  companyId, saleId, total, type: 'sale'
}, { attempts: 3, backoff: { type: 'exponential', delay: 2000 } })
```

---

## 🚀 Build & Deploy

نفس pattern الـ nursery deploy.sh مع التعديلات دي:

| Nursery | AYM Trade |
|---|---|
| `NURSERY_NAME` | `COMPANY_NAME` |
| `nursery_${name}` DB | `aymtrade_${env}` DB (واحدة للكل) |
| Per-nursery port | Single port (3000) |
| Per-nursery process | Single PM2 process |
| `nursery-pro` PM2 name | `aymtrade` PM2 name |
| Admin email: nursery.pro | Admin: superadmin@aymtrade.com |

### .env.production variables
```bash
DATABASE_URL=postgresql://aymtrade_user:PASS@localhost:5432/aymtrade_db
DIRECT_URL=postgresql://aymtrade_user:PASS@localhost:5432/aymtrade_db
AUTH_SECRET=<random 32 bytes>
ENCRYPTION_KEY=<random 32 bytes>
ROOT_DOMAIN=aymtrade.com
NEXT_PUBLIC_ROOT_DOMAIN=aymtrade.com
NEXT_PUBLIC_APP_NAME=AYM Trade
NEXT_PUBLIC_APP_URL=https://aymtrade.com
REDIS_URL=redis://:REDIS_PASS@localhost:6379
TELEGRAM_BOT_TOKEN=
NODE_ENV=production
```

---

## ✅ Acceptance Criteria (شروط اعتبار المشروع منتهي)

- [ ] POS screen يفتح في < 1 ثانية
- [ ] بيع كامل يتم في < 10 ثواني
- [ ] إضافة مخزون في < 15 ثانية
- [ ] لا مخزون سالب — blocked على مستوى DB + API + UI
- [ ] كل API route محمي بـ tenant + auth + permission
- [ ] كل عملية مالية ربوطة بـ treasury account
- [ ] Audit log يتسجل لكل create/update/archive
- [ ] PWA installable + offline POS cache
- [ ] RTL-first UI — Arabic فقط
- [ ] Multi-company: شركتين مختلفتين لا يشوفوا بيانات بعض أبدًا
- [ ] Super admin يقدر ينشئ شركة جديدة في < 2 دقيقة
