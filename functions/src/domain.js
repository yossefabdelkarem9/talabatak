/**
 * Pure business rules. No Firebase imports, so everything here is unit-tested
 * directly (test/domain.test.js).
 */

export const DEFAULT_CONFIG = Object.freeze({
  baseDeliveryFee: 15, // fee covering the first `storesInBaseFee` stores
  storesInBaseFee: 2,
  extraStoreFee: 10, // each store after that
  commissionPercent: 0, // platform cut of the store subtotal
  driverSharePercent: 100, // driver cut of the delivery fee
  maxStoresPerOrder: 5,
  maxActiveOrdersPerCustomer: 3,
  acceptingOrders: true, // the admin's emergency stop for the whole app
  closedMessage: '',
  supportPhone: '',
  // Where the service delivers. Radius 0 = no limit.
  serviceLatitude: 26.9056, // the town of Tama
  serviceLongitude: 31.4359,
  serviceRadiusKm: 15,
  minBuild: 0, // older app versions are asked to update
});

export const STORE = Object.freeze({
  received: 'received',
  preparing: 'preparing',
  ready: 'ready',
  pickedUp: 'pickedUp',
  rejected: 'rejected',
  cancelled: 'cancelled',
});

export const ORDER = Object.freeze({
  received: 'received',
  preparing: 'preparing',
  ready: 'ready',
  onTheWay: 'onTheWay',
  arrived: 'arrived',
  delivered: 'delivered',
  cancelled: 'cancelled',
  rejected: 'rejected',
});

const FINISHED = new Set([ORDER.delivered, ORDER.cancelled, ORDER.rejected]);

export const isFinished = (status) => FINISHED.has(status);

/** Money is stored in pounds with two decimals. */
export const money = (n) => Math.round((n + Number.EPSILON) * 100) / 100;

export function deliveryFee(storeCount, config = DEFAULT_CONFIG) {
  if (storeCount <= 0) return 0;
  const extra = Math.max(0, storeCount - config.storesInBaseFee);
  return money(config.baseDeliveryFee + extra * config.extraStoreFee);
}

/** The price a customer pays for one unit. */
export function unitPrice(product) {
  const { price, discountPrice } = product;
  return typeof discountPrice === 'number' && discountPrice > 0 && discountPrice < price
    ? discountPrice
    : price;
}

/**
 * Checks the chosen sizes and extras against the product and returns their
 * names and price. Throws a plain Error with an Arabic message: an order must
 * never be created with an option the store no longer sells.
 *
 * product.options: [{ name, required, max, choices: [{ name, price }] }]
 * chosen:          [{ group, choice }]
 */
export function pickOptions(product, chosen = []) {
  const groups = Array.isArray(product.options) ? product.options : [];
  const error = () => new Error(`تغيّرت اختيارات «${product.name}». احذفه من السلة وأضفه من جديد.`);
  let left = chosen.length;
  let price = 0;
  const names = [];
  for (const group of groups) {
    const picked = chosen.filter((c) => c.group === group.name).map((c) => c.choice);
    left -= picked.length;
    if (new Set(picked).size !== picked.length || picked.length > (group.max ?? 1)) throw error();
    if (group.required && picked.length === 0) {
      throw new Error(`اختر «${group.name}» لصنف «${product.name}».`);
    }
    // In the store's order, whatever order the app sent.
    for (const choice of group.choices ?? []) {
      if (!picked.includes(choice.name)) continue;
      if (!Number.isFinite(choice.price) || choice.price < 0) throw error();
      price += choice.price;
      names.push(choice.name);
      picked.splice(picked.indexOf(choice.name), 1);
    }
    if (picked.length > 0) throw error();
  }
  if (left !== 0) throw error();
  return { price: money(price), names };
}

/**
 * What the store proposes when it cannot send the order as it was made:
 *   { index, action: 'remove' }
 *   { index, action: 'quantity', quantity }   fewer pieces of the same item
 *   { index, action: 'replace', item }        another product of the store
 * Returns the new list of items. Throws a plain Error with an Arabic message.
 */
export function applyChanges(items, changes) {
  const byIndex = new Map(changes.map((c) => [c.index, c]));
  if (changes.length === 0) throw new Error('اختر الصنف الناقص أولًا.');
  if (byIndex.size !== changes.length || changes.some((c) => !items[c.index])) {
    throw new Error('أصناف الطلب غير صحيحة. افتح الطلب من جديد.');
  }
  const next = items.flatMap((item, i) => {
    const change = byIndex.get(i);
    if (!change) return [item];
    if (change.action === 'remove') return [];
    if (change.action === 'replace') return [{ ...change.item, replaces: item.name }];
    if (!Number.isInteger(change.quantity) || change.quantity < 1 || change.quantity >= item.quantity) {
      throw new Error(`كمية «${item.name}» الجديدة يجب أن تكون أقل من ${item.quantity}.`);
    }
    return [{ ...item, quantity: change.quantity }];
  });
  if (next.length === 0) throw new Error('لا يتبقى أي صنف في الطلب. اعتذر عن الطلب بدلًا من تعديله.');
  return next;
}

export const itemsTotal = (items) => money(items.reduce((sum, i) => sum + i.price * i.quantity, 0));

/** Straight distance between two points, in kilometres. */
export function kmBetween(aLat, aLng, bLat, bLng) {
  const rad = Math.PI / 180;
  const h =
    Math.sin(((bLat - aLat) * rad) / 2) ** 2 +
    Math.cos(aLat * rad) * Math.cos(bLat * rad) * Math.sin(((bLng - aLng) * rad) / 2) ** 2;
  return 12742 * Math.asin(Math.sqrt(h));
}

/** Minutes since midnight and weekday (0 = Sunday) in Egypt. */
export function cairoClock(date = new Date()) {
  const parts = Object.fromEntries(
    new Intl.DateTimeFormat('en-US', {
      timeZone: 'Africa/Cairo', weekday: 'short', hour: '2-digit', minute: '2-digit', hourCycle: 'h23',
    })
      .formatToParts(date)
      .map((p) => [p.type, p.value]),
  );
  return {
    minutes: Number(parts.hour) * 60 + Number(parts.minute),
    day: ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'].indexOf(parts.weekday),
  };
}

/**
 * Whether the store takes orders now: its switch is on and, if it set working
 * hours, the time is inside them. A shift may pass midnight (18:00 → 02:00);
 * those late hours belong to the day the shift started.
 */
export function isStoreOpen(store, { minutes, day } = cairoClock()) {
  if (!store.isOpen) return false;
  const h = store.hours;
  if (!h) return true;
  const works = (d) => (h.days ?? []).includes((d + 7) % 7);
  if (h.from === h.to) return works(day);
  if (h.from < h.to) return works(day) && minutes >= h.from && minutes < h.to;
  return (works(day) && minutes >= h.from) || (works(day - 1) && minutes < h.to);
}

/** Stores still taking part in the order. */
export const liveStores = (stores) =>
  Object.values(stores).filter(
    (s) => s.status !== STORE.rejected && s.status !== STORE.cancelled,
  );

/** The order status is always derived from its stores, never set by hand. */
export function orderStatus(stores) {
  const live = liveStores(stores);
  if (live.length === 0) return ORDER.rejected;
  if (live.every((s) => s.status === STORE.pickedUp)) return ORDER.onTheWay;
  if (live.every((s) => s.status === STORE.ready || s.status === STORE.pickedUp)) {
    return ORDER.ready;
  }
  if (live.some((s) => s.status !== STORE.received)) return ORDER.preparing;
  return ORDER.received;
}

/** Drivers see an order once every store has answered and at least one accepted. */
export function isOpenToDrivers(stores, driverId) {
  if (driverId) return false;
  const live = liveStores(stores);
  return live.length > 0 && live.every((s) => s.status !== STORE.received);
}

export function totals(stores, config = DEFAULT_CONFIG) {
  const live = liveStores(stores);
  const subtotal = money(live.reduce((sum, s) => sum + s.subtotal, 0));
  const fee = deliveryFee(live.length, config);
  return { subtotal, deliveryFee: fee, total: money(subtotal + fee) };
}

/**
 * Who earned what on a delivered cash order.
 * A positive balance means the platform owes the account; a negative one means
 * the account owes the platform.
 */
export function settle(order, config = DEFAULT_CONFIG) {
  const driverEarning = money((order.deliveryFee * config.driverSharePercent) / 100);
  const merchants = Object.entries(order.stores)
    .filter(([, s]) => s.status === STORE.pickedUp)
    .map(([id, s]) => {
      const commission = money((s.subtotal * config.commissionPercent) / 100);
      return { id, sales: s.subtotal, commission, net: money(s.subtotal - commission) };
    });
  const paidOut = merchants.reduce((sum, m) => sum + m.net, 0) + driverEarning;
  return {
    driver: {
      earning: driverEarning,
      cash: order.total,
      balanceChange: money(driverEarning - order.total),
    },
    merchants,
    platform: money(order.total - paidOut),
  };
}

/** Hour of the day in Egypt, 0 to 23. */
export const cairoHour = (date = new Date()) => Math.floor(cairoClock(date).minutes / 60);

/** Calendar day in Egypt, used as the id of the daily totals documents. */
export const dayKey = (date = new Date()) =>
  new Intl.DateTimeFormat('en-CA', { timeZone: 'Africa/Cairo' }).format(date);
