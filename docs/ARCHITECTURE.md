# هيكل المشروع

تطبيق Flutter واحد فيه أربع أدوار. حوالي 25,700 سطر Dart تحت `lib/`.

## الطبقات

```
lib/
├── main.dart          نقطة البداية وتسجيل الـproviders
├── firebase_options.dart
├── core/              env، di، router، theme، errors، cache، logger، validators
├── domain/            entities وواجهات repositories وusecases (من غير Firebase)
├── data/              models وتنفيذ repositories وservices
├── presentation/      providers وscreens وwidgets
└── l10n/              ترجمة متولدة ومش مستخدمة لسه
```

المسار الطبيعي: `Screen → Provider → UseCase → Repository → Service → Firebase`. النتايج بترجع `Either<Failure, T>` والحالات sealed classes.

**استثناء مهم:** شاشات التاجر والسائق والأدمن، والخريطة الحية عند العميل، بتكلم `FirebaseFirestore.instance` مباشرة. عشان كده صعب اختبارها، ومنطق الطلب متوزع. الأفضل نقلها لنفس الطبقات أثناء المرحلة 2 و3.

## التقنيات

| الغرض | المكتبة |
|---|---|
| الحالة | `provider` |
| حقن الاعتماديات | `get_it` (`core/di/service_locator.dart`) |
| التنقل | `go_router` 14 |
| الـBackend | Firebase: Auth، Firestore، Storage، Messaging، Analytics، Crashlytics |
| الخرائط | `flutter_map` + OpenStreetMap، ‏`geolocator`، `geocoding` |
| التخزين المحلي | `shared_preferences` (السلة، كاش الأقسام والمحلات) |

## بداية التشغيل

1. `main()` يحدد البيئة، ثم `FirebaseService.initialize()` يختار Emulator أو live.
2. `setupServiceLocator()` يسجل كل حاجة.
3. التوجيه يبدأ من `/` (Splash) اللي بينده `AuthProvider.initialize()` ثم `RoleResolver`.
4. `RouteGuard` يقرر الشاشة مع كل تغيير حالة.

## حالات الدخول والتوجيه

| الحالة | الوجهة |
|---|---|
| Initial / Loading | `/` |
| Unauthenticated | `/onboarding` أو مسارات `/auth/*` |
| OtpSent | `/auth/otp` |
| Authenticated والإيميل غير موثق | شاشة التوثيق |
| Authenticated والاسم ناقص | إكمال الملف |
| Authenticated | حسب الدور |
| Error | `/auth/login` |

## تحديد الدور (`core/services/role_resolver.dart`)

بالترتيب: claim اسمه `admin` ← محل فيه `ownerUid` = المستخدم ← مستند `drivers/{uid}` ← عميل.

حقل `users.role` **مابيستخدمش** في تحديد الدور. والتوجيه في التطبيق مش حماية: الحماية الحقيقية لازم تبقى في قواعد Firestore.

| الدور | المسار |
|---|---|
| عميل | `/home` |
| تاجر | `/merchant` |
| سائق | `/driver` و`/driver/history` |
| أدمن | `/admin` |

## البيئات

| `FIREBASE_MODE` | المشروع |
|---|---|
| `emulator` (**الافتراضي**) | `demo-talabatak`: Auth 9099، Firestore 8080، Storage 9199 |
| `live` | `talabatk-v3x` |

`firebase_options.dart` لـmacOS وWindows بيشاور على مشروع مختلف (`talabatk-f69de`). و`AppEnv.projectId` و`apiBaseUrl` فيهم قيم مش مستخدمة ومش مطابقة للمشروع.
