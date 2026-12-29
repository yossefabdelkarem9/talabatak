import { getStorage } from 'firebase-admin/storage';
import { logger } from 'firebase-functions/v2';
import { add, audit, auth, callable, db, fail, id, loadConfig, now, num, str } from './firebase.js';
import { dayKey, money } from './domain.js';

const phoneNumber = (value) => {
  const digits = str(value, 'رقم الموبايل', { max: 20 }).replace(/[\s-]/g, '');
  if (/^01[0125]\d{8}$/.test(digits)) return `+2${digits}`;
  if (/^\+[1-9]\d{7,14}$/.test(digits)) return digits;
  return fail('رقم الموبايل غير صحيح.', 'invalid-argument');
};

const storeFields = (raw) => ({
  storeName: str(raw?.storeName, 'اسم المتجر', { min: 2, max: 60 }),
  categoryIds: [id(raw?.categoryId, 'القسم')],
  address: str(raw?.address, 'عنوان المتجر'),
  latitude: num(raw?.latitude, 'الموقع', { min: -90, max: 90 }),
  longitude: num(raw?.longitude, 'الموقع', { min: -180, max: 180 }),
});

/**
 * Creates a merchant, driver or admin, or promotes an existing customer who
 * already registered with the same email. The role lives in a custom claim,
 * which only the server can set.
 */
export const adminSaveStaff = callable(['admin'], async (actor) => {
  const { data } = actor;
  if (!['merchant', 'driver', 'admin'].includes(data.role)) {
    fail('الدور غير صحيح.', 'invalid-argument');
  }
  const role = data.role;
  const name = str(data.name, 'الاسم', { min: 2, max: 50 });
  const phone = phoneNumber(data.phone);
  const email = str(data.email, 'البريد الإلكتروني', { min: 5, max: 120 }).toLowerCase();
  if (!/^\S+@\S+\.\S+$/.test(email)) fail('البريد الإلكتروني غير صحيح.', 'invalid-argument');
  const store = role === 'merchant' ? storeFields(data.store) : null;

  let account = await auth.getUserByEmail(email).catch(() => null);
  if (account) {
    const current = account.customClaims?.role;
    if (current) fail('هذا البريد مسجّل بالفعل لحساب عمل آخر.', 'already-exists');
  } else {
    const password = str(data.password, 'كلمة المرور (8 أحرف على الأقل)', { min: 8, max: 64 });
    account = await auth.createUser({ email, password, displayName: name, emailVerified: true });
  }
  const { uid } = account;

  const batch = db.batch();
  batch.set(
    db.doc(`users/${uid}`),
    { uid, name, phone, email, role, isActive: true, isBlocked: false, createdAt: now(), updatedAt: now() },
    { merge: true },
  );
  if (role === 'driver') {
    batch.set(db.doc(`drivers/${uid}`), {
      name,
      phone,
      isActive: true,
      isOnline: false,
      activeOrderId: null,
      createdAt: now(),
    });
  }
  if (role === 'merchant') {
    batch.set(db.doc(`merchants/${uid}`), {
      ...store,
      ownerUid: uid,
      phone,
      description: '',
      logo: '',
      coverImage: '',
      sections: [],
      rating: 0,
      reviewsCount: 0,
      minimumOrder: 0,
      estimatedDeliveryMinutes: 30,
      isOpen: false,
      isApproved: true,
      createdAt: now(),
    });
  }
  if (role !== 'admin') {
    batch.set(
      db.doc(`accounts/${uid}`),
      {
        type: role,
        name: store?.storeName ?? name,
        earned: add(0),
        collected: add(0),
        paidOut: add(0),
        paidIn: add(0),
        balance: add(0),
        orders: add(0),
        updatedAt: now(),
      },
      { merge: true },
    );
  }
  audit(batch, actor, `staff.create.${role}`, uid, { name });
  await batch.commit();
  // Last: the account only gains its powers once all its documents exist.
  await auth.setCustomUserClaims(uid, { role });
  return { uid };
});

/** Blocks or unblocks anyone. Stores disappear and drivers go offline at once. */
export const adminSetBlocked = callable(['admin'], async (actor) => {
  const uid = id(actor.data.uid);
  const blocked = actor.data.blocked === true;
  if (uid === actor.uid) fail('لا يمكنك إيقاف حسابك.');
  await db.runTransaction(async (tx) => {
    const [user, driver, merchant] = await tx.getAll(
      db.doc(`users/${uid}`),
      db.doc(`drivers/${uid}`),
      db.doc(`merchants/${uid}`),
    );
    if (!user.exists) fail('المستخدم غير موجود.', 'not-found');
    if (blocked && driver.get('activeOrderId')) fail('السائق معه طلب جارٍ. ألغِ إسناده أولًا.');
    tx.update(user.ref, { isBlocked: blocked, updatedAt: now() });
    if (driver.exists) tx.update(driver.ref, { isActive: !blocked, isOnline: false });
    if (merchant.exists) tx.update(merchant.ref, { isApproved: !blocked, isOpen: false });
    audit(tx, actor, blocked ? 'user.block' : 'user.unblock', uid, { name: user.get('name') ?? '' });
  });
  await auth.updateUser(uid, { disabled: blocked });
  if (blocked) await auth.revokeRefreshTokens(uid);
});

/**
 * Corrects a work account: name, phone, a new password for someone who lost
 * theirs, or the categories a store is listed under.
 */
export const adminUpdateStaff = callable(['admin'], async (actor) => {
  const { data } = actor;
  const uid = id(data.uid);
  const name = str(data.name, 'الاسم', { min: 2, max: 50 });
  const phone = phoneNumber(data.phone);
  const password = data.password ? str(data.password, 'كلمة المرور', { min: 8, max: 64 }) : null;
  const categoryIds = Array.isArray(data.categoryIds)
    ? [...new Set(data.categoryIds.map((c) => id(c, 'القسم')))].slice(0, 5)
    : null;
  if (categoryIds?.length === 0) fail('اختر قسمًا واحدًا على الأقل.', 'invalid-argument');

  await db.runTransaction(async (tx) => {
    const [user, driver, merchant] = await tx.getAll(
      db.doc(`users/${uid}`),
      db.doc(`drivers/${uid}`),
      db.doc(`merchants/${uid}`),
    );
    if (!user.exists || user.get('role') === 'customer') fail('هذا ليس حساب عمل.', 'not-found');
    tx.update(user.ref, { name, phone, updatedAt: now() });
    if (driver.exists) {
      tx.update(driver.ref, { name, phone });
      tx.set(db.doc(`accounts/${uid}`), { name }, { merge: true });
    }
    if (merchant.exists && categoryIds) tx.update(merchant.ref, { categoryIds });
    // The password itself is never written anywhere.
    audit(tx, actor, 'staff.update', uid, { name, passwordChanged: password !== null });
  });
  if (password) {
    await auth.updateUser(uid, { password });
    await auth.revokeRefreshTokens(uid);
  }
});

const CONFIG_LIMITS = {
  baseDeliveryFee: 1000,
  storesInBaseFee: 10,
  extraStoreFee: 1000,
  commissionPercent: 100,
  driverSharePercent: 100,
  maxStoresPerOrder: 10,
  maxActiveOrdersPerCustomer: 20,
  minBuild: 1_000_000,
  serviceRadiusKm: 500,
};

export const adminSaveConfig = callable(['admin'], async (actor) => {
  const next = {};
  for (const key of Object.keys(CONFIG_LIMITS)) {
    if (key in actor.data) next[key] = num(actor.data[key], key, { max: CONFIG_LIMITS[key] });
  }
  for (const key of ['storesInBaseFee', 'maxStoresPerOrder', 'maxActiveOrdersPerCustomer']) {
    if (key in next && (!Number.isInteger(next[key]) || next[key] < 1)) {
      fail('عدد المتاجر أو الطلبات يجب أن يكون رقمًا صحيحًا.', 'invalid-argument');
    }
  }
  if ('serviceLatitude' in actor.data || 'serviceLongitude' in actor.data) {
    next.serviceLatitude = num(actor.data.serviceLatitude, 'مركز التوصيل', { min: -90, max: 90 });
    next.serviceLongitude = num(actor.data.serviceLongitude, 'مركز التوصيل', { min: -180, max: 180 });
  }
  if ('acceptingOrders' in actor.data) next.acceptingOrders = actor.data.acceptingOrders === true;
  if ('closedMessage' in actor.data) next.closedMessage = str(actor.data.closedMessage, 'الرسالة', { min: 0 });
  if ('supportPhone' in actor.data) {
    next.supportPhone = actor.data.supportPhone ? phoneNumber(actor.data.supportPhone) : '';
  }
  await db.runTransaction(async (tx) => {
    const before = await loadConfig(tx);
    tx.set(db.doc('config/app'), { ...before, ...next, updatedAt: now() });
    audit(tx, actor, 'config.save', 'app', next);
  });
});

/**
 * Records cash that changed hands outside the app.
 * 'in'  = the account handed money to the platform.
 * 'out' = the platform paid the account.
 */
export const adminRecordPayment = callable(['admin'], async (actor) => {
  const { data } = actor;
  const accountId = id(data.accountId, 'الحساب');
  const paymentId = id(data.paymentId, 'رقم العملية');
  const amount = money(num(data.amount, 'المبلغ', { min: 0.01 }));
  if (data.direction !== 'in' && data.direction !== 'out') fail('اتجاه الدفع غير صحيح.');
  const incoming = data.direction === 'in';
  const note = typeof data.note === 'string' ? data.note.trim().slice(0, 200) : '';

  await db.runTransaction(async (tx) => {
    const ref = db.doc(`accounts/${accountId}`);
    const entry = ref.collection('entries').doc(paymentId);
    const [account, done] = await tx.getAll(ref, entry);
    if (!account.exists) fail('الحساب غير موجود.', 'not-found');
    if (done.exists) return; // retried request
    const balanceChange = incoming ? amount : -amount;
    tx.update(ref, {
      [incoming ? 'paidIn' : 'paidOut']: add(amount),
      balance: add(balanceChange),
      updatedAt: now(),
    });
    tx.set(entry, {
      kind: incoming ? 'paidIn' : 'paidOut',
      amount,
      balanceChange,
      note,
      by: actor.uid,
      createdAt: now(),
    });
    tx.set(db.doc(`payments/${paymentId}`), {
      accountId,
      name: account.get('name'),
      type: account.get('type'),
      incoming,
      amount,
      note,
      byName: actor.user.name ?? '',
      createdAt: now(),
    });
    tx.set(db.doc(`stats/${dayKey()}`), { [incoming ? 'paidIn' : 'paidOut']: add(amount) }, { merge: true });
    audit(tx, actor, `payment.${data.direction}`, accountId, { amount, name: account.get('name') });
  });
});

const DELETED_NAME = 'حساب محذوف';

/** Removes the customer's personal data. Past orders keep only their amounts. */
export const deleteMyAccount = callable(['customer'], async ({ uid, role }) => {
  if (role !== 'customer') fail('حذف حسابات العمل يتم عن طريق الإدارة بعد تسوية الرصيد.');
  const active = await db
    .collection('orders')
    .where('userId', '==', uid)
    .where('active', '==', true)
    .limit(1)
    .get();
  if (!active.empty) fail('لديك طلب جارٍ. احذف الحساب بعد انتهائه.');
  const orders = await db.collection('orders').where('userId', '==', uid).select('merchantIds', 'rating').get();
  const writer = db.bulkWriter();
  for (const order of orders.docs) {
    const { ref } = order;
    writer.update(ref, { customerName: DELETED_NAME });
    for (const merchantId of order.get('merchantIds')) {
      writer.update(db.doc(`sub_orders/${order.id}_${merchantId}`), { customerName: DELETED_NAME });
      if (order.get('rating')?.stores?.[merchantId]) {
        writer.update(db.doc(`merchants/${merchantId}/reviews/${order.id}`), { customerName: DELETED_NAME });
      }
    }
    writer.delete(ref.collection('private').doc('contact'));
  }
  await writer.close();
  await db.recursiveDelete(db.doc(`users/${uid}`));
  await getStorage()
    .bucket()
    .deleteFiles({ prefix: `profile_pictures/${uid}/` })
    .catch((e) => logger.error('Profile pictures not deleted', { uid, message: e.message }));
  await auth.deleteUser(uid);
});
