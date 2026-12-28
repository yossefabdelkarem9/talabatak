import { FieldValue } from 'firebase-admin/firestore';
import { onDocumentWritten } from 'firebase-functions/v2/firestore';
import { db, REGION } from './firebase.js';

/**
 * Keeps the names of all stores and products in one document (`search/index`),
 * so searching costs each customer a single read. Prices are not copied:
 * the store page always shows the real ones.
 *
 * Events can arrive late or out of order, so every handler reads the current
 * document again instead of trusting the event.
 */
const index = db.doc('search/index');
const save = (stores) => index.set({ stores }, { merge: true });

const field = (snap, name) => (snap.exists ? snap.get(name) : undefined);
const visibleName = (snap) => (field(snap, 'isApproved') ? snap.get('storeName') : null);

export const indexStore = onDocumentWritten(
  { document: 'merchants/{storeId}', region: REGION },
  async ({ data, params: { storeId } }) => {
    if (visibleName(data.before) === visibleName(data.after)) return;
    const store = await data.after.ref.get();
    const name = visibleName(store);
    if (!name) return save({ [storeId]: FieldValue.delete() });
    const products = await store.ref.collection('products').select('name').get();
    return save({
      [storeId]: { name, products: Object.fromEntries(products.docs.map((p) => [p.id, p.get('name')])) },
    });
  },
);

export const indexProduct = onDocumentWritten(
  { document: 'merchants/{storeId}/products/{productId}', region: REGION },
  async ({ data, params: { storeId, productId } }) => {
    if (field(data.before, 'name') === field(data.after, 'name')) return;
    const [store, product] = await Promise.all([db.doc(`merchants/${storeId}`).get(), data.after.ref.get()]);
    const name = visibleName(store);
    if (!name) return; // added in one go when the store is approved
    await save({
      [storeId]: { name, products: { [productId]: field(product, 'name') ?? FieldValue.delete() } },
    });
  },
);
