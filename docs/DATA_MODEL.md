# نموذج البيانات

## المجموعات الحالية

| المسار | المحتوى | مين بيكتب دلوقتي |
|---|---|---|
| `users/{uid}` | `uid, name, phone, email, photoUrl, role, isActive, isBlocked, createdAt, updatedAt, lastLogin` + `fcmToken, platform` (الكود موجود ومش موصول) + `isBanned` من الأدمن | العميل، الأدمن |
| `users/{uid}/addresses/{id}` | `label, addressLine1/2, buildingNumber, floor, apartment, latitude, longitude, country, city, area, street, landmark, formattedAddress, isDefault, instructions` | العميل |
| `categories/{id}` | `name, icon, imageUrl, sortOrder, isActive` | يدوي |
| `merchants/{id}` | `ownerUid, storeName, storeType, logo, coverImage, description, rating, reviewsCount, deliveryFee, minimumOrder, estimatedDeliveryMinutes, isOpen, isApproved, isActive, latitude, longitude, address` | يدوي، التاجر (`isOpen`)، الأدمن (`isActive`) |
| `merchants/{id}/products/{id}` | `name, description, price, discountPrice, isAvailable, sortOrder` + القسم في `category` أو `categoryId` + الصورة في `images[]` أو `imageUrl` | التاجر |
| `restaurants/{id}` | **قديمة**. لسه مستخدمة غلط في إنشاء الطلب وفتح المحل (B-22، B-39) | التاجر |
| `orders/{id}` | الطلب الأب: `userId, addressId, addressText, items[], subtotal, deliveryFee, taxes, total, status, paymentMethod, merchantIds[], driverIds[]` | العميل، السائق |
| `sub_orders/{id}` | جزء كل محل: `parentOrderId, merchantId, merchantName, merchantLat/Lng, userId, customerName, customerPhone, customerLat/Lng, addressText, items[], subtotal, deliveryFee, total, status, driverId, notifiedDriverId, rejectedDrivers[]` | العميل، التاجر، السائق، الأدمن |
| `drivers/{uid}` | `lat, lng, lastUpdated, isOnline, isAvailable, activeOrders, isActive` | السائق، الأدمن |
| `audit_logs/{id}` | الأدمن بيعرضها، ومحدش بيكتب فيها | — |

**Storage:** صورة الملف الشخصي (`profile.jpg` لكل مستخدم)، و`merchant_products/{uid}/…`.

**توحيد مطلوب:** `category` مع `categoryId`، و`images` مع `imageUrl`، و`isBanned` مع `isBlocked`، والاستغناء عن `restaurants`.

## دورة الطلب

```
orderReceived → accepted → preparing → readyForPickup → driverAssigned
  → onTheWayToMerchant → atMerchant → pickedUp → onTheWay → arrived → delivered
```

نهايات تانية: `rejected` (التاجر)، `cancelled` (العميل أو الأدمن)، `driverUnavailable`.

| المرحلة | بيحدّث `sub_orders` | بيحدّث `orders` |
|---|---|---|
| إنشاء | ✅ | ✅ |
| قبول، رفض، تحضير، جاهز (التاجر) | ✅ | ❌ B-04 |
| من `driverAssigned` لـ`delivered` (السائق) | ✅ | ✅ لكن للطلب كله (B-13) |
| إلغاء العميل | ❌ B-05 | ✅ |
| إلغاء أو إعادة إسناد الأدمن | ✅ | ❌ B-40 |

**المستهدف:** `sub_orders` هو المصدر، وCloud Function واحدة تحسب حالة `orders` منه. ولو القرار محل واحد لكل طلب، الأفضل دمج المجموعتين.

## الفهارس المركبة المطلوبة

مستنتجة من الاستعلامات في الكود، ولسه ما اتجربتش على Firestore حقيقي:

| المجموعة | الحقول | المستخدم في |
|---|---|---|
| `orders` | `userId ↑, createdAt ↓` | طلبات العميل |
| `merchants` | `isApproved ↑, isOpen ↑, rating ↓` | المحلات المشهورة |
| `categories` | `isActive ↑, sortOrder ↑` | الأقسام |
| `sub_orders` | `merchantId ↑, createdAt ↓` | طلبات التاجر |
| `sub_orders` | `driverId ↑, status ↑, createdAt ↓` | سجل السائق |

## متطلبات قواعد الأمان

الوضع المستهدف بعد Cloud Functions:

| المجموعة | قراءة | كتابة |
|---|---|---|
| `users/{uid}` | صاحبها، الأدمن | صاحبها، **ماعدا** `role, isBlocked, isActive` |
| `addresses` | صاحبها | صاحبها |
| `categories` | الكل | الأدمن |
| `merchants` | الكل لو معتمد، وصاحبها والأدمن | صاحبها لحقول محددة (`isOpen` والوصف)؛ `isApproved, isActive, rating, ownerUid` للأدمن والسيرفر |
| `products` | الكل | صاحب المحل |
| `orders` | العميل، والتاجر والسائق المرتبطين، والأدمن | السيرفر بس |
| `sub_orders` | نفس الأطراف. السائق المتاح يشوف عرض **من غير موبايل العميل** لحد القبول | التاجر والسائق: انتقالات حالة مسموحة بس |
| `drivers` | صاحبه، الأدمن، وعميل الطلب النشط | صاحبه للموقع والتوفر؛ `isActive` للأدمن |
| `audit_logs` | الأدمن | السيرفر بس |

حاليًا أي سائق بيستقبل كل عروض `readyForPickup` وفيها اسم العميل وموبايله وعنوانه.
