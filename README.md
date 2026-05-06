# AYM Trade SaaS — Claude Code Instructions
# كيفية استخدام الملفات دي مع Claude Code

---

## الملفات اللي هتبعتها لـ Claude Code

| الملف | الغرض |
|---|---|
| `CLAUDE.md` | ⭐ التعليمات الرئيسية — اقرأه أول حاجة |
| `SPEC.md` | الكود الفعلي + الـ patterns + seed files |
| `tree.md` | هيكل المشروع الكامل |
| `deploy.sh` | سكريبت الـ deployment لـ production |

---

## طريقة الاستخدام مع Claude Code

### الطريقة الأمثل:

```bash
# 1. أنشئ مجلد المشروع
mkdir aymtrade && cd aymtrade

# 2. انسخ الملفات الأربعة هنا
cp CLAUDE.md SPEC.md tree.md deploy.sh ./

# 3. شغّل Claude Code
claude

# 4. قوله (paste ده):
```

**أول message ترسله لـ Claude Code:**

```
اقرأ ملف CLAUDE.md و SPEC.md و tree.md كلهم قبل أي حاجة.

المطلوب منك:
1. ابني المشروع الكامل AYM Trade SaaS ERP
2. اتبع tree.md لهيكل المجلدات والملفات بالضبط
3. اتبع CLAUDE.md لكل القواعد والـ patterns
4. اتبع SPEC.md للكود الفعلي والـ schemas
5. لا تسألني عن أي حاجة — خذ قرارات بنفسك
6. لو في أي ambiguity، اختار الأبسط والأسرع

ابدأ بالترتيب:
1. package.json + next.config.ts + tsconfig.json + tailwind.config.ts
2. prisma/schema.prisma (كامل)
3. prisma/seed.ts
4. middleware.ts (tenant resolver)
5. src/lib/ (كل الـ core libraries)
6. src/app/api/ (كل الـ API routes)
7. src/components/ (UI components)
8. src/app/ (pages)
9. src/store/ (Zustand stores)
10. public/manifest.json

اشتغل بدون توقف وبدون أسئلة.
```

---

## ملاحظات مهمة

### لو Claude Code وقف وسألك:
قوله: **"خذ قرار بنفسك واكمل"**

### لو في type error:
قوله: **"صلح الـ type error واكمل بدون ما توقف"**

### لو نسي حاجة من الـ tree:
قوله: **"راجع tree.md وكمل الملفات الناقصة"**

### ترتيب الأولويات لو الوقت ضيق:
1. Schema + Middleware + Auth (لازم)
2. POS API + Sale API (الأهم)
3. Inventory Engine + Pricing Engine
4. UI Pages
5. Reports + Notifications (آخر حاجة)

---

## بعد ما Claude Code يخلص — Test Checklist

```bash
# 1. Install dependencies
npm install

# 2. Generate Prisma
npx prisma generate

# 3. Push schema (local dev)
DATABASE_URL="postgresql://..." npx prisma db push

# 4. Seed
npx prisma db seed

# 5. Run
npm run dev

# 6. Test super admin
# اذهب لـ: localhost:3000
# Login: Phone: 01000000000 / Pass: AYMTrade@2024

# 7. Test tenant
# اضف في /etc/hosts:
# 127.0.0.1 demo.localhost
# اذهب لـ: demo.localhost:3000
# Login: Phone: 01111111111 / Pass: Admin@1234

# 8. Test POS
# اذهب لـ: demo.localhost:3000/pos
# يفتح في < 1 ثانية ✓
```

---

## Production Deploy

```bash
# نقل الملفات للسيرفر
scp -r ./aymtrade/ root@SERVER_IP:/opt/aymtrade/
scp deploy.sh root@SERVER_IP:/opt/aymtrade/

# على السيرفر
cd /opt/aymtrade
sudo bash deploy.sh --fresh

# بعد كده: configure CyberPanel wildcard subdomain
# *.aymtrade.com → 127.0.0.1:3000
```

---

## Architecture Summary

```
aymtrade.com           → Landing page (COD AYM marketing)
admin.aymtrade.com     → Super Admin panel (COD AYM internal)
demo.aymtrade.com      → Demo company tenant
acme.aymtrade.com      → "ACME Corp" tenant
xyz.aymtrade.com       → "XYZ Trading" tenant
...
```

كل شركة:
- نفس الـ codebase
- نفس الـ database (مع `company_id` isolation)
- subdomain خاص بيها
- admin مستقل
- بيانات معزولة تمامًا

---

*COD AYM — AYM Trade SaaS ERP*
