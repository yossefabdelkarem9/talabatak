# التشغيل والبناء

## المتطلبات

- Flutter **3.44.1 أو أحدث** (Dart 3.12+). الـ`pubspec.lock` الحالي متولد بإصدار أحدث من 3.44.1: على 3.44.1 بيشتغل `flutter pub get` وبيغيّر 5 حزم، لكن `--enforce-lockfile` بيفشل. ثبّتوا إصدار واحد للفريق.
- Java 17+ وAndroid SDK 36. لـiOS: ‏Mac وXcode 26+.
- Firebase CLI للـEmulator.

## التشغيل

```bash
flutter pub get
```

على الـEmulator (الافتراضي). **ملاحظة:** إعداد الـEmulator والقواعد مش موجودين في الريبو لسه (المرحلة 2)، فلازم يتجهزوا الأول:

```bash
flutter run
```

على Firebase الحقيقي. بيكتب بيانات حقيقية:

```bash
flutter run --dart-define=FIREBASE_MODE=live
```

لموبايل حقيقي مع Emulator على الكمبيوتر:

```bash
flutter run --dart-define=FIREBASE_EMULATOR_HOST=<عنوان-الكمبيوتر-على-الشبكة>
```

## الفحص والاختبار

```bash
flutter analyze
```

```bash
flutter test test/unit test/integration test/widget_test.dart
```

⚠️ **ماتشغلش `flutter test` من غير تحديد مسارات**: ‏`test/seed_test.dart` بينده سكربت بيكتب بيانات بإعدادات Firebase الحقيقية (B-41).

اختبارات الأخطاء المعروفة. الفشل هنا معناه إن الخطأ لسه موجود:

```bash
flutter test docs/repro_tests
```

## بناء الإصدار

```bash
flutter build appbundle --release --dart-define=FIREBASE_MODE=live
```

من غير `FIREBASE_MODE=live` التطبيق هيحاول يتصل بـEmulator محلي. والنسخة دي **ماتترفعش** على المتجر قبل المرحلة 4.

## حاجات تاخد بالك منها

- `dependency_overrides` مثبتة على `path_provider_android` و`path_provider_foundation` بسبب مسار Flutter فيه مسافة على Windows. الأفضل نقل Flutter لمسار من غير مسافات وشيلها.
- ملفات الـmocks متولدة: `dart run build_runner build --delete-conflicting-outputs`.
- الـkeystore و`key.properties` ممنوع يدخلوا Git.
