import assert from 'node:assert/strict';
import test, { before } from 'node:test';
import {
  addDoc, collection, deleteDoc, doc, getDocs, limit, orderBy, query, setDoc, updateDoc, where,
} from 'firebase/firestore';
import { login } from './client.js';

let customer, driver, store, admin;
before(async () => {
  [customer, driver, store, admin] = await Promise.all(
    ['customer2', 'driver', 'store1', 'admin'].map((n) => login(`${n}@talabatak.test`)),
  );
});

const denied = (promise) => assert.rejects(promise, /permission/i);
const patch = (who, path, data) => updateDoc(doc(who.db, path), data);

test('nobody can raise their own role, unblock or credit themselves', async () => {
  for (const change of [{ role: 'admin' }, { isBlocked: true }, { isActive: false }]) {
    await denied(patch(customer, `users/${customer.uid}`, change));
  }
  await denied(patch(driver, 'accounts/driver1', { balance: 9999 }));
  await denied(patch(store, 'accounts/store1', { balance: 9999 }));
  await denied(patch(driver, 'drivers/driver1', { activeOrderId: 'x' }));
  await denied(patch(customer, 'config/app', { baseDeliveryFee: 0 }));
  await patch(customer, `users/${customer.uid}`, { name: 'سارة' });
});

test('orders cannot be written or read by outsiders', async () => {
  const fake = { userId: customer.uid, total: 1, status: 'delivered', active: true };
  await denied(addDoc(collection(customer.db, 'orders'), fake));
  await denied(addDoc(collection(customer.db, 'sub_orders'), fake));
  await denied(getDocs(collection(customer.db, 'orders')));
  await denied(getDocs(query(collection(customer.db, 'orders'), where('userId', '==', 'customer1'))));
  await denied(getDocs(query(collection(store.db, 'sub_orders'), where('merchantId', '==', 'store2'))));
  await denied(customer.read('users/customer1'));
  await denied(customer.read('users/customer1/addresses/home'));
  await denied(getDocs(collection(customer.db, 'accounts')));
  await denied(getDocs(collection(driver.db, 'audit_logs')));
});

test('every query the app runs is allowed', async () => {
  const run = (who, name, ...parts) => getDocs(query(collection(who.db, name), ...parts, limit(20)));
  await run(customer, 'categories', where('isActive', '==', true), orderBy('sortOrder'));
  await run(customer, 'merchants', where('isApproved', '==', true), orderBy('isOpen', 'desc'), orderBy('rating', 'desc'));
  await run(customer, 'orders', where('userId', '==', customer.uid), orderBy('createdAt', 'desc'));
  await run(driver, 'orders', where('openToDrivers', '==', true), orderBy('createdAt'));
  await run(driver, 'orders', where('driverId', '==', 'driver1'), where('active', '==', true));
  await run(driver, 'orders', where('driverId', '==', 'driver1'), where('status', '==', 'delivered'), orderBy('createdAt', 'desc'));
  await run(store, 'sub_orders', where('merchantId', '==', 'store1'), where('active', '==', true), orderBy('createdAt', 'desc'));
  await run(store, 'accounts/store1/entries', orderBy('createdAt', 'desc'));
  await run(admin, 'orders', where('active', '==', true), orderBy('createdAt', 'desc'));
  await run(admin, 'users', where('role', '==', 'customer'), orderBy('createdAt', 'desc'));
  await run(admin, 'audit_logs', orderBy('createdAt', 'desc'));
});

test('a store edits only its own menu, with valid prices', async () => {
  const product = { name: 'اختبار', section: 'مشويات', price: 50, discountPrice: 40, isAvailable: true, sortOrder: 9 };
  const own = doc(store.db, 'merchants/store1/products/test');
  await setDoc(own, product);
  await denied(setDoc(own, { ...product, price: -1 }));
  await denied(setDoc(own, { ...product, discountPrice: 60 }));
  await denied(setDoc(own, { ...product, hacked: true }));
  await denied(setDoc(doc(store.db, 'merchants/store2/products/test'), product));
  await denied(setDoc(doc(customer.db, 'merchants/store1/products/test'), product));
  await deleteDoc(own);
  await patch(store, 'merchants/store1', { sections: ['مشويات', 'سندوتشات', 'مشروبات'], minimumOrder: 50 });
  await denied(patch(store, 'merchants/store1', { isApproved: true, rating: 5 }));
  await denied(patch(store, 'merchants/store2', { isOpen: false }));
});

test('only the admin edits categories', async () => {
  await denied(setDoc(doc(store.db, 'categories/x'), { name: 'x' }));
  await setDoc(doc(admin.db, 'categories/x'), { name: 'x', icon: '', sortOrder: 99, isActive: false });
  await deleteDoc(doc(admin.db, 'categories/x'));
});
