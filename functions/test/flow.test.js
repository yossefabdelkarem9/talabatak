import assert from 'node:assert/strict';
import test, { before } from 'node:test';
import { ref, get, set, serverTimestamp } from 'firebase/database';
import { doc, updateDoc } from 'firebase/firestore';
import { login, newId } from './client.js';

let customer, driver, driver2, admin;
const store = {};

before(async () => {
  [customer, driver, driver2, admin, store.s1, store.s2, store.s3, store.s4] = await Promise.all(
    ['customer', 'driver', 'driver2', 'admin', 'store1', 'store2', 'store3', 'store4'].map((n) =>
      login(`${n}@talabatak.test`),
    ),
  );
  for (const d of [driver, driver2]) await updateDoc(doc(d.db, `drivers/${d.uid}`), { isOnline: true });
});

const MEDIUM = [{ group: 'الحجم', choice: 'وسط' }]; // required for store2/p1
const line = (merchantId, productId, quantity = 1, options) => ({
  merchantId, productId, quantity, options: options ?? (merchantId === 'store2' && productId === 'p1' ? MEDIUM : []),
});
const place = async (items, expectedTotal, extra = {}) => {
  const orderId = newId();
  await customer.call('createOrder', { orderId, addressId: 'home', items, expectedTotal, ...extra });
  return orderId;
};
const order = (id) => admin.read(`orders/${id}`);
const act = (s, orderId, action, reason) => s.call('merchantOrderAction', { orderId, action, reason });

test('two stores: full trip, live location, money', async () => {
  const before = {
    d: await driver.read('accounts/driver1'),
    s1: await store.s1.read('accounts/store1'),
    s2: await store.s2.read('accounts/store2'),
  };
  // 480 (discounted) + 2×110 + 15 delivery
  const id = await place([line('store1', 'p1'), line('store2', 'p1', 2)], 715);
  let o = await customer.read(`orders/${id}`);
  assert.equal(o.status, 'received');
  assert.deepEqual([o.subtotal, o.deliveryFee, o.total], [700, 15, 715]);

  await act(store.s1, id, 'accept');
  o = await customer.read(`orders/${id}`);
  assert.equal(o.status, 'preparing', 'the customer sees the store accepting');
  assert.equal(o.openToDrivers, false, 'second store has not answered');
  await assert.rejects(driver.read(`orders/${id}`), /permission/i);
  await assert.rejects(driver.call('acceptDelivery', { orderId: id }), /استلم سائق آخر/);

  await act(store.s2, id, 'accept');
  assert.equal((await driver.read(`orders/${id}`)).openToDrivers, true);
  await assert.rejects(driver.read(`orders/${id}/private/contact`), /permission/i, 'no phone before accepting');

  // Two drivers race: exactly one wins.
  const race = await Promise.allSettled([driver, driver2].map((d) => d.call('acceptDelivery', { orderId: id })));
  assert.equal(race.filter((r) => r.status === 'fulfilled').length, 1);
  const [win, lose] = race[0].status === 'fulfilled' ? [driver, driver2] : [driver2, driver];
  await assert.rejects(lose.read(`orders/${id}`), /permission/i);
  const contact = await win.read(`orders/${id}/private/contact`);
  assert.equal(contact.phone, '+201000000001');
  assert.match(contact.address, /الدور 3، شقة 8/);
  await win.call('releaseDelivery', { orderId: id });
  assert.equal((await order(id)).openToDrivers, true);
  await driver.call('acceptDelivery', { orderId: id });

  await assert.rejects(driver.call('pickUpFromStore', { orderId: id, merchantId: 'store1' }), /لم يجهّز/);
  await act(store.s1, id, 'ready');
  await driver.call('pickUpFromStore', { orderId: id, merchantId: 'store1' });
  await assert.rejects(driver.call('completeDelivery', { orderId: id }), /لا يمكن/);
  await assert.rejects(driver.call('releaseDelivery', { orderId: id }), /استلم السائق/);
  await act(store.s2, id, 'ready');
  const position = { lat: 30.04, lng: 31.21, t: serverTimestamp() };
  await assert.rejects(set(ref(driver.rtdb, `tracks/${id}/pos`), position), /permission/i, 'not tracked yet');
  await driver.call('pickUpFromStore', { orderId: id, merchantId: 'store2' });
  assert.equal((await customer.read(`orders/${id}`)).status, 'onTheWay');

  await set(ref(driver.rtdb, `tracks/${id}/pos`), position);
  await set(ref(driver.rtdb, `tracks/${id}/pos`), { ...position, lat: 30.05 });
  const seen = await get(ref(customer.rtdb, `tracks/${id}/pos`));
  assert.equal(seen.val().lat, 30.05, 'only the latest position exists');
  await assert.rejects(get(ref(store.s1.rtdb, `tracks/${id}`)), /permission/i);
  await assert.rejects(set(ref(driver2.rtdb, `tracks/${id}/pos`), position), /permission/i);

  await driver.call('driverArrived', { orderId: id });
  await Promise.all([1, 2].map(() => driver.call('completeDelivery', { orderId: id }))); // double tap
  o = await order(id);
  assert.equal(o.status, 'delivered');
  assert.equal(o.active, false);
  assert.equal((await get(ref(admin.rtdb, `tracks/${id}`))).exists(), false, 'location is erased');
  await assert.rejects(driver.read(`orders/${id}/private/contact`), /permission/i, 'contact closed after delivery');

  const d = await driver.read('accounts/driver1');
  assert.equal(d.earned - before.d.earned, 15);
  assert.equal(d.collected - before.d.collected, 715);
  assert.equal(d.balance - before.d.balance, -700);
  assert.equal((await store.s1.read('accounts/store1')).balance - before.s1.balance, 480);
  assert.equal((await store.s2.read('accounts/store2')).balance - before.s2.balance, 220);
  assert.equal((await driver.read('drivers/driver1')).activeOrderId, null);
});

test('three stores cost 25; a rejection drops its items and the extra fee', async () => {
  const id = await place([line('store2', 'p1'), line('store3', 'p1'), line('store4', 'p1')], 110 + 45 + 120 + 25);
  await assert.rejects(act(store.s4, id, 'reject'), /سبب الرفض/);
  await act(store.s4, id, 'reject', 'الصنف غير متوفر');
  let o = await customer.read(`orders/${id}`);
  assert.deepEqual([o.deliveryFee, o.total, o.status], [15, 170, 'received']);
  assert.equal(o.rejections.store4, 'الصنف غير متوفر');
  await act(store.s2, id, 'reject', 'زحمة');
  await act(store.s3, id, 'reject', 'زحمة');
  o = await customer.read(`orders/${id}`);
  assert.deepEqual([o.status, o.active], ['rejected', false]);
});

test('customer can cancel only before preparation, and every store sees it', async () => {
  const id = await place([line('store2', 'p1'), line('store3', 'p1')], 170);
  await customer.call('cancelOrder', { orderId: id });
  assert.equal((await store.s2.read(`sub_orders/${id}_store2`)).status, 'cancelled');
  assert.equal((await store.s3.read(`sub_orders/${id}_store3`)).active, false);
  await assert.rejects(act(store.s2, id, 'accept'), /تغيّرت حالة/);

  const id2 = await place([line('store2', 'p1')], 125);
  await act(store.s2, id2, 'accept');
  await assert.rejects(customer.call('cancelOrder', { orderId: id2 }), /لا يمكن إلغاؤه/);
  await assert.rejects(admin.call('adminOrderAction', { orderId: id2, action: 'cancel' }), /سبب الإلغاء/);
  await admin.call('adminOrderAction', { orderId: id2, action: 'cancel', reason: 'تجربة' });
  assert.equal((await customer.read(`orders/${id2}`)).status, 'cancelled');
});

test('server refuses bad orders', async () => {
  await assert.rejects(place([line('store2', 'p1')], 1), /تغيّرت الأسعار/);
  await assert.rejects(place([line('store1', 'p6')], 30), /الحد الأدنى/);
  await assert.rejects(place([line('store2', 'p1', -5)], 0), /الكمية/);
  await assert.rejects(place([line('store2', 'p1', 1.5)], 180), /الكمية/);
  await assert.rejects(place([line('store2', 'nope')], 15), /غير متاح/);
  await assert.rejects(place([line('../users', 'p1')], 15), /غير صحيح/);
  await assert.rejects(place([], 0), /فارغة/);
  await updateDoc(doc(store.s3.db, 'merchants/store3'), { isOpen: false });
  await assert.rejects(place([line('store3', 'p1')], 60), /مغلق/);
  await updateDoc(doc(store.s3.db, 'merchants/store3'), { isOpen: true });
});

test('a retried order is not created twice; active orders are limited', async () => {
  const orderId = newId();
  const request = { orderId, addressId: 'home', items: [line('store2', 'p1')], expectedTotal: 125 };
  await customer.call('createOrder', request);
  await customer.call('createOrder', request);
  const others = [await place([line('store2', 'p1')], 125), await place([line('store2', 'p1')], 125)];
  await assert.rejects(place([line('store2', 'p1')], 125), /طلبات جارية/);
  for (const id of [orderId, ...others]) await customer.call('cancelOrder', { orderId: id });
});

test('admin assigns, unassigns, records payments once', async () => {
  const id = await place([line('store2', 'p1')], 125);
  await act(store.s2, id, 'accept');
  await admin.call('adminOrderAction', { orderId: id, action: 'assign', driverId: 'driver2' });
  assert.equal((await customer.read(`orders/${id}`)).driverId, 'driver2');
  await admin.call('adminOrderAction', { orderId: id, action: 'unassign' });
  assert.equal((await order(id)).openToDrivers, true);
  await admin.call('adminOrderAction', { orderId: id, action: 'cancel', reason: 'تجربة' });

  const start = await driver.read('accounts/driver1');
  const payment = { accountId: 'driver1', paymentId: newId(), amount: 100.5, direction: 'in' };
  await admin.call('adminRecordPayment', payment);
  await admin.call('adminRecordPayment', payment);
  const end = await driver.read('accounts/driver1');
  assert.equal(end.balance - start.balance, 100.5);
  assert.equal(end.paidIn - start.paidIn, 100.5);
  await assert.rejects(driver.call('adminRecordPayment', { ...payment, paymentId: newId() }), /صلاحية/);
});

test('admin changes fees; creates and blocks staff', async () => {
  await admin.call('adminSaveConfig', { extraStoreFee: 12 });
  const id = await place([line('store2', 'p1'), line('store3', 'p1'), line('store4', 'p1')], 275 + 27);
  await customer.call('cancelOrder', { orderId: id });
  await admin.call('adminSaveConfig', { extraStoreFee: 10 });
  await assert.rejects(admin.call('adminSaveConfig', { commissionPercent: 101 }), /غير صحيح/);

  const email = `${newId()}@talabatak.test`;
  const { uid } = await admin.call('adminSaveStaff', {
    role: 'driver', name: 'سائق جديد', phone: '01012345678', email, password: 'Test@1234',
  });
  const fresh = await login(email);
  assert.equal((await fresh.read(`drivers/${uid}`)).isActive, true);
  await updateDoc(doc(fresh.db, `drivers/${uid}`), { isOnline: true });
  await admin.call('adminSetBlocked', { uid, blocked: true });
  await assert.rejects(fresh.call('acceptDelivery', { orderId: 'x' }), /موقوف/);
  await assert.rejects(login(email), /disabled/);
});

/** Takes an order of ready stores all the way to the customer. */
const deliver = async (id, stores, who = driver) => {
  for (const s of stores) await act(store[s], id, 'accept');
  await who.call('acceptDelivery', { orderId: id });
  for (const s of stores) {
    await act(store[s], id, 'ready');
    await who.call('pickUpFromStore', { orderId: id, merchantId: store[s].uid });
  }
  await who.call('completeDelivery', { orderId: id });
};

test('sizes and extras are priced by the server', async () => {
  const big = [{ group: 'الحجم', choice: 'كبير' }, { group: 'إضافات', choice: 'جبنة زيادة' }];
  // The same pizza twice with different choices is two lines.
  const id = await place([line('store2', 'p1', 2, big), line('store2', 'p1', 1)], 165 * 2 + 110 + 15);
  const { items } = (await customer.read(`orders/${id}`)).stores.store2;
  assert.deepEqual(items.map((i) => [i.price, i.options]), [[165, ['كبير', 'جبنة زيادة']], [110, ['وسط']]]);
  await customer.call('cancelOrder', { orderId: id });
  await assert.rejects(place([line('store2', 'p1', 1, [])], 125), /اختر «الحجم»/);
  await assert.rejects(place([line('store2', 'p1', 1, big), line('store2', 'p1', 1, [...big].reverse())], 345), /مكرر/);
  await assert.rejects(place([line('store3', 'p1', 1, big)], 60), /تغيّرت اختيارات/);
});

test('rating: once, only after delivery; comment stays private', async () => {
  const id = await place([line('store3', 'p1')], 60);
  const rate = { orderId: id, stores: { store3: 1, store4: 1 }, driver: 5, comment: 'اللبن وصل متأخر' };
  await assert.rejects(customer.call('rateOrder', rate), /بعد التسليم/);
  await deliver(id, ['s3']);
  const before = await customer.read('merchants/store3');
  const other = await customer.read('merchants/store4');
  await assert.rejects(customer.call('rateOrder', { ...rate, stores: { store3: 6 } }), /التقييم/);
  await assert.rejects(driver.call('rateOrder', rate), /غير موجود/);
  await customer.call('rateOrder', rate);
  await assert.rejects(customer.call('rateOrder', rate), /من قبل/);
  const after = await customer.read('merchants/store3');
  assert.equal(after.reviewsCount, before.reviewsCount + 1);
  assert.ok(after.rating < before.rating);
  assert.equal((await customer.read('merchants/store4')).reviewsCount, other.reviewsCount); // not in the order
  assert.equal((await store.s3.read(`merchants/store3/reviews/${id}`)).comment, 'اللبن وصل متأخر');
  await assert.rejects(customer.read(`merchants/store3/reviews/${id}`), /permission/i);
  assert.equal((await driver.read('drivers/driver1')).rating, 5);
  assert.ok(!JSON.stringify(await driver.read(`orders/${id}`)).includes(rate.comment));
});

test('last store gives up after the others were picked up: tracking still opens', async () => {
  const id = await place([line('store2', 'p1'), line('store3', 'p1')], 170);
  await act(store.s2, id, 'accept');
  await act(store.s3, id, 'accept');
  await driver.call('acceptDelivery', { orderId: id });
  await act(store.s2, id, 'ready');
  await driver.call('pickUpFromStore', { orderId: id, merchantId: 'store2' });
  await act(store.s3, id, 'reject', 'خلص');
  assert.equal((await customer.read(`orders/${id}`)).status, 'onTheWay');
  await set(ref(driver.rtdb, `tracks/${id}/pos`), { lat: 30, lng: 31, t: serverTimestamp() });
  await driver.call('completeDelivery', { orderId: id });
});

test('emergency stop, opening hours and staff corrections', async () => {
  await admin.call('adminSaveConfig', { acceptingOrders: false, closedMessage: 'إجازة العيد' });
  await assert.rejects(place([line('store3', 'p1')], 60), /إجازة العيد/);
  await admin.call('adminSaveConfig', { acceptingOrders: true, closedMessage: '' });

  const shop = doc(store.s3.db, 'merchants/store3');
  const minutes = new Date().getUTCHours() * 60;
  const closedNow = { from: (minutes + 360) % 1440, to: (minutes + 420) % 1440, days: [0, 1, 2, 3, 4, 5, 6] };
  await updateDoc(shop, { hours: closedNow });
  await assert.rejects(place([line('store3', 'p1')], 60), /مغلق/);
  await assert.rejects(updateDoc(shop, { hours: { from: -5, to: 9999, days: [] } }), /permission/i);
  await updateDoc(shop, { hours: null });

  const email = `${newId()}@talabatak.test`;
  const { uid } = await admin.call('adminSaveStaff', {
    role: 'driver', name: 'سائق', phone: '01012345678', email, password: 'Old@12345',
  });
  await admin.call('adminUpdateStaff', { uid, name: 'اسم جديد', phone: '01112345678', password: 'Test@1234' });
  const fresh = await login(email);
  assert.equal((await fresh.read(`drivers/${uid}`)).name, 'اسم جديد');
  assert.equal((await fresh.read(`accounts/${uid}`)).name, 'اسم جديد');
  await admin.call('adminUpdateStaff', { uid: 'store3', name: 'صاحب ماركت البيت', phone: '01200000003', categoryIds: ['supermarket', 'sweets'] });
  assert.deepEqual((await customer.read('merchants/store3')).categoryIds, ['supermarket', 'sweets']);
  await assert.rejects(admin.call('adminUpdateStaff', { uid: 'customer1', name: 'سس', phone: '01200000003' }), /ليس حساب عمل/);
  await assert.rejects(store.s3.call('adminUpdateStaff', { uid, name: 'سس', phone: '01200000003' }), /صلاحية/);
});

const propose = (s, orderId, changes, extra = {}) => {
  const changeId = newId();
  return s.call('proposeChange', { orderId, changeId, changes, ...extra }).then(() => changeId);
};
const answer = (orderId, merchantId, changeId, accept) =>
  customer.call('answerChange', { orderId, merchantId, changeId, accept });

test('missing item: the store proposes, the customer accepts, the store is paid the new total', async () => {
  const today = new Intl.DateTimeFormat('en-CA', { timeZone: 'Africa/Cairo' }).format(new Date());
  const start = (await admin.read(`stats/${today}`)) ?? {};
  // store3: 2 milk (45), 1 rice (38); store2: one pizza (110)
  const id = await place([line('store3', 'p1', 2), line('store3', 'p3'), line('store2', 'p1')], 128 + 110 + 15);
  await assert.rejects(propose(store.s2, id, [{ index: 0, action: 'remove' }]), /لا يتبقى/);
  await assert.rejects(propose(store.s4, id, [{ index: 0, action: 'remove' }]), /غير موجود/);
  await assert.rejects(propose(store.s3, id, [{ index: 0, action: 'replace', productId: 'nope', quantity: 1 }]), /البديل/);
  const changeId = await propose(
    store.s3, id,
    [{ index: 0, action: 'quantity', quantity: 1 }, { index: 1, action: 'replace', productId: 'p4', quantity: 1 }],
    { note: 'الأرز خلص', soldOut: true },
  );
  let o = await customer.read(`orders/${id}`);
  assert.deepEqual([o.total, o.changes.store3.subtotal, o.changes.store3.note], [253, 135, 'الأرز خلص']);
  assert.equal((await store.s3.read(`sub_orders/${id}_store3`)).change.id, changeId);
  assert.equal((await customer.read('merchants/store3/products/p3')).isAvailable, false, 'marked as sold out');
  assert.equal((await customer.read('merchants/store3/products/p1')).isAvailable, true);
  await updateDoc(doc(store.s3.db, 'merchants/store3/products/p3'), { isAvailable: true });

  await assert.rejects(act(store.s3, id, 'accept'), /انتظر رد العميل/);
  await assert.rejects(propose(store.s3, id, [{ index: 0, action: 'remove' }]), /ينتظر رد العميل/);
  await assert.rejects(answer(id, 'store3', 'other', true), /لم يعد قائمًا/);
  await assert.rejects(store.s3.call('answerChange', { orderId: id, merchantId: 'store3', changeId, accept: true }), /غير موجود/);
  await answer(id, 'store3', changeId, true);
  await assert.rejects(answer(id, 'store3', changeId, false), /لم يعد قائمًا/);

  o = await customer.read(`orders/${id}`);
  assert.deepEqual([o.stores.store3.status, o.subtotal, o.total], ['preparing', 245, 260]);
  assert.deepEqual(o.stores.store3.items.map((i) => i.quantity), [1, 1]);
  assert.deepEqual(o.changes, {});
  const sub = await store.s3.read(`sub_orders/${id}_store3`);
  assert.deepEqual([sub.subtotal, sub.change, sub.status], [135, null, 'preparing']);

  const before = await store.s3.read('accounts/store3');
  await act(store.s2, id, 'accept');
  await driver.call('acceptDelivery', { orderId: id });
  for (const s of ['s2', 's3']) {
    await act(store[s], id, 'ready');
    await driver.call('pickUpFromStore', { orderId: id, merchantId: store[s].uid });
  }
  await driver.call('completeDelivery', { orderId: id });
  assert.equal((await store.s3.read('accounts/store3')).balance - before.balance, 135);

  const end = await admin.read(`stats/${today}`);
  assert.equal(end.orders - (start.orders ?? 0), 1);
  assert.equal(end.sales - (start.sales ?? 0), 245);
  assert.ok(end.placed > (start.placed ?? 0));
  assert.equal(end.stores.store3.name, 'ماركت البيت');
  assert.equal((await store.s3.read(`accounts/store3/days/${today}`)).products.p4.name, 'زيت 1 لتر');
});

test('the customer refuses a change: that store leaves, the rest goes on', async () => {
  const id = await place([line('store3', 'p1', 2), line('store2', 'p1')], 90 + 110 + 15);
  await act(store.s3, id, 'accept');
  let changeId = await propose(store.s3, id, [{ index: 0, action: 'quantity', quantity: 1 }]); // found out while preparing
  await store.s3.call('withdrawChange', { orderId: id });
  await assert.rejects(answer(id, 'store3', changeId, true), /لم يعد قائمًا/);
  changeId = await propose(store.s3, id, [{ index: 0, action: 'quantity', quantity: 1 }]);
  await answer(id, 'store3', changeId, false);
  const o = await customer.read(`orders/${id}`);
  assert.deepEqual([o.stores.store3.status, o.total, o.active], ['rejected', 125, true]);
  assert.match(o.rejections.store3, /رفض العميل/);
  await customer.call('cancelOrder', { orderId: id });

  // The only store of the order: the whole order ends and its driver is free.
  const alone = await place([line('store3', 'p1', 2)], 105);
  await act(store.s3, alone, 'accept');
  await driver.call('acceptDelivery', { orderId: alone });
  await answer(alone, 'store3', await propose(store.s3, alone, [{ index: 0, action: 'quantity', quantity: 1 }]), false);
  assert.equal((await customer.read(`orders/${alone}`)).status, 'rejected');
  assert.equal((await driver.read('drivers/driver1')).activeOrderId, null);
});

test('"just remove what is missing" needs no answer, a substitute still does', async () => {
  const id = await place([line('store3', 'p1', 2), line('store3', 'p4')], 90 + 90 + 15, { ifMissing: 'remove' });
  await propose(store.s3, id, [{ index: 1, action: 'remove' }]);
  let o = await customer.read(`orders/${id}`);
  assert.deepEqual([o.total, o.stores.store3.status, o.openToDrivers], [105, 'preparing', true]);
  await propose(store.s3, id, [{ index: 0, action: 'replace', productId: 'p4', quantity: 1 }]);
  o = await customer.read(`orders/${id}`);
  assert.ok(o.changes.store3);
  await admin.call('adminOrderAction', { orderId: id, action: 'cancel', reason: 'تجربة' });
  assert.deepEqual((await customer.read(`orders/${id}`)).changes, {});
});

test('preparation time, problems, service area, payments list', async () => {
  const id = await place([line('store3', 'p1')], 60);
  await store.s3.call('merchantOrderAction', { orderId: id, action: 'accept', minutes: 20 });
  const at = async () => (await customer.read(`orders/${id}`)).stores.store3.readyAt.toMillis() - Date.now();
  assert.ok(Math.abs((await at()) - 20 * 60_000) < 20_000);
  await store.s3.call('merchantDelay', { orderId: id, minutes: 40 });
  assert.ok((await at()) > 39 * 60_000);
  await assert.rejects(store.s2.call('merchantDelay', { orderId: id, minutes: 5 }), /تغيّرت/);

  await assert.rejects(store.s2.call('reportProblem', { orderId: id, text: 'مشكلة' }), /غير موجود/);
  await store.s3.call('reportProblem', { orderId: id, text: 'العميل لا يرد' });
  assert.equal((await admin.read(`problems/${id}_store3`)).open, true);
  await assert.rejects(customer.read(`problems/${id}_store3`), /permission/i);
  await admin.call('adminResolveProblem', { problemId: `${id}_store3` });
  assert.equal((await admin.read(`problems/${id}_store3`)).open, false);
  await admin.call('adminOrderAction', { orderId: id, action: 'cancel', reason: 'تجربة' });

  await admin.call('adminSaveConfig', { serviceLatitude: 30.04, serviceLongitude: 31.23 });
  await assert.rejects(place([line('store3', 'p1')], 60), /خارج نطاق التوصيل/);
  await admin.call('adminSaveConfig', { serviceLatitude: 26.9056, serviceLongitude: 31.4359 });

  const paymentId = newId();
  await admin.call('adminRecordPayment', { accountId: 'store3', paymentId, amount: 5, direction: 'out' });
  const payment = await admin.read(`payments/${paymentId}`);
  assert.deepEqual([payment.name, payment.incoming, payment.amount], ['ماركت البيت', false, 5]);
  await assert.rejects(store.s3.read(`payments/${paymentId}`), /permission/i);
});
