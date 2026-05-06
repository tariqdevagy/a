# SPEC.md — AYM Trade SaaS ERP
# Technical Implementation Specification for Claude Code

---

## Package.json Dependencies

```json
{
  "dependencies": {
    "next": "^15.0.0",
    "@prisma/client": "^5.20.0",
    "bcryptjs": "^2.4.3",
    "bullmq": "^5.0.0",
    "ioredis": "^5.3.0",
    "jose": "^5.0.0",
    "zod": "^3.23.0",
    "zustand": "^4.5.0",
    "date-fns": "^3.6.0",
    "date-fns-tz": "^3.2.0"
  },
  "devDependencies": {
    "typescript": "^5.5.0",
    "prisma": "^5.20.0",
    "tsx": "^4.19.0",
    "@types/node": "^22.0.0",
    "@types/react": "^18.0.0",
    "@types/bcryptjs": "^2.4.6",
    "tailwindcss": "^3.4.0",
    "autoprefixer": "^10.4.0",
    "postcss": "^8.4.0"
  },
  "scripts": {
    "dev": "next dev",
    "build": "next build",
    "start": "next start",
    "worker": "tsx src/lib/workers/worker.ts",
    "db:push": "prisma db push",
    "db:generate": "prisma generate",
    "db:studio": "prisma studio",
    "db:seed": "tsx prisma/seed.ts"
  },
  "prisma": {
    "seed": "tsx prisma/seed.ts"
  }
}
```

---

## next.config.ts

```typescript
import type { NextConfig } from 'next'

const nextConfig: NextConfig = {
  output: 'standalone',
  reactStrictMode: true,
  images: {
    remotePatterns: [{ hostname: '**' }],
  },
  experimental: {
    serverActions: { allowedOrigins: ['*.aymtrade.com', 'aymtrade.com'] }
  },
}

export default nextConfig
```

---

## tailwind.config.ts

```typescript
import type { Config } from 'tailwindcss'

const config: Config = {
  content: ['./src/**/*.{js,ts,jsx,tsx,mdx}'],
  theme: {
    extend: {
      fontFamily: {
        sans: ['Cairo', 'Noto Sans Arabic', 'sans-serif'],
      },
      colors: {
        brand: {
          DEFAULT: '#1a1a2e',
          light: '#16213e',
          accent: '#0f3460',
          gold: '#e94560',
        }
      }
    },
  },
  plugins: [],
}

export default config
```

---

## API Route Pattern (كل route لازم يتبع النمط ده)

```typescript
// src/app/api/[module]/route.ts

import { NextRequest, NextResponse } from 'next/server'
import { prisma } from '@/lib/prisma'
import { getTenantContext } from '@/lib/tenant'
import { hasPermission } from '@/lib/permissions'
import { writeAuditLog } from '@/lib/audit'
import { z } from 'zod'

const CreateSchema = z.object({
  name: z.string().min(1),
  // ...
})

export async function GET(req: NextRequest) {
  try {
    const { company, user } = await getTenantContext(req)
    if (!hasPermission(user, 'products.view')) {
      return NextResponse.json({ error: 'Forbidden' }, { status: 403 })
    }

    const { searchParams } = new URL(req.url)
    const search = searchParams.get('search') || ''
    const page = parseInt(searchParams.get('page') || '1')
    const limit = Math.min(parseInt(searchParams.get('limit') || '20'), 100)

    const [items, total] = await prisma.$transaction([
      prisma.product.findMany({
        where: {
          companyId: company.id,   // ← ALWAYS
          archivedAt: null,
          ...(search ? { name: { contains: search, mode: 'insensitive' } } : {})
        },
        skip: (page - 1) * limit,
        take: limit,
        orderBy: { name: 'asc' }
      }),
      prisma.product.count({
        where: { companyId: company.id, archivedAt: null }
      })
    ])

    return NextResponse.json({
      data: items,
      meta: { page, limit, total, pages: Math.ceil(total / limit) }
    })
  } catch (e: any) {
    if (e.message === 'UNAUTHORIZED') return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
    if (e.message === 'COMPANY_NOT_FOUND') return NextResponse.json({ error: 'Not Found' }, { status: 404 })
    console.error(e)
    return NextResponse.json({ error: 'Server Error' }, { status: 500 })
  }
}

export async function POST(req: NextRequest) {
  try {
    const { company, user } = await getTenantContext(req)
    if (!hasPermission(user, 'products.create')) {
      return NextResponse.json({ error: 'Forbidden' }, { status: 403 })
    }

    const body = await req.json()
    const data = CreateSchema.parse(body)

    const product = await prisma.product.create({
      data: { ...data, companyId: company.id }
    })

    await writeAuditLog({
      companyId: company.id, userId: user.id,
      action: 'create', entityType: 'Product', entityId: product.id,
      newData: product
    })

    return NextResponse.json(product, { status: 201 })
  } catch (e: any) {
    if (e instanceof z.ZodError) return NextResponse.json({ error: e.errors }, { status: 400 })
    if (e.message === 'UNAUTHORIZED') return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
    console.error(e)
    return NextResponse.json({ error: 'Server Error' }, { status: 500 })
  }
}
```

---

## POS Search API (Performance Critical)

```typescript
// src/app/api/pos/search/route.ts
// Target: < 50ms response time

import { NextRequest, NextResponse } from 'next/server'
import { getTenantContext } from '@/lib/tenant'
import { getPOSProducts, warmPOSCache } from '@/lib/pos-cache'
import { prisma } from '@/lib/prisma'

export async function GET(req: NextRequest) {
  try {
    const { company } = await getTenantContext(req)
    const q = new URL(req.url).searchParams.get('q')?.toLowerCase() || ''

    // 1. Try cache first
    let products = await getPOSProducts(company.id)

    // 2. Cache miss → load from DB and warm cache
    if (products.length === 0) {
      const dbProducts = await prisma.product.findMany({
        where: { companyId: company.id, archivedAt: null },
        include: {
          barcodes: { select: { barcode: true } },
          inventoryBalance: { select: { quantity: true, avgCost: true } }
        },
        take: 2000  // max products per company
      })

      products = dbProducts.map(p => ({
        id: p.id,
        name: p.name,
        categoryId: p.categoryId,
        retailPrice: Number(p.retailPrice),
        wholesalePrice: p.wholesalePrice ? Number(p.wholesalePrice) : null,
        specialPrice: p.specialPrice ? Number(p.specialPrice) : null,
        canSellRetail: p.canSellRetail,
        canSellWholesale: p.canSellWholesale,
        barcodes: p.barcodes.map(b => b.barcode),
        stock: p.inventoryBalance ? Number(p.inventoryBalance.quantity) : 0,
        avgCost: p.inventoryBalance ? Number(p.inventoryBalance.avgCost) : 0,
      }))

      await warmPOSCache(company.id, products)
    }

    // 3. Filter in memory (fast)
    const filtered = q
      ? products.filter(p =>
          p.name.toLowerCase().includes(q) ||
          p.barcodes.some(b => b.includes(q))
        ).slice(0, 20)
      : products.slice(0, 50)

    return NextResponse.json(filtered)
  } catch (e: any) {
    return NextResponse.json({ error: 'Error' }, { status: 500 })
  }
}
```

---

## Sale Creation API (Atomic Transaction)

```typescript
// src/app/api/sales/route.ts

import { NextRequest, NextResponse } from 'next/server'
import { prisma } from '@/lib/prisma'
import { getTenantContext } from '@/lib/tenant'
import { hasPermission } from '@/lib/permissions'
import { resolvePrice } from '@/lib/pricing-engine'
import { processStockOut } from '@/lib/inventory-engine'
import { writeAuditLog } from '@/lib/audit'
import { notificationQueue } from '@/lib/queues'
import { invalidatePOSCache } from '@/lib/pos-cache'
import { z } from 'zod'

const SaleItemSchema = z.object({
  productId: z.string(),
  quantity: z.number().positive(),
  price: z.number().positive(),
})

const CreateSaleSchema = z.object({
  partyId: z.string().optional().nullable(),
  saleType: z.enum(['RETAIL', 'WHOLESALE', 'SPECIAL']).default('RETAIL'),
  items: z.array(SaleItemSchema).min(1),
  discount: z.number().min(0).default(0),
  extraCharges: z.number().min(0).default(0),
  treasuryAccountId: z.string(),
  shiftId: z.string().optional().nullable(),
})

export async function POST(req: NextRequest) {
  try {
    const { company, user } = await getTenantContext(req)
    if (!hasPermission(user, 'sales.create')) {
      return NextResponse.json({ error: 'Forbidden' }, { status: 403 })
    }

    const body = await req.json()
    const data = CreateSaleSchema.parse(body)

    // Validate treasury belongs to company
    const treasury = await prisma.treasuryAccount.findFirst({
      where: { id: data.treasuryAccountId, companyId: company.id, archivedAt: null }
    })
    if (!treasury) return NextResponse.json({ error: 'Invalid treasury account' }, { status: 400 })

    // Validate pricing permissions
    if (data.saleType === 'SPECIAL' && user.role !== 'ADMIN') {
      return NextResponse.json({ error: 'Special price requires ADMIN role' }, { status: 403 })
    }
    if (data.saleType === 'WHOLESALE' && user.role === 'CASHIER') {
      return NextResponse.json({ error: 'Cashier cannot use wholesale price' }, { status: 403 })
    }

    // Atomic transaction
    const sale = await prisma.$transaction(async (tx) => {
      // 1. Calculate totals
      let subtotal = 0
      const itemsData = []

      for (const item of data.items) {
        const product = await tx.product.findFirst({
          where: { id: item.productId, companyId: company.id, archivedAt: null }
        })
        if (!product) throw new Error(`PRODUCT_NOT_FOUND:${item.productId}`)

        const itemTotal = item.price * item.quantity
        subtotal += itemTotal
        itemsData.push({
          productId: item.productId,
          quantity: item.quantity,
          price: item.price,
          total: itemTotal,
        })
      }

      const netTotal = subtotal - data.discount + data.extraCharges

      // 2. Create sale
      const sale = await tx.sale.create({
        data: {
          companyId: company.id,
          partyId: data.partyId,
          saleType: data.saleType,
          subtotal,
          discount: data.discount,
          extraCharges: data.extraCharges,
          netTotal,
          treasuryAccountId: data.treasuryAccountId,
          shiftId: data.shiftId,
          createdById: user.id,
          items: { create: itemsData }
        },
        include: { items: true }
      })

      // 3. Process stock out for each item
      for (const item of data.items) {
        await processStockOut(tx, {
          companyId: company.id,
          productId: item.productId,
          quantity: item.quantity,
          createdById: user.id,
          referenceType: 'sale',
          referenceId: sale.id,
        })
      }

      return sale
    })

    // 4. Async: invalidate POS cache + notify
    await invalidatePOSCache(company.id)
    await notificationQueue.add('sale-created', {
      companyId: company.id,
      saleId: sale.id,
      total: sale.netTotal,
      userId: user.id,
    }, { attempts: 3 })

    // 5. Audit log
    await writeAuditLog({
      companyId: company.id, userId: user.id,
      action: 'create', entityType: 'Sale', entityId: sale.id,
      newData: { total: sale.netTotal, itemCount: sale.items.length }
    })

    return NextResponse.json(sale, { status: 201 })
  } catch (e: any) {
    if (e instanceof z.ZodError) return NextResponse.json({ error: e.errors }, { status: 400 })
    if (e.message?.startsWith('INSUFFICIENT_STOCK')) {
      return NextResponse.json({ error: 'Insufficient stock', detail: e.message }, { status: 422 })
    }
    if (e.message === 'UNAUTHORIZED') return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
    console.error(e)
    return NextResponse.json({ error: 'Server Error' }, { status: 500 })
  }
}
```

---

## Seed File (prisma/seed.ts)

```typescript
import { PrismaClient } from '@prisma/client'
import bcrypt from 'bcryptjs'

const prisma = new PrismaClient()

async function main() {
  console.log('Seeding AYM Trade SaaS...')

  // 1. Default Subscription Plans
  await prisma.plan.upsert({
    where: { id: 'plan_basic' },
    create: { id: 'plan_basic', name: 'Basic', maxBranches: 1, maxUsers: 5, priceMonthly: 299 },
    update: {}
  })
  await prisma.plan.upsert({
    where: { id: 'plan_pro' },
    create: { id: 'plan_pro', name: 'Pro', maxBranches: 3, maxUsers: 20, priceMonthly: 799 },
    update: {}
  })
  await prisma.plan.upsert({
    where: { id: 'plan_enterprise' },
    create: { id: 'plan_enterprise', name: 'Enterprise', maxBranches: 999, maxUsers: 999, priceMonthly: 1999 },
    update: {}
  })

  // 2. Super Admin (COD AYM)
  const superAdminHash = await bcrypt.hash('AYMTrade@2024', 10)
  await prisma.user.upsert({
    where: { id: 'superadmin-cod-aym' },
    create: {
      id: 'superadmin-cod-aym',
      name: 'Super Admin COD AYM',
      phone: '01000000000',
      passwordHash: superAdminHash,
      role: 'SUPERADMIN',
      isActive: true,
    },
    update: {}
  })

  // 3. Demo Company (for testing)
  const demoCompany = await prisma.company.upsert({
    where: { slug: 'demo' },
    create: {
      name: 'شركة التجربة',
      slug: 'demo',
      planId: 'plan_pro',
      isActive: true,
    },
    update: {}
  })

  // 4. Demo Branch
  const demoBranch = await prisma.branch.upsert({
    where: { id: 'demo-branch-main' },
    create: {
      id: 'demo-branch-main',
      companyId: demoCompany.id,
      name: 'الفرع الرئيسي',
      isDefault: true,
    },
    update: {}
  })

  // 5. Demo Admin User
  const adminHash = await bcrypt.hash('Admin@1234', 10)
  await prisma.user.upsert({
    where: { id: 'demo-admin-1' },
    create: {
      id: 'demo-admin-1',
      companyId: demoCompany.id,
      branchId: demoBranch.id,
      name: 'مدير التجربة',
      phone: '01111111111',
      passwordHash: adminHash,
      role: 'ADMIN',
      isActive: true,
    },
    update: {}
  })

  // 6. Demo Treasury
  const cashType = await prisma.treasuryType.upsert({
    where: { id: 'demo-tt-cash' },
    create: { id: 'demo-tt-cash', companyId: demoCompany.id, name: 'نقدي' },
    update: {}
  })
  await prisma.treasuryAccount.upsert({
    where: { id: 'demo-ta-main' },
    create: {
      id: 'demo-ta-main',
      companyId: demoCompany.id,
      branchId: demoBranch.id,
      typeId: cashType.id,
      name: 'الخزنة الرئيسية',
      isDefault: true,
    },
    update: {}
  })

  // 7. Demo Categories
  const categories = ['خردة', 'توريدات', 'بقالة', 'كيماويات', 'أخرى']
  for (const catName of categories) {
    await prisma.category.create({
      data: { companyId: demoCompany.id, name: catName }
    }).catch(() => {}) // ignore if exists
  }

  // 8. Demo Expense Categories
  const expCats = ['رواتب', 'إيجار', 'كهرباء', 'مياه', 'نقل', 'أخرى']
  for (const catName of expCats) {
    await prisma.expenseCategory.create({
      data: { companyId: demoCompany.id, name: catName }
    }).catch(() => {})
  }

  console.log('✅ Seed complete!')
  console.log('Super Admin — Phone: 01000000000 / Pass: AYMTrade@2024')
  console.log('Demo Admin  — demo.aymtrade.com — Phone: 01111111111 / Pass: Admin@1234')
}

main()
  .catch(console.error)
  .finally(() => prisma.$disconnect())
```

---

## Company Provisioning (Super Admin creates new company)

```typescript
// src/app/api/superadmin/companies/route.ts
// POST → creates company + default branch + treasury + admin user

import { NextRequest, NextResponse } from 'next/server'
import { prisma } from '@/lib/prisma'
import { getSuperAdminContext } from '@/lib/tenant'
import bcrypt from 'bcryptjs'
import { z } from 'zod'

const CreateCompanySchema = z.object({
  name: z.string().min(2),
  slug: z.string().min(2).regex(/^[a-z0-9-]+$/, 'Slug must be lowercase alphanumeric with hyphens'),
  planId: z.string().optional(),
  adminPhone: z.string().min(10),
  adminName: z.string().min(2),
  adminPassword: z.string().min(8),
})

export async function POST(req: NextRequest) {
  try {
    const superAdmin = await getSuperAdminContext(req) // verifies SUPERADMIN role
    const body = await req.json()
    const data = CreateCompanySchema.parse(body)

    // Check slug uniqueness
    const exists = await prisma.company.findUnique({ where: { slug: data.slug } })
    if (exists) return NextResponse.json({ error: 'Slug already taken' }, { status: 409 })

    const passwordHash = await bcrypt.hash(data.adminPassword, 10)

    const company = await prisma.$transaction(async (tx) => {
      // 1. Create company
      const company = await tx.company.create({
        data: {
          name: data.name,
          slug: data.slug,
          planId: data.planId,
          isActive: true,
        }
      })

      // 2. Create default branch
      const branch = await tx.branch.create({
        data: { companyId: company.id, name: 'الفرع الرئيسي', isDefault: true }
      })

      // 3. Create admin user
      await tx.user.create({
        data: {
          companyId: company.id,
          branchId: branch.id,
          name: data.adminName,
          phone: data.adminPhone,
          passwordHash,
          role: 'ADMIN',
          isActive: true,
        }
      })

      // 4. Default treasury type + account
      const cashType = await tx.treasuryType.create({
        data: { companyId: company.id, name: 'نقدي' }
      })
      await tx.treasuryAccount.create({
        data: {
          companyId: company.id,
          branchId: branch.id,
          typeId: cashType.id,
          name: 'الخزنة الرئيسية',
          isDefault: true,
        }
      })

      // 5. Default categories
      for (const name of ['خردة', 'توريدات', 'بقالة', 'أخرى']) {
        await tx.category.create({ data: { companyId: company.id, name } })
      }
      for (const name of ['رواتب', 'إيجار', 'كهرباء', 'أخرى']) {
        await tx.expenseCategory.create({ data: { companyId: company.id, name } })
      }

      return company
    })

    return NextResponse.json({
      ...company,
      url: `https://${company.slug}.${process.env.ROOT_DOMAIN}`,
      adminPhone: data.adminPhone,
    }, { status: 201 })
  } catch (e: any) {
    if (e instanceof z.ZodError) return NextResponse.json({ error: e.errors }, { status: 400 })
    console.error(e)
    return NextResponse.json({ error: 'Server Error' }, { status: 500 })
  }
}
```

---

## POS Screen Component Structure (src/components/pos/POSScreen.tsx)

```typescript
'use client'
// Performance rules:
// - useCallback for all handlers
// - useMemo for filtered products
// - Debounce search (150ms)
// - No re-renders on unrelated state changes
// - Keyboard shortcuts: F2=search, F4=checkout, ESC=clear, F9=hold

import { useEffect, useCallback, useMemo } from 'react'
import { useCartStore } from '@/store/cart.store'
import { usePOSStore } from '@/store/pos.store'
import { SearchBar } from './SearchBar'
import { CategoryPanel } from './CategoryPanel'
import { ProductGrid } from './ProductGrid'
import { CartPanel } from './CartPanel'
import { PaymentOverlay } from './PaymentOverlay'

export function POSScreen() {
  const { isCheckingOut } = usePOSStore()

  // Keyboard shortcuts
  useEffect(() => {
    const handler = (e: KeyboardEvent) => {
      if (e.key === 'F2') { e.preventDefault(); /* focus search */ }
      if (e.key === 'F4') { e.preventDefault(); /* open checkout */ }
      if (e.key === 'Escape') { e.preventDefault(); /* clear/back */ }
    }
    window.addEventListener('keydown', handler)
    return () => window.removeEventListener('keydown', handler)
  }, [])

  return (
    <div className="h-screen flex flex-col bg-gray-50" dir="rtl">
      {/* Top: Search */}
      <div className="p-2 bg-white border-b shadow-sm">
        <SearchBar />
      </div>

      {/* Main: Categories + Products + Cart */}
      <div className="flex-1 flex overflow-hidden">
        {/* Categories sidebar (RTL: right side) */}
        <div className="w-40 bg-white border-s overflow-y-auto">
          <CategoryPanel />
        </div>

        {/* Products grid */}
        <div className="flex-1 overflow-y-auto p-2">
          <ProductGrid />
        </div>

        {/* Cart panel */}
        <div className="w-80 bg-white border-s flex flex-col">
          <CartPanel />
        </div>
      </div>

      {/* Payment overlay */}
      {isCheckingOut && <PaymentOverlay />}
    </div>
  )
}
```

---

## Worker Entry Point (src/lib/workers/worker.ts)

```typescript
import { Worker } from 'bullmq'
import { redis } from '../redis'

// Notification worker
const notificationWorker = new Worker('notifications', async (job) => {
  const { companyId, saleId, total } = job.data

  if (job.name === 'sale-created') {
    // Get company telegram token
    const { prisma } = await import('../prisma')
    const company = await prisma.company.findUnique({
      where: { id: companyId },
      select: { telegramBotToken: true, name: true }
    })
    if (!company?.telegramBotToken) return

    const { sendTelegram } = await import('../integrations/telegram')
    await sendTelegram(company.telegramBotToken, `
🛒 عملية بيع جديدة
المبلغ: ${total} جنيه
    `.trim())
  }
}, { connection: redis, concurrency: 5 })

// Report worker
const reportWorker = new Worker('reports', async (job) => {
  if (job.name === 'daily-report') {
    // Generate and cache daily report
  }
}, { connection: redis })

console.log('✅ AYM Trade workers running...')

process.on('SIGTERM', async () => {
  await notificationWorker.close()
  await reportWorker.close()
})
```

---

## Root Layout (src/app/layout.tsx)

```typescript
import type { Metadata } from 'next'
import { Cairo } from 'next/font/google'
import './globals.css'

const cairo = Cairo({
  subsets: ['arabic', 'latin'],
  weight: ['300', '400', '500', '600', '700'],
  variable: '--font-cairo',
})

export const metadata: Metadata = {
  title: 'AYM Trade',
  description: 'نظام إدارة تجاري متكامل',
  manifest: '/manifest.json',
}

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="ar" dir="rtl" className={cairo.variable}>
      <body className="font-sans antialiased bg-gray-50 text-gray-900">
        {children}
      </body>
    </html>
  )
}
```

---

## Health Check Route (src/app/api/health/route.ts)

```typescript
import { NextResponse } from 'next/server'
import { prisma } from '@/lib/prisma'
import { redis } from '@/lib/redis'

export async function GET() {
  const checks = {
    status: 'ok',
    timestamp: new Date().toISOString(),
    db: 'unknown',
    redis: 'unknown',
  }

  try {
    await prisma.$queryRaw`SELECT 1`
    checks.db = 'ok'
  } catch {
    checks.db = 'error'
    checks.status = 'degraded'
  }

  try {
    await redis.ping()
    checks.redis = 'ok'
  } catch {
    checks.redis = 'error'
    checks.status = 'degraded'
  }

  return NextResponse.json(checks, {
    status: checks.status === 'ok' ? 200 : 503
  })
}
```

---

## Encryption (src/lib/encryption.ts)

```typescript
import { createCipheriv, createDecipheriv, randomBytes } from 'crypto'

const ALGO = 'aes-256-gcm'
const KEY = Buffer.from(process.env.ENCRYPTION_KEY || '', 'base64')

export function encrypt(text: string): string {
  const iv = randomBytes(12)
  const cipher = createCipheriv(ALGO, KEY, iv)
  const encrypted = Buffer.concat([cipher.update(text, 'utf8'), cipher.final()])
  const tag = cipher.getAuthTag()
  return `${iv.toString('hex')}:${tag.toString('hex')}:${encrypted.toString('hex')}`
}

export function decrypt(data: string): string {
  const [ivHex, tagHex, encHex] = data.split(':')
  const decipher = createDecipheriv(ALGO, KEY, Buffer.from(ivHex, 'hex'))
  decipher.setAuthTag(Buffer.from(tagHex, 'hex'))
  return Buffer.concat([
    decipher.update(Buffer.from(encHex, 'hex')),
    decipher.final()
  ]).toString('utf8')
}
```

---

## Audit Log Writer (src/lib/audit.ts)

```typescript
import { prisma } from './prisma'

export async function writeAuditLog(params: {
  companyId: string
  userId?: string
  action: 'create' | 'update' | 'archive'
  entityType: string
  entityId: string
  oldData?: object
  newData?: object
}) {
  try {
    await prisma.auditLog.create({
      data: {
        companyId: params.companyId,
        userId: params.userId,
        action: params.action,
        entityType: params.entityType,
        entityId: params.entityId,
        oldData: params.oldData as any,
        newData: params.newData as any,
      }
    })
  } catch (e) {
    // Audit log failure should never break the main flow
    console.error('Audit log failed:', e)
  }
}
```

---

## .env.example

```bash
# AYM Trade SaaS — Environment Variables

DATABASE_URL=postgresql://aymtrade_user:PASSWORD@localhost:5432/aymtrade_db
DIRECT_URL=postgresql://aymtrade_user:PASSWORD@localhost:5432/aymtrade_db

AUTH_SECRET=your-secret-here-32-chars-minimum
ENCRYPTION_KEY=your-base64-32-byte-key

ROOT_DOMAIN=aymtrade.com
NEXT_PUBLIC_ROOT_DOMAIN=aymtrade.com
NEXT_PUBLIC_APP_NAME=AYM Trade
NEXT_PUBLIC_APP_URL=https://aymtrade.com

REDIS_URL=redis://:password@localhost:6379

# Optional
TELEGRAM_BOT_TOKEN=
NODE_ENV=production
```
