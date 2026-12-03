# تهيئة صلاحية مدير النظام ونشر الدوال الخلفية (Admin Bootstrap & Backend Deployment Guide)

> **تحذير أمني:** لا يجوز تضمين مفاتيح Service Account أو كلمات مرور إدارية أو تعيين Custom Claims من داخل تطبيق Flutter نفسه. يتم منح صلاحية `role: 'admin'` عبر بيئة المشغّل الموثوقة فقط.

## 1. نشر قواعد Firestore والدوال الخلفية للإنتاج (عند اعتماد التشغيل الفعلي)

```bash
npm ci --prefix functions
firebase deploy --only firestore:rules,functions --project liqaa-app-49f38
```

## 2. منح صلاحية مدير النظام (`admin`) لأول مشغّل موثوق

1. أنشئ حساب المشغّل أولاً عبر Firebase Authentication Console أو عبر شاشة التسجيل ثم حدّد بريده الإلكتروني.
2. نزّل مفتاح حساب الخدمة (Service Account JSON) في مسار محلي خارج المستودع واضبط متغير البيئة:
   ```powershell
   $env:GOOGLE_APPLICATION_CREDENTIALS = "C:\secure-ops\liqaa-admin-sa.json"
   node tools/firebase/bootstrap_admin.mjs operator@yourdomain.com
   ```
3. بعد تسجيل دخول المشغّل في التطبيق وتحديث الرمز (`getIdTokenResult(true)`), يفتح المسار `/admin/specialists` تلقائياً لمراجعة طلبات الأخصائيين واعتمادها أو رفضها أو دعوة أخصائيين جدد.
