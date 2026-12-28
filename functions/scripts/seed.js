/**
 * Resets the local emulators to fresh demo data.
 * Only ever talks to the emulators, never to a real project.
 * Usage: npm run seed   (with the emulators running)
 */
process.env.FIRESTORE_EMULATOR_HOST ??= '127.0.0.1:8080';
process.env.FIREBASE_AUTH_EMULATOR_HOST ??= '127.0.0.1:9099';

const PROJECT = 'demo-talabatak'; // "demo-" projects can never reach real servers

const { initializeApp } = await import('firebase-admin/app');
const { getAuth } = await import('firebase-admin/auth');
const { getFirestore, FieldValue } = await import('firebase-admin/firestore');
const { DEFAULT_CONFIG } = await import('../src/domain.js');

initializeApp({ projectId: PROJECT });
const auth = getAuth();
const db = getFirestore();
const now = FieldValue.serverTimestamp();

export const PASSWORD = 'Test@1234';

const PEOPLE = [
  { uid: 'customer1', role: 'customer', name: 'أحمد العميل', phone: '+201000000001', email: 'customer@talabatak.test' },
  { uid: 'customer2', role: 'customer', name: 'سارة العميلة', phone: '+201000000002', email: 'customer2@talabatak.test' },
  { uid: 'driver1', role: 'driver', name: 'محمود السائق', phone: '+201100000001', email: 'driver@talabatak.test' },
  { uid: 'driver2', role: 'driver', name: 'كريم السائق', phone: '+201100000002', email: 'driver2@talabatak.test' },
  { uid: 'store1', role: 'merchant', name: 'صاحب مشويات الحارة', phone: '+201200000001', email: 'store1@talabatak.test' },
  { uid: 'store2', role: 'merchant', name: 'صاحب بيتزا الركن', phone: '+201200000002', email: 'store2@talabatak.test' },
  { uid: 'store3', role: 'merchant', name: 'صاحب ماركت البيت', phone: '+201200000003', email: 'store3@talabatak.test' },
  { uid: 'store4', role: 'merchant', name: 'صاحب حلويات السكر', phone: '+201200000004', email: 'store4@talabatak.test' },
  { uid: 'admin1', role: 'admin', name: 'مدير النظام', phone: '+201500000001', email: 'admin@talabatak.test' },
];

// Sizes and extras of some demo products: product name → groups.
const OPTIONS = {
  'بيتزا مارجريتا': [
    { name: 'الحجم', required: true, max: 1, choices: [
      { name: 'وسط', price: 0 }, { name: 'كبير', price: 35 }, { name: 'عائلي', price: 70 } ] },
    { name: 'إضافات', required: false, max: 3, choices: [
      { name: 'جبنة زيادة', price: 20 }, { name: 'زيتون', price: 10 }, { name: 'فلفل حار', price: 0 } ] },
  ],
  'سندوتش كفتة': [
    { name: 'إضافات', required: false, max: 2, choices: [{ name: 'طحينة', price: 5 }, { name: 'بطاطس', price: 15 }] },
  ],
};

const CATEGORIES = [
  ['restaurants', 'مطاعم', '🍽️'],
  ['pizza', 'بيتزا', '🍕'],
  ['supermarket', 'سوبر ماركت', '🛒'],
  ['sweets', 'حلويات', '🍰'],
  ['pharmacy', 'صيدليات', '💊'],
];

const STORES = [
  {
    uid: 'store1', storeName: 'مشويات الحارة', categoryIds: ['restaurants'], minimumOrder: 50, rating: 4.6,
    reviewsCount: 120, estimatedDeliveryMinutes: 35, address: 'شارع التحرير، الدقي', latitude: 30.0385, longitude: 31.2118,
    description: 'مشويات على الفحم وصواني عائلية', sections: ['مشويات', 'سندوتشات', 'مشروبات'],
    products: [
      ['كيلو كباب وكفتة', 'مشويات', 520, 480], ['ربع فرخة مشوية', 'مشويات', 95], ['نص كيلو كفتة', 'مشويات', 210],
      ['سندوتش كفتة', 'سندوتشات', 55], ['سندوتش شيش طاووق', 'سندوتشات', 65, 55], ['بيبسي', 'مشروبات', 15],
    ],
  },
  {
    uid: 'store2', storeName: 'بيتزا الركن', categoryIds: ['pizza', 'restaurants'], minimumOrder: 0, rating: 4.4,
    reviewsCount: 85, estimatedDeliveryMinutes: 30, address: 'شارع جامعة الدول، المهندسين', latitude: 30.0520, longitude: 31.2001,
    description: 'بيتزا إيطالي وشرقي', sections: ['بيتزا', 'مكرونة'],
    products: [
      ['بيتزا مارجريتا', 'بيتزا', 110], ['بيتزا مشكل جبن', 'بيتزا', 145, 125], ['بيتزا سجق', 'بيتزا', 140],
      ['مكرونة بشاميل', 'مكرونة', 85],
    ],
  },
  {
    uid: 'store3', storeName: 'ماركت البيت', categoryIds: ['supermarket'], minimumOrder: 0, rating: 4.1,
    reviewsCount: 40, estimatedDeliveryMinutes: 25, address: 'شارع مصدق، الدقي', latitude: 30.0415, longitude: 31.2050,
    description: 'كل طلبات البيت', sections: ['ألبان', 'بقالة'],
    products: [
      ['لبن كامل الدسم 1 لتر', 'ألبان', 45], ['جبنة بيضاء 500 جم', 'ألبان', 80, 70], ['أرز 1 كيلو', 'بقالة', 38],
      ['زيت 1 لتر', 'بقالة', 90],
    ],
  },
  {
    uid: 'store4', storeName: 'حلويات السكر', categoryIds: ['sweets'], minimumOrder: 0, rating: 4.8,
    reviewsCount: 210, estimatedDeliveryMinutes: 30, address: 'شارع سوريا، المهندسين', latitude: 30.0560, longitude: 31.2045,
    description: 'حلويات شرقية وغربية', sections: ['شرقي', 'غربي'],
    products: [['كنافة بالمانجو', 'شرقي', 120], ['بسبوسة 1 كيلو', 'شرقي', 160, 140], ['تشيز كيك', 'غربي', 75]],
  },
];

const wipe = (url) => fetch(url, { method: 'DELETE', headers: { Authorization: 'Bearer owner' } });
await Promise.all([
  wipe(`http://${process.env.FIRESTORE_EMULATOR_HOST}/emulator/v1/projects/${PROJECT}/databases/(default)/documents`),
  wipe(`http://${process.env.FIREBASE_AUTH_EMULATOR_HOST}/emulator/v1/projects/${PROJECT}/accounts`),
]);

for (const { uid, email, name, role } of PEOPLE) {
  await auth.createUser({ uid, email, password: PASSWORD, displayName: name, emailVerified: true });
  if (role !== 'customer') await auth.setCustomUserClaims(uid, { role });
}

const writer = db.bulkWriter();
writer.set(db.doc('config/app'), { ...DEFAULT_CONFIG, supportPhone: '+201500000001' });
CATEGORIES.forEach(([key, name, icon], i) =>
  writer.set(db.doc(`categories/${key}`), { name, icon, sortOrder: i, isActive: true }),
);
for (const p of PEOPLE) {
  writer.set(db.doc(`users/${p.uid}`), { ...p, isActive: true, isBlocked: false, createdAt: now, updatedAt: now });
  if (p.role === 'driver') {
    writer.set(db.doc(`drivers/${p.uid}`), {
      name: p.name, phone: p.phone, isActive: true, isOnline: false, activeOrderId: null, rating: 0, reviewsCount: 0,
      createdAt: now,
    });
  }
  if (p.role === 'driver' || p.role === 'merchant') {
    const store = STORES.find((s) => s.uid === p.uid);
    writer.set(db.doc(`accounts/${p.uid}`), {
      type: p.role, name: store?.storeName ?? p.name, earned: 0, collected: 0, paidOut: 0, paidIn: 0, balance: 0,
      orders: 0, updatedAt: now,
    });
  }
}
for (const { uid, products, ...store } of STORES) {
  const ref = db.doc(`merchants/${uid}`);
  writer.set(ref, {
    ...store, ownerUid: uid, phone: PEOPLE.find((p) => p.uid === uid).phone, logo: '', coverImage: '',
    isOpen: true, isApproved: true, createdAt: now,
  });
  products.forEach(([name, section, price, discountPrice = null], i) =>
    writer.set(ref.collection('products').doc(`p${i + 1}`), {
      name, section, price, discountPrice, description: '', imageUrl: '', isAvailable: true, sortOrder: i,
      options: OPTIONS[name] ?? [], createdAt: now, updatedAt: now,
    }),
  );
}
writer.set(db.doc('users/customer1/addresses/home'), {
  userId: 'customer1', label: 'المنزل', addressLine1: '12 شارع نوال', area: 'الدقي', city: 'الجيزة',
  buildingNumber: '12', floor: '3', apartment: '8', landmark: 'بجوار المدرسة', latitude: 30.0444, longitude: 31.2100,
  isDefault: true, createdAt: now, updatedAt: now,
});
await writer.close();

console.log('تم تجهيز البيانات التجريبية. كلمة المرور لكل الحسابات:', PASSWORD);
for (const p of PEOPLE) console.log(`  ${p.role.padEnd(9)} ${p.email}`);
