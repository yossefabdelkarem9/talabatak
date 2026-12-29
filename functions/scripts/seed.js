/**
 * Resets the local emulators to fresh trial data.
 * Only ever talks to the emulators, never to a real project.
 *   npm run seed             the stores of Tama
 *   npm run seed -- --demo   four invented stores, for the automatic tests
 */
process.env.FIRESTORE_EMULATOR_HOST ??= '127.0.0.1:8080';
process.env.FIREBASE_AUTH_EMULATOR_HOST ??= '127.0.0.1:9099';

const PROJECT = 'demo-talabatak'; // "demo-" projects can never reach real servers

const { initializeApp } = await import('firebase-admin/app');
const { getAuth } = await import('firebase-admin/auth');
const { getFirestore, FieldValue } = await import('firebase-admin/firestore');
const { DEFAULT_CONFIG } = await import('../src/domain.js');
const STORES = process.argv.includes('--demo')
  ? (await import('./demo.js')).DEMO_STORES
  : (await import('./tama.js')).TAMA_STORES;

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
  { uid: 'admin1', role: 'admin', name: 'مدير النظام', phone: '+201500000001', email: 'admin@talabatak.test' },
  ...STORES.map((s, i) => ({
    uid: s.uid,
    role: 'merchant',
    name: `صاحب ${s.storeName}`,
    phone: `+2012${String(i + 1).padStart(8, '0')}`, // not a real number
    email: `${s.uid}@talabatak.test`,
  })),
];

const CATEGORIES = [
  ['restaurants', 'مطاعم', '🍽️'],
  ['pizza', 'بيتزا وكريب', '🍕'],
  ['koshary', 'كشري وفول', '🥘'],
  ['supermarket', 'ماركت', '🛒'],
  ['pharmacy', 'صيدليات', '💊'],
  ['sweets', 'حلويات ومخبوزات', '🍰'],
  ['cafes', 'كافيهات', '☕'],
];

// Writing thousands of products would wake the search functions once for each,
// so they rest while the data is written and the index is written at the end.
const HUB = process.env.FIREBASE_EMULATOR_HUB ?? '127.0.0.1:4400';
const triggers = (state) =>
  fetch(`http://${HUB}/functions/${state}BackgroundTriggers`, { method: 'PUT' }).catch(() => {});
await triggers('disable');

const wipe = (url) => fetch(url, { method: 'DELETE', headers: { Authorization: 'Bearer owner' } });
await Promise.all([
  wipe(`http://${process.env.FIRESTORE_EMULATOR_HOST}/emulator/v1/projects/${PROJECT}/databases/(default)/documents`),
  wipe(`http://${process.env.FIREBASE_AUTH_EMULATOR_HOST}/emulator/v1/projects/${PROJECT}/accounts`),
]);

await Promise.all(
  PEOPLE.map(async ({ uid, email, name, role }) => {
    await auth.createUser({ uid, email, password: PASSWORD, displayName: name, emailVerified: true });
    if (role !== 'customer') await auth.setCustomUserClaims(uid, { role });
  }),
);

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
  products.forEach((product, i) =>
    writer.set(ref.collection('products').doc(`p${i + 1}`), {
      ...product, description: '', imageUrl: '', isAvailable: true, sortOrder: i, createdAt: now, updatedAt: now,
    }),
  );
}
writer.set(db.doc('search/index'), {
  stores: Object.fromEntries(
    STORES.map(({ uid, storeName, products }) => [
      uid,
      { name: storeName, products: Object.fromEntries(products.map((p, i) => [`p${i + 1}`, p.name])) },
    ]),
  ),
});
writer.set(db.doc('users/customer1/addresses/home'), {
  userId: 'customer1', label: 'المنزل', addressLine1: 'شارع الجمهورية', area: 'وسط البلد', city: 'طما',
  buildingNumber: '12', floor: '3', apartment: '8', landmark: 'بجوار المدرسة', latitude: 26.9075, longitude: 31.4345,
  isDefault: true, createdAt: now, updatedAt: now,
});
await writer.close();
await triggers('enable');

const count = STORES.reduce((sum, s) => sum + s.products.length, 0);
console.log(`تم تجهيز ${STORES.length} متجر و${count} صنف. كلمة المرور لكل الحسابات: ${PASSWORD}`);
for (const p of PEOPLE.slice(0, 10)) console.log(`  ${p.role.padEnd(9)} ${p.email.padEnd(28)} ${p.name}`);
if (STORES.length > 5) console.log(`  ... store6 ... store${STORES.length}@talabatak.test`);
