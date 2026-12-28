# توثيق مشروع «طلباتك»

| الملف | بيجاوب على إيه |
|---|---|
| [STATUS.md](STATUS.md) | المشروع واقف فين؟ إيه شغال وإيه لأ، ونتايج الفحص الفعلية |
| [BUGS.md](BUGS.md) | كل خطأ معروف: مكانه، تأثيره، وطريقة إصلاحه |
| [ROADMAP.md](ROADMAP.md) | الخطوات بالترتيب لحد النشر على Google Play وApp Store |
| [ARCHITECTURE.md](ARCHITECTURE.md) | الكود متقسم إزاي، والدخول والأدوار والتوجيه |
| [DATA_MODEL.md](DATA_MODEL.md) | مجموعات Firestore وحقولها، دورة الطلب، الفهارس، ومتطلبات قواعد الأمان |
| [DEVELOPMENT.md](DEVELOPMENT.md) | التشغيل والبناء والاختبار |
| [repro_tests/](repro_tests/) | اختبارات بتعيد إنتاج الأخطاء المؤكدة |

ابدأ بـ STATUS ثم ROADMAP. لما خطأ يتصلّح، علّم عليه في BUGS وانقل اختباره إلى `test/`.
