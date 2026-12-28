import { FieldValue } from 'firebase-admin/firestore';
import {
  ORDER,
  STORE,
  dayKey,
  isFinished,
  isOpenToDrivers,
  isStoreOpen,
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
 * own copies together, so all parties always see the same thing.
 */
function writeStores(tx, orderId, order, statuses, config, extra = {}) {
  const stores = { ...order.stores };
  for (const [merchantId, status] of Object.entries(statuses)) {
    stores[merchantId] = { ...stores[merchantId], status };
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
    status,
    active: !finished,
    openToDrivers: !finished && isOpenToDrivers(stores, driverId),
    updatedAt: now(),
    [`times.${status}`]: order.times?.[status] ?? now(),
  });
  for (const [merchantId, storeStatus] of Object.entries(statuses)) {
    tx.update(subOrderRef(orderId, merchantId), {
      status: storeStatus,
      active: storeStatus === STORE.preparing || storeStatus === STORE.ready,
      updatedAt: now(),
    });
  }
  return { ...order, ...extra, ...amounts, stores, status };
}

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
      const options = check(() => pickOptions(p, line.options));
      const price = money(unitPrice(p) + options.price);
      const store = stores[line.merchantId];
      store.items.push({
        productId: line.productId,
        name: p.name,
        imageUrl: p.imageUrl ?? '',
        price,
        quantity: line.quantity,
        options: options.names,
        selection: line.options, // lets the customer order the same again
        notes: line.notes,
      });
      store.subtotal = money(store.subtotal + price * line.quantity);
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
        items: stores[merchantId].items,
        subtotal: stores[merchantId].subtotal,
        status: STORE.received,
        active: true,
        driverName: null,
        createdAt: now(),
        updatedAt: now(),
      });
    }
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

  const { before, after } = await db.runTransaction(async (tx) => {
    const before = await readOrder(tx, orderId);
    const store = before.stores[uid];
    if (!store) fail('الطلب غير موجود.', 'not-found');
    if (!before.active || !step.from.includes(store.status)) {
      fail('تغيّرت حالة الطلب بالفعل.');
    }
    const config = await loadConfig(tx);
    const stores = { ...before.stores, [uid]: { ...store, status: step.to } };
    const finished = orderStatus(stores) === ORDER.rejected;
    const extra = {};
    if (reason) extra[`rejections.${uid}`] = reason;
    const driverRef = before.driverId && db.doc(`drivers/${before.driverId}`);
    if (finished && driverRef) tx.update(driverRef, { activeOrderId: null });
    const after = writeStores(tx, orderId, before, { [uid]: step.to }, config, extra);
    return { before, after };
  });

  // The last store still preparing gave up after the rest was picked up: the
  // driver goes straight to the customer.
  if (after.status === ORDER.onTheWay) await openTracking(orderId, after);

  const name = after.stores[uid].name;
  const message = {
    accept: `بدأ ${name} تجهيز طلبك`,
    ready: `طلبك من ${name} جاهز`,
    reject: `اعتذر ${name} عن الطلب: ${reason}`,
  }[data.action];
  await notify([after.userId], `طلب ${after.code}`, message, { orderId });
  if (data.action !== 'accept') {
    await notify([after.driverId], `طلب ${after.code}`, message.replace('طلبك', 'الطلب'), { orderId });
  }
  if (!before.openToDrivers) await notifyDrivers(orderId, after);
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
      });
      tx.update(subOrderRef(orderId, m.id), { delivered: true, updatedAt: now() });
    }
    tx.set(
      db.doc(`stats/${day}`),
      {
        orders: add(1),
        sales: add(order.subtotal),
        deliveryFees: add(order.deliveryFee),
        platform: add(result.platform),
      },
      { merge: true },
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
  const { type, name, code, earned, sales = 0, collected = 0, balanceChange } = entry;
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
    { orders: add(1), earned: add(earned), collected: add(collected) },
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
