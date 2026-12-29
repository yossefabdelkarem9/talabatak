import assert from 'node:assert/strict';
import test from 'node:test';
import { DEFAULT_CONFIG, applyChanges, itemsTotal, kmBetween, dayKey, deliveryFee, isOpenToDrivers, orderStatus, settle, totals, unitPrice, cairoClock, isStoreOpen, pickOptions } from '../src/domain.js';

const stores = (...statuses) =>
  Object.fromEntries(statuses.map((status, i) => [`m${i}`, { status, subtotal: 100 }]));

test('delivery fee: 15 for one or two stores, +10 for each extra one', () => {
  assert.deepEqual([0, 1, 2, 3, 4, 5].map((n) => deliveryFee(n)), [0, 15, 15, 25, 35, 45]);
});

test('unit price uses the discount only when it is a real discount', () => {
  assert.equal(unitPrice({ price: 100 }), 100);
  assert.equal(unitPrice({ price: 100, discountPrice: 80 }), 80);
  assert.equal(unitPrice({ price: 100, discountPrice: 120 }), 100);
  assert.equal(unitPrice({ price: 100, discountPrice: 0 }), 100);
  assert.equal(unitPrice({ price: 100, discountPrice: null }), 100);
});

test('order status follows its stores', () => {
  const cases = [
    [['received', 'received'], 'received'],
    [['received', 'rejected'], 'received'],
    [['preparing', 'received'], 'preparing'],
    [['ready', 'preparing'], 'preparing'],
    [['ready', 'ready'], 'ready'],
    [['pickedUp', 'ready'], 'ready'],
    [['pickedUp', 'preparing'], 'preparing'],
    [['pickedUp', 'pickedUp'], 'onTheWay'],
    [['pickedUp', 'rejected'], 'onTheWay'],
    [['rejected', 'rejected'], 'rejected'],
  ];
  for (const [input, expected] of cases) assert.equal(orderStatus(stores(...input)), expected, input.join());
});

test('drivers see an order only after every store answered', () => {
  assert.equal(isOpenToDrivers(stores('preparing', 'received')), false);
  assert.equal(isOpenToDrivers(stores('preparing', 'rejected')), true);
  assert.equal(isOpenToDrivers(stores('rejected')), false);
  assert.equal(isOpenToDrivers(stores('preparing'), 'd1'), false);
});

test('totals drop the rejected store and its extra fee', () => {
  assert.deepEqual(totals(stores('ready', 'ready', 'ready')), { subtotal: 300, deliveryFee: 25, total: 325 });
  assert.deepEqual(totals(stores('ready', 'ready', 'rejected')), { subtotal: 200, deliveryFee: 15, total: 215 });
});

test('settlement: all balances of a cash order add up to zero', () => {
  const config = { ...DEFAULT_CONFIG, commissionPercent: 12.5, driverSharePercent: 80 };
  const order = {
    total: 315.33 + 15,
    deliveryFee: 15,
    stores: { a: { status: 'pickedUp', subtotal: 200.33 }, b: { status: 'pickedUp', subtotal: 115 }, c: { status: 'rejected', subtotal: 50 } },
  };
  const r = settle(order, config);
  assert.equal(r.merchants.length, 2);
  assert.equal(r.driver.earning, 12);
  const sum = r.driver.balanceChange + r.merchants.reduce((s, m) => s + m.net, 0) + r.platform;
  assert.ok(Math.abs(sum) < 0.001, `sum ${sum}`);
});

test('day key is the calendar day in Egypt', () => {
  assert.equal(dayKey(new Date('2026-12-28T21:30:00Z')), '2026-12-28');
  assert.equal(dayKey(new Date('2026-12-28T22:30:00Z')), '2026-12-29');
});

test('options: priced by the store, required ones enforced, unknown ones refused', () => {
  const pizza = {
    name: 'بيتزا',
    options: [
      { name: 'الحجم', required: true, max: 1, choices: [{ name: 'وسط', price: 0 }, { name: 'كبير', price: 35 }] },
      { name: 'إضافات', required: false, max: 2, choices: [{ name: 'جبنة', price: 20 }, { name: 'زيتون', price: 10.5 }] },
    ],
  };
  const c = (group, choice) => ({ group, choice });
  assert.deepEqual(pickOptions(pizza, [c('إضافات', 'زيتون'), c('الحجم', 'كبير'), c('إضافات', 'جبنة')]), {
    price: 65.5, names: ['كبير', 'جبنة', 'زيتون'],
  });
  assert.deepEqual(pickOptions({ name: 'س' }, []), { price: 0, names: [] });
  for (const bad of [
    [], [c('إضافات', 'جبنة')], [c('الحجم', 'وسط'), c('الحجم', 'كبير')], [c('الحجم', 'صغير')],
    [c('الحجم', 'وسط'), c('إضافات', 'جبنة'), c('إضافات', 'جبنة')], [c('الحجم', 'وسط'), c('غريب', 'شيء')],
  ]) assert.throws(() => pickOptions(pizza, bad));
  const negative = { name: 'س', options: [{ name: 'ع', max: 1, choices: [{ name: 'خصم', price: -50 }] }] };
  assert.throws(() => pickOptions(negative, [c('ع', 'خصم')]));
});

test('working hours, including a shift that passes midnight', () => {
  const at = (h, day, m = 0) => ({ minutes: h * 60 + m, day });
  assert.equal(isStoreOpen({ isOpen: false }, at(12, 1)), false);
  assert.equal(isStoreOpen({ isOpen: true }, at(3, 1)), true);
  const dayShift = { isOpen: true, hours: { from: 600, to: 1320, days: [0, 1, 2, 3, 4] } };
  assert.equal(isStoreOpen(dayShift, at(10, 1)), true);
  assert.equal(isStoreOpen(dayShift, at(22, 1)), false);
  assert.equal(isStoreOpen(dayShift, at(12, 5)), false);
  const night = { isOpen: true, hours: { from: 1080, to: 120, days: [6] } }; // Saturday 18:00 → 02:00
  assert.equal(isStoreOpen(night, at(23, 6)), true);
  assert.equal(isStoreOpen(night, at(1, 0)), true); // early Sunday
  assert.equal(isStoreOpen(night, at(1, 6)), false); // early Saturday is Friday's shift
  assert.equal(isStoreOpen(night, at(2, 0)), false);
});

test('Cairo clock follows summer time', () => {
  assert.deepEqual(cairoClock(new Date('2026-01-04T22:30:00Z')), { minutes: 30, day: 1 });
  assert.deepEqual(cairoClock(new Date('2026-07-05T10:00:00Z')), { minutes: 780, day: 0 });
});

test('a store changes an order: remove, fewer pieces, replace', () => {
  const items = [{ name: 'أ', price: 10, quantity: 3 }, { name: 'ب', price: 5, quantity: 1 }];
  const next = applyChanges(items, [
    { index: 0, action: 'quantity', quantity: 2 },
    { index: 1, action: 'replace', item: { name: 'ج', price: 7.5, quantity: 2 } },
  ]);
  assert.equal(itemsTotal(next), 35);
  assert.equal(next[1].replaces, 'ب');
  assert.equal(items[0].quantity, 3, 'the order itself is untouched');
  assert.deepEqual(applyChanges(items, [{ index: 0, action: 'remove' }]).map((i) => i.name), ['ب']);
  const bad = [
    [], [{ index: 9, action: 'remove' }], [{ index: 0, action: 'quantity', quantity: 3 }],
    [{ index: 0, action: 'remove' }, { index: 0, action: 'remove' }],
    [{ index: 0, action: 'remove' }, { index: 1, action: 'remove' }],
  ];
  for (const changes of bad) assert.throws(() => applyChanges(items, changes));
});

test('distance between two points', () => {
  assert.ok(Math.abs(kmBetween(26.9056, 31.4359, 30.0444, 31.2357) - 349.6) < 2); // Tama to Cairo
  assert.equal(kmBetween(26.9, 31.4, 26.9, 31.4), 0);
});
