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

/** Calendar day in Egypt, used as the id of the daily totals documents. */
export const dayKey = (date = new Date()) =>
  new Intl.DateTimeFormat('en-CA', { timeZone: 'Africa/Cairo' }).format(date);
