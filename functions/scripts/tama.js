import { readFileSync } from 'node:fs';
import { MENUS, MENU_CATEGORIES } from './menus.js';

/**
 * The real restaurants, cafes, pharmacies and markets of Tama, from a public
 * directory (docs/TAMA_STORES.md): names, streets and places are real, menus
 * and prices are estimates. `published` is the shop's real number: it stays
 * out of the app so nobody testing calls a shop by mistake.
 */
const places = JSON.parse(readFileSync(new URL('tama-stores.json', import.meta.url), 'utf8'));

// A few offers, only in the first stores, so that the offers row can be tried.
const OFFERS = { 1: 'كيلو كباب وكفتة', 2: 'بيتزا مشكل جبن', 3: 'أرز الضحى 1 كجم', 4: 'كنافة بالمكسرات - كيلو', 5: 'نيفيا كريم 60 مل' };

export const TAMA_STORES = places.map(({ name, menu, address, lat, lng }, i) => {
  const sections = MENUS[menu];
  return {
    uid: `store${i + 1}`,
    storeName: name,
    description: 'بيانات تجريبية: الأصناف والأسعار تقديرية حتى يراجعها صاحب المتجر',
    address,
    latitude: lat,
    longitude: lng,
    categoryIds: MENU_CATEGORIES[menu],
    sections: Object.keys(sections),
    minimumOrder: 0,
    rating: 0,
    reviewsCount: 0,
    estimatedDeliveryMinutes: ['market', 'hyper', 'pharmacy', 'bakery'].includes(menu) ? 25 : 40,
    products: Object.entries(sections).flatMap(([section, items]) =>
      items.map(([item, price, options = []]) => ({
        name: item, section, price, options, discountPrice: OFFERS[i + 1] === item ? Math.round(price * 0.85) : null,
      })),
    ),
  };
});
