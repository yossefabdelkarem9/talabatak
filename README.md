# طلباتك

تطبيق توصيل طلبات بـ Flutter وFirebase. **تطبيق واحد لأربع أدوار:** عميل، متجر، سائق، وأدمن. كل واحد بعد تسجيل الدخول يفتح على صفحاته هو.

**الحالة:** النسخة المحلية شغالة بالكامل. النشر على المتاجر لسه محتاج خطوات من صاحب المشروع. التفاصيل في [docs/STATUS.md](docs/STATUS.md).

## تشغيل سريع

المطلوب على الكمبيوتر: [Node.js 22](https://nodejs.org) و[Java 21](https://adoptium.net).

على Windows افتح الملف `start-local.bat` بدبل كليك. على Mac أو Linux:

```bash
./start-local.sh
```

هتظهر رسالة `The local server is ready` ومعاها عنوان الكمبيوتر. ثبّت الـAPK على الموبايل، وخليه على نفس الواي فاي، وافتح التطبيق واضغط «بحث تلقائي».

كلمة مرور كل الحسابات التجريبية: `Test@1234`

| الدور | البريد |
|---|---|
| عميل | `customer@talabatak.test`، `customer2@talabatak.test` |
| سائق | `driver@talabatak.test`، `driver2@talabatak.test` |
| متجر | `store1@talabatak.test` لحد `store138@talabatak.test` ([مين كل متجر](docs/TAMA_STORES.md)) |
| أدمن | `admin@talabatak.test` |

## التوثيق

الفهرس الكامل في [docs/README.md](docs/README.md).
