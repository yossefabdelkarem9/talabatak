# سجل الأخطاء

**الدليل:**
🔴 **مثبت** = اتعاد إنتاجه بتشغيل كود التطبيق ([repro_tests](repro_tests/)) ·
📖 **من الكود** = واضح من القراءة ولسه ماتشغلش ·
❔ **محتاج تأكيد** على جهاز أو على Firebase الحقيقي

## حرج: يمنع النشر

| # | المشكلة | المكان | الدليل | الإصلاح |
|---|---|---|---|---|
| B-01 | بعد تسجيل الدخول الدور مابيتحددش، فالتاجر والسائق والأدمن بيدخلوا على تطبيق العميل لحد ما يعيدوا فتح التطبيق | `splash_screen.dart:108-129`، هو المكان الوحيد اللي بينده `RoleResolver` وقبل ما الدخول يخلص | 🔴 | تحديد الدور جوه `AuthProvider` مع كل `AuthAuthenticated` |
| B-02 | زر «لقد قمت بالتوثيق» مابيعملش حاجة. بينده `initialize()` اللي بيتجاهل أي نداء تاني | `verify_email_screen.dart:139`، `auth_provider.dart` | 🔴 | دالة `refreshUser()` بتعمل `reload()` وتبعت الحالة الجديدة |
| B-03 | حفظ أو تعديل الملف بيرجّع مستخدم الإيميل لشاشة التوثيق، ومع B-02 بيعلق | `auth_repository_impl.dart` (`updateProfile`)، `user_model.dart:46` | 🔴 | ضم `emailVerified` من Firebase Auth للنتيجة |
| B-04 | قبول التاجر وتحضيره ورفضه مابيوصلوش للعميل: بيتحدث `sub_orders` بس والعميل بيقرا `orders` | `merchant_hub_screen.dart` (`_updateOrderStatus`) | 📖 | Cloud Function تحسب حالة الطلب الأب |
| B-05 | إلغاء العميل مابيوصلش للتاجر ولا السائق، وممكن يلغي طلب اتسلّم. الزر مخفي، بس مفيش حماية في الكود ولا القاعدة | `firestore_order_repository.dart` (`cancelOrder`) | 🔴 | Transaction بتتأكد من الحالة وتلغي الطلبات الفرعية |
| B-06 | سحب الخريطة بيحرك الدبوس على الشاشة، لكن الإحداثيات المحفوظة مابتتغيرش، فالطلب بيروح مكان غلط. والضغط على نقطة بيختارها من غير ما الدبوس يروح لها | `map_picker_screen.dart:280-292`، مفيش `onPositionChanged` | 🔴 | الاختيار من مركز الخريطة عند نهاية الحركة |
| B-07 | صفحة المحل بتتحول لتحميل لا نهائي لو أي محل ظاهر في القايمة اتحدّث وهي مفتوحة | `restaurant_provider.dart`، حالة واحدة مشتركة للقايمة والتفاصيل والبحث | 🔴 | فصل الحالات الثلاث |
| B-08 | مفيش `firestore.rules` ولا `storage.rules` في الريبو. لو المنشور مفتوح، أي حد يقدر يقرا أرقام العملاء ويغيّر الأسعار والأدوار | جذر المشروع | ❔ | قواعد حسب [DATA_MODEL](DATA_MODEL.md) مع اختبارات على الـEmulator |
| B-09 | الأسعار والإجمالي ورسوم التوصيل بتتحسب وتتكتب من الموبايل | `checkout_screen.dart:51`، `firestore_order_repository.dart` | 📖 | إنشاء الطلب من Cloud Function بتقرا الأسعار بنفسها |
| B-10 | نسخة الإصدار بتتصل بـEmulator محلي لو نسيت `--dart-define=FIREBASE_MODE=live` | `app_env.dart` (`firebaseMode`) | 📖 | الإصدار يبقى `live` تلقائي، أو البناء يفشل |
| B-11 | المعرّف `com.example.talabatk` مرفوض على Google Play، والتوقيع بمفتاح debug | `android/app/build.gradle.kts` | 📖 | معرّف نهائي وkeystore |
| B-12 | الحظر والإيقاف مالهمش أثر: الأدمن بيكتب `isBanned` والتطبيق بيقرا `isBlocked`؛ وبيكتب `isActive` للتاجر والعملاء بيفلتروا بـ`isApproved`؛ و`isActive` للسائق مابيتقراش | `users_tab.dart:33`، `merchants_tab.dart:31`، `drivers_tab.dart:31` | 📖 | توحيد الحقول وتطبيقها في القواعد |
| B-13 | في طلب من أكتر من محل، تسليم جزء واحد بيعلّم الطلب كله «تم التوصيل» | `driver_orders_screen.dart:406-430` | 📖 | حساب الحالة من كل الأجزاء، أو محل واحد لكل طلب |
| B-14 | الأذونات ناقصة. أندرويد: مفيش موقع ولا `<queries>` للاتصال والروابط. iOS: مفيش وصف للموقع والكاميرا والصور، وده بيقفل التطبيق عند الطلب | `AndroidManifest.xml`، `ios/Runner/Info.plist` | 📖 | إضافتها |
| B-15 | العنوان المحفوظ مابيتحملش إلا لو المستخدم فتح شاشة العناوين، فإتمام الطلب بيقول «لا يوجد عنوان محدد» | `addresses_screen.dart:48`، المكان الوحيد لـ`initialize` | 🔴 | تحميله بعد الدخول |

## مهم: يتصلّح قبل النشر

| # | المشكلة | المكان | الدليل |
|---|---|---|---|
| B-16 | طلب استعادة كلمة المرور بيرمي المستخدم على Onboarding من غير رسالة نجاح | `auth_provider.dart` (`sendPasswordResetEmail`) + `route_guard.dart` | 🔴 |
| B-17 | زر الرجوع في «نسيت كلمة المرور» بيرمي `GoError`، وفي الدخول بالموبايل بيكسر الـNavigator | `unified_auth_screen.dart:239,255`: `go` بدل `push` | 🔴 |
| B-18 | كل `AuthLoading` بينقل لـSplash، فالمدخلات بتضيع؛ وكود OTP غلط بيرجّع لأول شاشة الدخول | `route_guard.dart` | 📖 |
| B-19 | السلة بتفضل بعد تسجيل الخروج وتظهر للمستخدم اللي بعده | `cart_provider.dart` | 🔴 |
| B-20 | ممكن تطلب من محل مغلق أو تحت الحد الأدنى | `restaurant_details_screen.dart:279`، `checkout_screen.dart:25` | 🔴 |
| B-21 | التوصيل ثابت 15 ج.م في كل مكان مع إن صفحة المحل بتعرض رسومه الحقيقية | `cart_provider.dart:91`، `firestore_order_repository.dart:109`، `driver_history_screen.dart:69` | 🔴 |
| B-22 | الطلب بيقرا بيانات المحل من `restaurants` القديمة بدل `merchants`، فالسائق بيشوف معرّف بدل الاسم والإحداثيات صفر | `firestore_order_repository.dart:79` | 🔴 |
| B-23 | لو إنشاء الطلب فشل مابيظهرش أي رسالة. ومن غير نت الـ`commit` ممكن يستنى للأبد | `checkout_screen.dart:68-77` | 🔴 / ❔ |
| B-24 | العنوان في الطلب `addressLine1` بس؛ العمارة والدور والشقة والعلامة المميزة والتعليمات مابيوصلوش للسائق | `checkout_screen.dart:57` | 📖 |
| B-25 | إلغاء الخصم وتغيير القسم أو الصورة مابيطبقوش لو المنتج فيه `discountPrice` أو `category` أو `images` | `menu_item_model.dart` (`toFirestore`) | 🔴 |
| B-26 | «إيرادات اليوم» = كل الطلبات من البداية + رسوم التوصيل | `merchant_hub_logic.dart:12` | 📖 |
| B-27 | تحقق أندرويد التلقائي بيسيب المستخدم على تحميل لا نهائي | `auth_service.dart:116`، `auth_provider.dart:206` | 📖 |
| B-28 | فتح التطبيق من غير نت ممكن يعتبر المستخدم خارج | `auth_service.dart` (`restoreSession`) | ❔ |
| B-29 | الحظر بيتفحص لحظة الدخول بس، مش عند استعادة الجلسة | `auth_repository_impl.dart:232` | 📖 |
| B-30 | أخطاء الـstreams بتتبلع، لأن القيمة الراجعة من `handleError` بتتجاهل، فالشاشة بتفضل تحمّل | `firestore_service.dart:166,189,268`، `firestore_order_repository.dart:150,167`، `address_repository_impl.dart:216` | 📖 |
| B-31 | انقطاع النت بيرمي `TypeError` بسبب `as FirestoreFailure` | `firestore_service.dart` (9 أماكن) | 📖 |
| B-32 | الإشعارات مش موصولة: `initNotificationsForUser` محدش بينده عليها، التوكن مابيتشالش عند الخروج، ومفيش جهة بتبعت | `service_locator.dart:410` | 📖 |
| B-33 | تتبع السائق بينتهي بعد 30 ثانية ثبات من غير معالجة خطأ، ومابيشتغلش في الخلفية | `driver_orders_screen.dart:52-67` | 📖 |
| B-34 | كل تحديث موقع بيرجّع السائق «متاح» حتى وهو بيوصّل | `driver_orders_screen.dart:65` | 📖 |
| B-35 | لو فيه عرضين أو أكتر النوافذ بتتراكم وتتكرر، وبتفضل مفتوحة بعد ما سائق تاني ياخد الطلب | `driver_orders_screen.dart:205-216` | 📖 |
| B-36 | `driverUnavailable` طريق مسدود: الطلب بيخرج من قايمة السائقين ومابيرجعش | `driver_orders_screen.dart:345` | 📖 |
| B-37 | حذف الحساب بيسيب بيانات Firestore والصور، ومفيش إعادة تحقق لو الدخول قديم | `auth_service.dart` (`deleteAccount`) | 📖 |
| B-38 | البحث بينزّل كل المحلات ومنها غير المعتمدة | `restaurant_repository_impl.dart` (`searchRestaurants`) | 🔴 |
| B-39 | فتح وقفل المحل بيحدّث `restaurants/{id}` كمان وبيرمي خطأ لو مش موجود | `merchant_hub_screen.dart:37` | 📖 |
| B-40 | الأدمن بيلغي أو يعيد إسناد `sub_orders` بس، فالعميل مابيعرفش | `orders_tab.dart` | 📖 |
| B-41 | سكربت البيانات بيكتب في `restaurants/*/menu_items` والتطبيق بيقرا `merchants/*/products`. و`test/seed_test.dart` بينده السكربت ده **بإعدادات Firebase الحقيقية** | `scripts/seed_firestore.dart:73-81`، `test/seed_test.dart` | 📖 |

## متوسط وبسيط

| # | المشكلة | المكان | الدليل |
|---|---|---|---|
| B-42 | كارت المحل بيخرج 16 بكسل عن الحدود في كل المقاسات المجربة، وصفحة المحل على العرض الصغير (320، وبفرق طفيف 360) | `restaurant_card.dart:179`، `restaurant_details_screen.dart:202` | 🔴 |
| B-43 | استخدام `context.read` جوه `dispose` بيرمي assertion في وضع التطوير | `search_screen.dart:46`، `category_screen.dart:39` | 🔴 |
| B-44 | نتايج البحث بتختفي بعد فتح محل والرجوع | `restaurant_provider.dart` | 🔴 |
| B-45 | `/order-success` و`/addresses/edit` بيقعوا من غير `extra` (رابط مباشر أو استعادة) | `app_router.dart` | 🔴 |
| B-46 | معرّف القسم بيظهر للعميل بدل اسمه | `restaurant_details_screen.dart:364` | 📖 |
| B-47 | زر الدخول بجوجل موجود في شاشة مش موصولة، و`google-services.json` من غير OAuth clients، والويب فيه `YOUR_WEB_CLIENT_ID` | `login_screen.dart`، `web/index.html` | 📖 |
| B-48 | رسائل Firebase Auth الشائعة (كلمة مرور غلط، إيميل مستخدم) مش مترجمة | `core/errors/error_handler.dart` | 📖 |
| B-49 | `ل.ج` بدل `ج.م` عند الأدمن، ونصوص إنجليزي: «No more orders.»، عناوين المؤشرات، «Multiple Merchants» بدل اسم المحل في طلبات العميل | `orders_tab.dart:38`، `orders_screen.dart:134`، `checkout_screen.dart:55` | 📖 |
| B-50 | Onboarding بيوعد بدفع بالبطاقة والمحافظ | `onboarding_screen.dart:51` | 📖 |
| B-51 | Onboarding بيظهر كل مرة؛ العلامة بتتحفظ ومحدش بيقراها في التوجيه | `route_guard.dart` | 📖 |
| B-52 | طلب «مرفوض» بيظهر ضمن النشطة وخط سيره فاضي | `orders_screen.dart:111`، `order_details_screen.dart:150` | 📖 |
| B-53 | من لوحات التاجر والسائق الانتقال بـ`go`، فالشاشات مالهاش رجوع | `driver_orders_screen.dart:95,100`، `merchant_hub_screen.dart:52`، `shared_settings_screen.dart:96` | 📖 |
| B-54 | رابط واتساب برقم مش متظبط (محتاج صيغة دولية من غير `+`) | `driver_orders_screen.dart:394` | 📖 |
| B-55 | `currentUser!` ممكن يقع لحظة تسجيل الخروج | `driver_orders_screen.dart:30`، `merchant_hub_screen.dart:29` | 📖 |
| B-56 | تعديل العنوان مابيمسحش الحقول الاختيارية، وتغيير الافتراضي مش عملية واحدة | `address_repository_impl.dart`، `address_model.dart` | 📖 |
| B-57 | منتج من غير `sortOrder` بيختفي من لوحة التاجر | `merchant_catalog_screen.dart:32` | 📖 |
| B-58 | لوحة الأدمن مصممة لشاشة عريضة وبتضيق على الموبايل | `admin_panel_screen.dart` | 📖 |
| B-59 | الخرائط من غير إسناد OpenStreetMap المطلوب، والمعرّفات متضاربة | `map_picker_screen.dart:298`، `order_details_screen.dart:417` | 📖 |
| B-60 | ملفات `l10n` متولدة ومحدش بيستخدمها؛ النصوص مكتوبة جوه الشاشات | `lib/l10n/` | 📖 |
| B-61 | حاجات زيادة: 9 حزم مش مستخدمة، 13 ملف محدش بيستوردهم، ومجلدين assets مش موجودين (القايمة تحت) | `pubspec.yaml` | 🔴 |

### تفاصيل B-61

- **الحزم:** `animate_do`، `lottie`، `flutter_svg`، `pinput`، `intl_phone_field`، `google_fonts`، `permission_handler`، `hive`، `hive_flutter`.
- **الملفات (تحت `lib/`):** `presentation/widgets/address/address_skeleton.dart`، `domain/usecases/restaurant/get_restaurants_usecase.dart`، `domain/usecases/menu/get_menu_items_usecase.dart`، `domain/repositories/payment_repository.dart`، `core/extensions/{num,string,context,datetime}_ext.dart`، `core/constants/asset_constants.dart`، `core/router/{route_refresh_notifier,go_router_refresh_stream}.dart`، `core/errors/app_exception.dart`، `core/utils/responsive_util.dart`. و`login_screen.dart` مش موصولة بمسار.
