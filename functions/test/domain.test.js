import assert from 'node:assert/strict';
import test from 'node:test';
import { DEFAULT_CONFIG, dayKey, deliveryFee, isOpenToDrivers, orderStatus, settle, totals, unitPrice } from '../src/domain.js';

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
