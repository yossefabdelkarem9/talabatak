import { FieldValue, Timestamp } from 'firebase-admin/firestore';
import {
  ORDER,
  STORE,
  applyChanges,
  cairoHour,
  dayKey,
  isFinished,
  isOpenToDrivers,
  isStoreOpen,
  itemsTotal,
  kmBetween,
  money,
  orderStatus,
  pickOptions,
  settle,
  totals,
  unitPrice,
} from './domain.js';
import { add, audit, callable, db, fail, id, loadConfig, notify, now, num, str, track } from './firebase.js';

const orderRef = (orderId) => db.doc(`orders/${orderId}`);
const contactRef = (orderId) => db.doc(`orders/${orderId}/private/contact`);
const subOrderRef = (orderId, merchantId) => db.doc(`sub_orders/${orderId}_${merchantId}`);

async function readOrder(tx, orderId) {
  const snap = await tx.get(orderRef(orderId));
  if (!snap.exists) fail('الطلب غير موجود.', 'not-found');
  return snap.data();
}

/**
 * Applies new store statuses to an order and writes the order and the stores'
 * own copies together, so all parties always see the same thing. [patches] are
 * other fields of a store to change with it, like its items.
 */
function writeStores(tx, orderId, order, statuses, config, extra = {}, patches = {}) {
  const stores = { ...order.stores };
  const changes = { ...order.changes };
  for (const [merchantId, status] of Object.entries(statuses)) {
    stores[merchantId] = { ...stores[merchantId], ...patches[merchantId], status };
    delete changes[merchantId]; // any step answers or outdates a proposed change
  }
  const driverId = 'driverId' in extra ? extra.driverId : order.driverId;
  const status = extra.status ?? orderStatus(stores);
  const finished = isFinished(status);
  // A cancelled order keeps the amounts it had, for the record.
  const amounts = finished ? {} : totals(stores, config);

  tx.update(orderRef(orderId), {
    ...extra,
    ...amounts,
    stores,
    changes,
    status,
    active: !finished,
    openToDrivers: !finished && isOpenToDrivers(stores, driverId),
    updatedAt: now(),
    [`times.${status}`]: order.times?.[status] ?? now(),
  });
  for (const [merchantId, storeStatus] of Object.entries(statuses)) {
    tx.update(subOrderRef(orderId, merchantId), {
      ...patches[merchantId],
      status: storeStatus,
      active: ACTIVE_FOR_STORE.has(storeStatus),
      change: null,
      updatedAt: now(),
    });
  }
  if (status === ORDER.cancelled || status === ORDER.rejected) {
    countFailure(tx, order, extra.cancelledBy ?? 'store');
  }
  return { ...order, ...extra, ...amounts, stores, changes, status };
}

const ACTIVE_FOR_STORE = new Set([STORE.received, STORE.preparing, STORE.ready]);

/** Totals of today, one document a day: the admin's reports read only these. */
const countToday = (tx, values, day = dayKey()) => tx.set(db.doc(`stats/${day}`), values, { merge: true });

const countFailure = (tx, order, by) =>
  countToday(tx, { failed: add(1), failedSales: add(order.subtotal), failedBy: { [by]: add(1) } });

/** Marks every store that has not finished as cancelled. */
const cancelAll = (order) =>
  Object.fromEntries(
    Object.entries(order.stores)
      .filter(([, s]) => s.status !== STORE.rejected)
      .map(([merchantId]) => [merchantId, STORE.cancelled]),
  );

/** Opens live tracking for exactly this customer and this driver. */
const openTracking = (orderId, order) =>
  track(orderId).set({ customer: order.userId, driver: order.driverId });

async function notifyDrivers(orderId, order) {
  if (!isOpenToDrivers(order.stores, order.driverId) || isFinished(order.status)) return;
  const drivers = await db
    .collection('drivers')
    .where('isOnline', '==', true)
    .where('isActive', '==', true)
    .limit(100)
    .select()
    .get();
  await notify(
    drivers.docs.map((d) => d.id),
    'طلب جديد متاح',
    `رسوم التوصيل ${order.deliveryFee} ج.م`,
    { orderId },
  );
}

// ─── Customer ───────────────────────────────────────────────────────────────

function readLines(raw) {
  if (!Array.isArray(raw) || raw.length === 0) fail('السلة فارغة.', 'invalid-argument');
  if (raw.length > 60) fail('عدد الأصناف كبير جدًا.', 'invalid-argument');
  const seen = new Set();
  return raw.map((line) => {
    const merchantId = id(line?.merchantId, 'المتجر');
    const productId = id(line?.productId, 'المنتج');
    const quantity = num(line?.quantity, 'الكمية', { min: 1, max: 50 });
    if (!Number.isInteger(quantity)) fail('الكمية غير صحيحة.', 'invalid-argument');
    const options = readOptions(line?.options);
    const key = JSON.stringify([merchantId, productId, options.map((o) => [o.group, o.choice]).sort()]);
    if (seen.has(key)) fail('يوجد صنف مكرر في السلة.', 'invalid-argument');
    seen.add(key);
    return {
      merchantId,
      productId,
      quantity,
      options,
      notes: typeof line.notes === 'string' ? line.notes.trim().slice(0, 200) : '',
    };
  });
}

function readOptions(raw = []) {
  if (!Array.isArray(raw) || raw.length > 60) fail('اختيارات الصنف غير صحيحة.', 'invalid-argument');
  return raw.map((o) => ({
    group: str(o?.group, 'الاختيار', { max: 40 }),
    choice: str(o?.choice, 'الاختيار', { max: 40 }),
  }));
}

/** Runs a domain rule and passes its message to the app. */
function check(rule) {
  try {
    return rule();
  } catch (error) {
    return fail(error.message);
  }
}

/** One line of an order, priced from the product itself. */
function orderItem(product, { productId, quantity, options: selection, notes = '' }) {
  const options = check(() => pickOptions(product, selection));
  return {
    productId,
    name: product.name,
    imageUrl: product.imageUrl ?? '',
    price: money(unitPrice(product) + options.price),
    quantity,
    options: options.names,
    selection, // lets the customer order the same again
    notes,
  };
}

const fullAddress = (a) =>
  [
    a.addressLine1,
    a.addressLine2,
    a.buildingNumber && `عمارة ${a.buildingNumber}`,
    a.floor && `الدور ${a.floor}`,
    a.apartment && `شقة ${a.apartment}`,
    a.landmark && `علامة مميزة: ${a.landmark}`,
  ]
    .filter(Boolean)
    .join('، ');

/**
 * Creates the order from product ids and quantities only. Every price comes
 * from the database. `orderId` is chosen by the app, so a retry after a lost
 * connection returns the same order instead of creating a second one.
 */
export const createOrder = callable(['customer'], async ({ uid, user, data }) => {
  const orderId = id(data.orderId, 'رقم الطلب');
  const addressId = id(data.addressId, 'العنوان');
  const lines = readLines(data.items);
  const expectedTotal = num(data.expectedTotal, 'الإجمالي');
  const note = typeof data.note === 'string' ? data.note.trim().slice(0, 300) : '';
  // What to do when an item turns out to be missing.
  const ifMissing = data.ifMissing === 'remove' ? 'remove' : 'ask';
  const merchantIds = [...new Set(lines.map((l) => l.merchantId))];

  const result = await db.runTransaction(async (tx) => {
    const existing = await tx.get(orderRef(orderId));
    if (existing.exists) {
      if (existing.data().userId !== uid) fail('رقم الطلب مستخدم.', 'already-exists');
      return { created: false };
    }
    const config = await loadConfig(tx);
    if (!config.acceptingOrders) fail(config.closedMessage || 'الطلبات متوقفة مؤقتًا. حاول بعد قليل.');
    if (merchantIds.length > config.maxStoresPerOrder) {
      fail(`الحد الأقصى ${config.maxStoresPerOrder} متاجر في الطلب الواحد.`);
    }
    const activeOrders = await tx.get(
      db
        .collection('orders')
        .where('userId', '==', uid)
        .where('active', '==', true)
        .limit(config.maxActiveOrdersPerCustomer),
    );
    if (activeOrders.size >= config.maxActiveOrdersPerCustomer) {
      fail('لديك طلبات جارية كثيرة. انتظر وصول أحدها أولًا.');
    }
    const address = (await tx.get(db.doc(`users/${uid}/addresses/${addressId}`))).data();
    if (!address) fail('عنوان التوصيل غير موجود.');
    if (config.serviceRadiusKm > 0) {
      const km = kmBetween(address.latitude, address.longitude, config.serviceLatitude, config.serviceLongitude);
      if (km > config.serviceRadiusKm) {
        fail('عنوانك خارج نطاق التوصيل. راجع مكان الدبوس على الخريطة أو اختر عنوانًا آخر.', 'failed-precondition', {
          reason: 'out-of-area',
        });
      }
    }
    const phone = user.phone;
    if (!phone) fail('أضف رقم موبايلك من الملف الشخصي قبل الطلب.');

    const merchants = await tx.getAll(...merchantIds.map((m) => db.doc(`merchants/${m}`)));
    const products = await tx.getAll(
      ...lines.map((l) => db.doc(`merchants/${l.merchantId}/products/${l.productId}`)),
    );

    const stores = {};
    for (const snap of merchants) {
      const m = snap.data();
      if (!m || !m.isApproved) fail('أحد المتاجر لم يعد متاحًا.');
      if (!isStoreOpen(m)) fail(`${m.storeName} مغلق الآن.`);
      stores[snap.id] = {
        name: m.storeName,
        logo: m.logo ?? '',
        phone: m.phone ?? '',
        address: m.address ?? '',
        lat: m.latitude ?? 0,
        lng: m.longitude ?? 0,
        status: STORE.received,
        subtotal: 0,
        items: [],
      };
    }
    lines.forEach((line, i) => {
      const p = products[i].data();
      if (!p || p.isAvailable === false) fail(`${p?.name ?? 'أحد الأصناف'} غير متاح الآن.`);
      const store = stores[line.merchantId];
      store.items.push(orderItem(p, line));
      store.subtotal = itemsTotal(store.items);
    });
    for (const snap of merchants) {
      const minimum = snap.get('minimumOrder') ?? 0;
      if (stores[snap.id].subtotal < minimum) {
        fail(`الحد الأدنى للطلب من ${snap.get('storeName')} هو ${minimum} ج.م.`);
      }
    }
    const amounts = totals(stores, config);
    if (Math.abs(amounts.total - expectedTotal) > 0.009) {
      fail('تغيّرت الأسعار منذ أن أضفتها للسلة. راجع السلة ثم أكّد الطلب.', 'aborted', {
        reason: 'price-changed',
        total: amounts.total,
      });
    }

    const code = String(Math.floor(100000 + Math.random() * 900000));
    const customerName = user.name ?? 'عميل';
    tx.set(orderRef(orderId), {
      code,
      userId: uid,
      customerName,
      merchantIds,
      stores,
      ...amounts,
      note,
      ifMissing,
      changes: {},
      paymentMethod: 'cash',
      status: ORDER.received,
      active: true,
      openToDrivers: false,
      driverId: null,
      driverName: null,
      driverPhone: null,
      area: [address.area, address.city].filter(Boolean).join('، '),
      // Rounded to ~100 m: enough for a driver to judge the trip before accepting.
      dropoffArea: {
        lat: Math.round(address.latitude * 1000) / 1000,
        lng: Math.round(address.longitude * 1000) / 1000,
      },
      times: { received: now() },
      createdAt: now(),
      updatedAt: now(),
    });
    tx.set(contactRef(orderId), {
      name: customerName,
      phone,
      address: fullAddress(address),
      instructions: address.instructions ?? '',
      lat: address.latitude,
      lng: address.longitude,
    });
    for (const merchantId of merchantIds) {
      tx.set(subOrderRef(orderId, merchantId), {
        orderId,
        merchantId,
        code,
        customerName,
        note,
        ifMissing,
        items: stores[merchantId].items,
        subtotal: stores[merchantId].subtotal,
        status: STORE.received,
        active: true,
        driverName: null,
        createdAt: now(),
        updatedAt: now(),
      });
    }
    countToday(tx, { placed: add(1), hours: { [cairoHour()]: add(1) } });
    return { created: true, code };
  });

  if (result.created) {
    await notify(merchantIds, 'طلب جديد', `طلب رقم ${result.code} بانتظار الموافقة`, { orderId });
  }
  return { orderId };
});

export const cancelOrder = callable(['customer'], async ({ uid, data }) => {
  const orderId = id(data.orderId);
  const order = await db.runTransaction(async (tx) => {
    const order = await readOrder(tx, orderId);
    if (order.userId !== uid) fail('الطلب غير موجود.', 'not-found');
    if (order.status !== ORDER.received) {
      fail('بدأ تجهيز الطلب ولا يمكن إلغاؤه من التطبيق.');
    }
    return writeStores(tx, orderId, order, cancelAll(order), null, {
      status: ORDER.cancelled,
      cancelledBy: 'customer',
    });
  });
  await notify(order.merchantIds, 'إلغاء طلب', `ألغى العميل الطلب رقم ${order.code}`, { orderId });
});

/**
 * Stars for each store and for the driver, once per delivered order. The
 * comment goes to the store owner and the admin only; customers see averages.
 */
export const rateOrder = callable(['customer'], async ({ uid, user, data }) => {
  const orderId = id(data.orderId);
  const stars = (value) => {
    const n = num(value, 'التقييم', { min: 1, max: 5 });
    if (!Number.isInteger(n)) fail('التقييم غير صحيح.', 'invalid-argument');
    return n;
  };
  const comment = typeof data.comment === 'string' ? data.comment.trim().slice(0, 300) : '';
  const driverStars = data.driver == null ? null : stars(data.driver);

  await db.runTransaction(async (tx) => {
    const order = await readOrder(tx, orderId);
    if (order.userId !== uid) fail('الطلب غير موجود.', 'not-found');
    if (order.status !== ORDER.delivered) fail('يمكن التقييم بعد التسليم.');
    if (order.rating) fail('قيّمت هذا الطلب من قبل. شكرًا لك!');
    const rated = Object.entries(data.stores ?? {})
      .filter(([m]) => order.stores[m]?.status === STORE.pickedUp)
      .map(([m, value]) => [m, stars(value)]);
    if (rated.length === 0 && driverStars === null) fail('اختر عدد النجوم أولًا.', 'invalid-argument');

    const merchants = rated.length
      ? await tx.getAll(...rated.map(([m]) => db.doc(`merchants/${m}`)))
      : [];
    const driverRef = db.doc(`drivers/${order.driverId}`);
    const driver = driverStars === null ? null : await tx.get(driverRef);

    const average = (snap, value) => {
      const count = snap.get('reviewsCount') ?? 0;
      const rating = ((snap.get('rating') ?? 0) * count + value) / (count + 1);
      return { rating: Math.round(rating * 1000) / 1000, reviewsCount: count + 1 };
    };
    rated.forEach(([m, value], i) => {
      if (!merchants[i].exists) return;
      tx.update(merchants[i].ref, average(merchants[i], value));
      tx.set(merchants[i].ref.collection('reviews').doc(orderId), {
        stars: value,
        comment,
        code: order.code,
        customerName: user.name ?? '',
        createdAt: now(),
      });
    });
    if (driver?.exists) tx.update(driverRef, average(driver, driverStars));
    tx.update(orderRef(orderId), {
      // Without the comment: the driver can read the order.
      rating: { stores: Object.fromEntries(rated), driver: driverStars },
    });
  });
});

// ─── Merchant ───────────────────────────────────────────────────────────────

const waitingForCustomer = (order, merchantId) => Boolean(order.changes?.[merchantId]);

const inMinutes = (minutes) => Timestamp.fromMillis(Date.now() + minutes * 60_000);

const MERCHANT_STEPS = {
  accept: { from: [STORE.received], to: STORE.preparing },
  ready: { from: [STORE.preparing], to: STORE.ready },
  reject: { from: [STORE.received, STORE.preparing], to: STORE.rejected },
};

export const merchantOrderAction = callable(['merchant'], async ({ uid, data }) => {
  const orderId = id(data.orderId);
  const step = MERCHANT_STEPS[data.action];
  if (!step) fail('إجراء غير معروف.', 'invalid-argument');
  const reason = data.action === 'reject' ? str(data.reason, 'سبب الرفض', { max: 200 }) : null;
  const minutes =
    data.action === 'accept' && data.minutes != null ? num(data.minutes, 'وقت التجهيز', { min: 1, max: 240 }) : null;

  const { before, after } = await db.runTransaction(async (tx) => {
    const before = await readOrder(tx, orderId);
    const store = before.stores[uid];
    if (!store) fail('الطلب غير موجود.', 'not-found');
    if (!before.active || !step.from.includes(store.status)) {
      fail('تغيّرت حالة الطلب بالفعل.');
    }
    if (data.action !== 'reject' && waitingForCustomer(before, uid)) {
      fail('انتظر رد العميل على التعديل، أو تراجع عنه أولًا.');
    }
    const config = await loadConfig(tx);
    const stores = { ...before.stores, [uid]: { ...store, status: step.to } };
    const finished = orderStatus(stores) === ORDER.rejected;
    const extra = {};
    if (reason) extra[`rejections.${uid}`] = reason;
    const driverRef = before.driverId && db.doc(`drivers/${before.driverId}`);
    if (finished && driverRef) tx.update(driverRef, { activeOrderId: null });
    const patches = minutes ? { [uid]: { readyAt: inMinutes(minutes) } } : {};
    const after = writeStores(tx, orderId, before, { [uid]: step.to }, config, extra, patches);
    return { before, after };
  });

  // The last store still preparing gave up after the rest was picked up: the
  // driver goes straight to the customer.
  if (after.status === ORDER.onTheWay) await openTracking(orderId, after);

  const name = after.stores[uid].name;
  const message = {
    accept: `بدأ ${name} تجهيز طلبك${minutes ? `، جاهز خلال ${minutes} دقيقة تقريبًا` : ''}`,
    ready: `طلبك من ${name} جاهز`,
    reject: `اعتذر ${name} عن الطلب: ${reason}`,
  }[data.action];
  await notify([after.userId], `طلب ${after.code}`, message, { orderId });
  if (data.action !== 'accept') {
    await notify([after.driverId], `طلب ${after.code}`, message.replace('طلبك', 'الطلب'), { orderId });
  }
  if (!before.openToDrivers) await notifyDrivers(orderId, after);
});

/** The store needs more time than it said. */
export const merchantDelay = callable(['merchant'], async ({ uid, data }) => {
  const orderId = id(data.orderId);
  const minutes = num(data.minutes, 'وقت التجهيز', { min: 1, max: 240 });
  const order = await db.runTransaction(async (tx) => {
    const order = await readOrder(tx, orderId);
    if (!order.active || order.stores[uid]?.status !== STORE.preparing) fail('تغيّرت حالة الطلب بالفعل.');
    const readyAt = inMinutes(minutes);
    tx.update(orderRef(orderId), { [`stores.${uid}.readyAt`]: readyAt, updatedAt: now() });
    tx.update(subOrderRef(orderId, uid), { readyAt, updatedAt: now() });
    return order;
  });
  await notify(
    [order.userId, order.driverId],
    `طلب ${order.code}`,
    `${order.stores[uid].name} يحتاج ${minutes} دقيقة لتجهيز الطلب`,
    { orderId },
  );
});

// ─── Missing items: the store proposes, the customer decides ────────────────

function readChanges(raw) {
  if (!Array.isArray(raw) || raw.length === 0 || raw.length > 60) fail('اختر الصنف الناقص أولًا.', 'invalid-argument');
  return raw.map((c) => {
    const index = num(c?.index, 'الصنف', { max: 60 });
    if (c.action === 'remove') return { index, action: 'remove' };
    const quantity = num(c.quantity, 'الكمية', { min: 1, max: 50 });
    if (!Number.isInteger(quantity)) fail('الكمية غير صحيحة.', 'invalid-argument');
    if (c.action === 'quantity') return { index, action: 'quantity', quantity };
    if (c.action !== 'replace') fail('التعديل غير معروف.', 'invalid-argument');
    return { index, action: 'replace', quantity, productId: id(c.productId, 'البديل'), options: readOptions(c.options) };
  });
}

/**
 * Something in the order is missing. Every price is read from the store's own
 * menu. A customer who chose "just remove what is missing" is not asked again
 * for removals; a substitute always needs a yes.
 */
export const proposeChange = callable(['merchant'], async ({ uid, data }) => {
  const orderId = id(data.orderId);
  const changeId = id(data.changeId, 'رقم التعديل');
  const wanted = readChanges(data.changes);
  const note = typeof data.note === 'string' ? data.note.trim().slice(0, 200) : '';
  const products = db.collection(`merchants/${uid}/products`);

  const result = await db.runTransaction(async (tx) => {
    const order = await readOrder(tx, orderId);
    const store = order.stores[uid];
    if (!store) fail('الطلب غير موجود.', 'not-found');
    if (order.changes?.[uid]?.id === changeId) return null; // retried request
    if (!order.active || ![STORE.received, STORE.preparing].includes(store.status)) {
      fail('لا يمكن تعديل الطلب في حالته الحالية.');
    }
    if (waitingForCustomer(order, uid)) fail('يوجد تعديل ينتظر رد العميل بالفعل.');
    const substitutes = wanted.filter((c) => c.action === 'replace');
    const found = substitutes.length ? await tx.getAll(...substitutes.map((c) => products.doc(c.productId))) : [];
    const config = await loadConfig(tx);

    const changes = wanted.map((c) => {
      const item = store.items[c.index];
      const base = { index: c.index, action: c.action, name: item?.name ?? '', was: item?.quantity ?? 0 };
      if (c.action === 'remove') return base;
      if (c.action === 'quantity') return { ...base, quantity: c.quantity };
      const product = found[substitutes.indexOf(c)].data();
      if (!product || product.isAvailable === false) fail('الصنف البديل غير متاح في المنيو.');
      return { ...base, item: orderItem(product, c) };
    });
    const items = check(() => applyChanges(store.items, changes));
    const subtotal = itemsTotal(items);

    const approved = order.ifMissing === 'remove' && substitutes.length === 0;
    if (approved) {
      const after = writeStores(tx, orderId, order, { [uid]: STORE.preparing }, config, {}, { [uid]: { items, subtotal } });
      return { before: order, after, approved };
    }
    const change = { id: changeId, changes, items, subtotal, note, createdAt: Timestamp.now() };
    tx.update(orderRef(orderId), { [`changes.${uid}`]: change, updatedAt: now() });
    tx.update(subOrderRef(orderId, uid), { change, updatedAt: now() });
    return { before: order, after: order, approved };
  });
  if (!result) return;

  if (data.soldOut === true) {
    // The rest of the customers should not order what is not there.
    const { items } = result.before.stores[uid];
    const missing = wanted.filter((c) => c.action !== 'quantity').map((c) => items[c.index].productId);
    await Promise.allSettled(
      [...new Set(missing)].map((p) => products.doc(p).update({ isAvailable: false, updatedAt: now() })),
    );
  }
  const { before, after, approved } = result;
  await notify(
    [after.userId],
    `طلب ${after.code}`,
    approved
      ? `${after.stores[uid].name} حذف الأصناف الناقصة كما اخترت. الإجمالي الآن ${after.total} ج.م`
      : `صنف ناقص عند ${after.stores[uid].name}. راجع التعديل ووافق أو ارفض`,
    { orderId },
  );
  if (approved && !before.openToDrivers) await notifyDrivers(orderId, after);
});

/** The store found the item after all. */
export const withdrawChange = callable(['merchant'], async ({ uid, data }) => {
  const orderId = id(data.orderId);
  await db.runTransaction(async (tx) => {
    const order = await readOrder(tx, orderId);
    if (!waitingForCustomer(order, uid)) fail('رد العميل على التعديل بالفعل.');
    tx.update(orderRef(orderId), { [`changes.${uid}`]: FieldValue.delete(), updatedAt: now() });
    tx.update(subOrderRef(orderId, uid), { change: null, updatedAt: now() });
  });
});

/**
 * Yes: the store prepares the changed items. No: this store leaves the order
 * and the other stores carry on.
 */
export const answerChange = callable(['customer'], async ({ uid, data }) => {
  const orderId = id(data.orderId);
  const merchantId = id(data.merchantId, 'المتجر');
  const changeId = id(data.changeId, 'رقم التعديل');
  if (typeof data.accept !== 'boolean') fail('اختر الموافقة أو الرفض.', 'invalid-argument');

  const { before, after } = await db.runTransaction(async (tx) => {
    const before = await readOrder(tx, orderId);
    if (before.userId !== uid) fail('الطلب غير موجود.', 'not-found');
    const change = before.changes?.[merchantId];
    if (!before.active || change?.id !== changeId) fail('هذا التعديل لم يعد قائمًا. راجع الطلب.');
    const config = await loadConfig(tx);
    if (data.accept) {
      const patches = { [merchantId]: { items: change.items, subtotal: change.subtotal } };
      return {
        before,
        after: writeStores(tx, orderId, before, { [merchantId]: STORE.preparing }, config, {}, patches),
      };
    }
    const stores = { ...before.stores, [merchantId]: { ...before.stores[merchantId], status: STORE.rejected } };
    if (orderStatus(stores) === ORDER.rejected && before.driverId) {
      tx.update(db.doc(`drivers/${before.driverId}`), { activeOrderId: null });
    }
    const extra = {
      [`rejections.${merchantId}`]: 'رفض العميل التعديل',
      ...(orderStatus(stores) === ORDER.rejected ? { cancelledBy: 'customer' } : {}),
    };
    return { before, after: writeStores(tx, orderId, before, { [merchantId]: STORE.rejected }, config, extra) };
  });

  if (after.status === ORDER.onTheWay) await openTracking(orderId, after);
  await notify(
    [merchantId, after.driverId],
    `طلب ${after.code}`,
    data.accept ? 'وافق العميل على التعديل. ابدأ التجهيز' : `رفض العميل التعديل، أُلغي طلب ${after.stores[merchantId].name}`,
    { orderId },
  );
  if (!before.openToDrivers) await notifyDrivers(orderId, after);
});

// ─── Problems: a store or a driver calls the admin for help ─────────────────

export const reportProblem = callable(['merchant', 'driver'], async ({ uid, role, user, data }) => {
  const orderId = id(data.orderId);
  const text = str(data.text, 'وصف المشكلة', { min: 3, max: 200 });
  const order = (await orderRef(orderId).get()).data();
  const mine = role === 'driver' ? order?.driverId === uid : Boolean(order?.stores[uid]);
  if (!mine) fail('الطلب غير موجود.', 'not-found');
  if (!order.active) fail('الطلب منتهٍ بالفعل.');
  await db.doc(`problems/${orderId}_${uid}`).set({
    orderId,
    code: order.code,
    role,
    name: role === 'driver' ? (user.name ?? '') : order.stores[uid].name,
    phone: user.phone ?? '',
    text,
    open: true,
    createdAt: now(),
  });
  const admins = await db.collection('users').where('role', '==', 'admin').limit(20).select().get();
  await notify(admins.docs.map((a) => a.id), `مشكلة في طلب ${order.code}`, text, { orderId });
});

export const adminResolveProblem = callable(['admin'], async ({ uid, data }) => {
  const ref = db.doc(`problems/${id(data.problemId, 'البلاغ')}`);
  if (!(await ref.get()).exists) fail('البلاغ غير موجود.', 'not-found');
  await ref.update({ open: false, resolvedBy: uid, resolvedAt: now() });
});

// ─── Driver ─────────────────────────────────────────────────────────────────

export const acceptDelivery = callable(['driver'], async ({ uid, user, data }) => {
  const orderId = id(data.orderId);
  const order = await db.runTransaction(async (tx) => {
    const order = await readOrder(tx, orderId);
    const driverRef = db.doc(`drivers/${uid}`);
    const driver = (await tx.get(driverRef)).data();
    if (!driver?.isActive) fail('حساب السائق موقوف. تواصل مع الإدارة.', 'permission-denied');
    if (order.driverId === uid) return order;
    if (driver.activeOrderId) fail('أكمل طلبك الحالي أولًا.');
    if (!driver.isOnline) fail('فعّل حالة «متاح» أولًا.');
    if (!order.openToDrivers) fail('استلم سائق آخر هذا الطلب.');
    assign(tx, orderId, order, uid, user);
    return order;
  });
  await notify(
    [order.userId, ...order.merchantIds],
    `طلب ${order.code}`,
    `السائق ${user.name ?? ''} في الطريق إلى المتجر`,
    { orderId },
  );
});

function assign(tx, orderId, order, driverId, driver) {
  tx.update(orderRef(orderId), {
    driverId,
    driverName: driver.name ?? 'السائق',
    driverPhone: driver.phone ?? '',
    openToDrivers: false,
    updatedAt: now(),
    'times.driverAssigned': now(),
  });
  tx.update(db.doc(`drivers/${driverId}`), { activeOrderId: orderId });
  setDriverName(tx, orderId, order, driver.name ?? 'السائق');
}

function setDriverName(tx, orderId, order, driverName) {
  for (const [merchantId, store] of Object.entries(order.stores)) {
    if (store.status !== STORE.rejected) {
      tx.update(subOrderRef(orderId, merchantId), { driverName });
    }
  }
}

/** Returns the order to the open list. Only possible before the first pickup. */
function unassign(tx, orderId, order) {
  if (Object.values(order.stores).some((s) => s.status === STORE.pickedUp)) {
    fail('استلم السائق جزءًا من الطلب، ولا يمكن تغييره الآن.');
  }
  tx.update(orderRef(orderId), {
    driverId: null,
    driverName: null,
    driverPhone: null,
    openToDrivers: isOpenToDrivers(order.stores, null),
    updatedAt: now(),
    'times.driverAssigned': FieldValue.delete(),
  });
  tx.update(db.doc(`drivers/${order.driverId}`), { activeOrderId: null });
  setDriverName(tx, orderId, order, null);
}

export const releaseDelivery = callable(['driver'], async ({ uid, data }) => {
  const orderId = id(data.orderId);
  const order = await db.runTransaction(async (tx) => {
    const order = await readOrder(tx, orderId);
    if (order.driverId !== uid || !order.active) fail('الطلب ليس معك.');
    unassign(tx, orderId, order);
    return { ...order, driverId: null };
  });
  await notifyDrivers(orderId, order);
});

export const pickUpFromStore = callable(['driver'], async ({ uid, data }) => {
  const orderId = id(data.orderId);
  const merchantId = id(data.merchantId, 'المتجر');
  const order = await db.runTransaction(async (tx) => {
    const order = await readOrder(tx, orderId);
    if (order.driverId !== uid || !order.active) fail('الطلب ليس معك.');
    const store = order.stores[merchantId];
    if (!store) fail('المتجر غير موجود في الطلب.', 'not-found');
    if (store.status === STORE.pickedUp) return null; // repeated tap
    if (store.status !== STORE.ready) fail('المتجر لم يجهّز الطلب بعد.');
    const config = await loadConfig(tx);
    return writeStores(tx, orderId, order, { [merchantId]: STORE.pickedUp }, config);
  });
  if (!order) return;
  if (order.status === ORDER.onTheWay) {
    await openTracking(orderId, order);
    await notify([order.userId], `طلب ${order.code}`, 'السائق في الطريق إليك', { orderId });
  }
});

export const driverArrived = callable(['driver'], async ({ uid, data }) => {
  const orderId = id(data.orderId);
  const order = await db.runTransaction(async (tx) => {
    const order = await readOrder(tx, orderId);
    if (order.driverId !== uid) fail('الطلب ليس معك.');
    if (order.status === ORDER.arrived) return null;
    if (order.status !== ORDER.onTheWay) fail('استلم الطلب من كل المتاجر أولًا.');
    tx.update(orderRef(orderId), {
      status: ORDER.arrived,
      updatedAt: now(),
      'times.arrived': now(),
    });
    return order;
  });
  if (order) await notify([order.userId], `طلب ${order.code}`, 'السائق وصل', { orderId });
});

/** Closes the order and posts every party's money in the same transaction. */
export const completeDelivery = callable(['driver'], async ({ uid, data }) => {
  const orderId = id(data.orderId);
  const order = await db.runTransaction(async (tx) => {
    const order = await readOrder(tx, orderId);
    if (order.driverId !== uid) fail('الطلب ليس معك.');
    if (order.status === ORDER.delivered) return null; // repeated tap: post once
    if (order.status !== ORDER.arrived && order.status !== ORDER.onTheWay) {
      fail('لا يمكن إنهاء الطلب في حالته الحالية.');
    }
    const config = await loadConfig(tx);
    const result = settle(order, config);
    const day = dayKey();

    tx.update(orderRef(orderId), {
      status: ORDER.delivered,
      active: false,
      updatedAt: now(),
      'times.delivered': now(),
    });
    tx.update(db.doc(`drivers/${uid}`), { activeOrderId: null });

    post(tx, uid, orderId, day, {
      type: 'driver',
      name: order.driverName,
      code: order.code,
      earned: result.driver.earning,
      collected: result.driver.cash,
      balanceChange: result.driver.balanceChange,
    });
    for (const m of result.merchants) {
      post(tx, m.id, orderId, day, {
        type: 'merchant',
        name: order.stores[m.id].name,
        code: order.code,
        earned: m.net,
        sales: m.sales,
        balanceChange: m.net,
        items: order.stores[m.id].items,
      });
      tx.update(subOrderRef(orderId, m.id), { delivered: true, updatedAt: now() });
    }
    const minutes = order.createdAt ? Math.round((Date.now() - order.createdAt.toMillis()) / 60_000) : 0;
    countToday(
      tx,
      {
        orders: add(1),
        sales: add(order.subtotal),
        deliveryFees: add(order.deliveryFee),
        platform: add(result.platform),
        commission: add(money(result.merchants.reduce((sum, m) => sum + m.commission, 0))),
        minutes: add(minutes),
        stores: Object.fromEntries(
          result.merchants.map((m) => [
            m.id,
            { name: order.stores[m.id].name, orders: add(1), amount: add(m.sales) },
          ]),
        ),
        drivers: { [uid]: { name: order.driverName, orders: add(1), amount: add(result.driver.earning) } },
      },
      day,
    );
    return order;
  });
  await track(orderId).remove(); // the last position is not kept
  if (order) {
    await notify([order.userId], `طلب ${order.code}`, 'تم التسليم. بالهنا والشفا!', { orderId });
  }
});

/** One ledger line, the running account and the day's totals. */
function post(tx, accountId, orderId, day, entry) {
  const { type, name, code, earned, sales = 0, collected = 0, balanceChange, items = [] } = entry;
  // The same product with different options is one line of the report.
  const products = {};
  for (const i of items) {
    const p = (products[i.productId] ??= { name: i.name, quantity: 0, amount: 0 });
    p.quantity += i.quantity;
    p.amount = money(p.amount + i.price * i.quantity);
  }
  for (const p of Object.values(products)) Object.assign(p, { quantity: add(p.quantity), amount: add(p.amount) });
  const account = db.doc(`accounts/${accountId}`);
  tx.set(
    account,
    {
      type,
      name,
      earned: add(earned),
      collected: add(collected),
      balance: add(balanceChange),
      orders: add(1),
      updatedAt: now(),
    },
    { merge: true },
  );
  tx.set(account.collection('entries').doc(orderId), {
    kind: 'order',
    code,
    earned,
    sales,
    collected,
    balanceChange,
    createdAt: now(),
  });
  tx.set(
    account.collection('days').doc(day),
    {
      orders: add(1),
      earned: add(earned),
      sales: add(sales),
      collected: add(collected),
      hours: { [cairoHour()]: add(1) },
      ...(items.length ? { products } : {}),
    },
    { merge: true },
  );
}

// ─── Admin ──────────────────────────────────────────────────────────────────

export const adminOrderAction = callable(['admin'], async (actor) => {
  const { data } = actor;
  const orderId = id(data.orderId);
  if (!['cancel', 'unassign', 'assign'].includes(data.action)) {
    fail('إجراء غير معروف.', 'invalid-argument');
  }
  const reason = data.action === 'cancel' ? str(data.reason, 'سبب الإلغاء') : null;
  const order = await db.runTransaction(async (tx) => {
    const order = await readOrder(tx, orderId);
    if (!order.active) fail('الطلب منتهٍ بالفعل.');

    if (data.action === 'cancel') {
      if (order.driverId) tx.update(db.doc(`drivers/${order.driverId}`), { activeOrderId: null });
      writeStores(tx, orderId, order, cancelAll(order), null, {
        status: ORDER.cancelled,
        cancelledBy: 'admin',
        cancelReason: reason,
      });
    } else if (data.action === 'unassign') {
      if (!order.driverId) fail('لا يوجد سائق على الطلب.');
      unassign(tx, orderId, order);
    } else {
      const driverId = id(data.driverId, 'السائق');
      if (order.driverId) fail('ألغِ إسناد السائق الحالي أولًا.');
      if (!isOpenToDrivers(order.stores, null)) fail('المتاجر لم ترد على الطلب بعد.');
      const [driver, profile] = await tx.getAll(
        db.doc(`drivers/${driverId}`),
        db.doc(`users/${driverId}`),
      );
      if (!driver.data()?.isActive) fail('السائق غير متاح.');
      if (driver.data().activeOrderId) fail('السائق معه طلب آخر.');
      assign(tx, orderId, order, driverId, profile.data() ?? {});
    }
    audit(tx, actor, `order.${data.action}`, orderId, { code: order.code, reason });
    return order;
  });
  if (data.action === 'cancel') {
    await track(orderId).remove();
    await notify(
      [order.userId, order.driverId, ...order.merchantIds],
      `طلب ${order.code}`,
      `ألغت الإدارة الطلب: ${reason}`,
      { orderId },
    );
  } else {
    await notify([data.driverId ?? order.driverId], `طلب ${order.code}`, 'حدّثت الإدارة إسناد الطلب', {
      orderId,
    });
  }
});
