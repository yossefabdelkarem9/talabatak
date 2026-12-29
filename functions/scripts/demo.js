/** Four invented stores with fixed prices: what the automatic tests rely on. */
// Sizes and extras of some demo products: product name → groups.
const OPTIONS = {
  'بيتزا مارجريتا': [
    { name: 'الحجم', required: true, max: 1, choices: [
      { name: 'وسط', price: 0 }, { name: 'كبير', price: 35 }, { name: 'عائلي', price: 70 } ] },
    { name: 'إضافات', required: false, max: 3, choices: [
      { name: 'جبنة زيادة', price: 20 }, { name: 'زيتون', price: 10 }, { name: 'فلفل حار', price: 0 } ] },
  ],
  'سندوتش كفتة': [
    { name: 'إضافات', required: false, max: 2, choices: [{ name: 'طحينة', price: 5 }, { name: 'بطاطس', price: 15 }] },
  ],
};

export const DEMO_STORES = [
  {
    uid: 'store1', storeName: 'مشويات الحارة', categoryIds: ['restaurants'], minimumOrder: 50, rating: 4.6,
    reviewsCount: 120, estimatedDeliveryMinutes: 35, address: 'شارع الجمهورية', latitude: 26.9062, longitude: 31.4346,
    description: 'مشويات على الفحم وصواني عائلية', sections: ['مشويات', 'سندوتشات', 'مشروبات'],
    products: [
      ['كيلو كباب وكفتة', 'مشويات', 520, 480], ['ربع فرخة مشوية', 'مشويات', 95], ['نص كيلو كفتة', 'مشويات', 210],
      ['سندوتش كفتة', 'سندوتشات', 55], ['سندوتش شيش طاووق', 'سندوتشات', 65, 55], ['بيبسي', 'مشروبات', 15],
    ],
  },
  {
    uid: 'store2', storeName: 'بيتزا الركن', categoryIds: ['pizza', 'restaurants'], minimumOrder: 0, rating: 4.4,
    reviewsCount: 85, estimatedDeliveryMinutes: 30, address: 'شارع المحكمة', latitude: 26.9026, longitude: 31.4367,
    description: 'بيتزا إيطالي وشرقي', sections: ['بيتزا', 'مكرونة'],
    products: [
      ['بيتزا مارجريتا', 'بيتزا', 110], ['بيتزا مشكل جبن', 'بيتزا', 145, 125], ['بيتزا سجق', 'بيتزا', 140],
      ['مكرونة بشاميل', 'مكرونة', 85],
    ],
  },
  {
    uid: 'store3', storeName: 'ماركت البيت', categoryIds: ['supermarket'], minimumOrder: 0, rating: 4.1,
    reviewsCount: 40, estimatedDeliveryMinutes: 25, address: 'شارع مبارك', latitude: 26.9039, longitude: 31.4373,
    description: 'كل طلبات البيت', sections: ['ألبان', 'بقالة'],
    products: [
      ['لبن كامل الدسم 1 لتر', 'ألبان', 45], ['جبنة بيضاء 500 جم', 'ألبان', 80, 70], ['أرز 1 كيلو', 'بقالة', 38],
      ['زيت 1 لتر', 'بقالة', 90],
    ],
  },
  {
    uid: 'store4', storeName: 'حلويات السكر', categoryIds: ['sweets'], minimumOrder: 0, rating: 4.8,
    reviewsCount: 210, estimatedDeliveryMinutes: 30, address: 'شارع المنشية', latitude: 26.9042, longitude: 31.4371,
    description: 'حلويات شرقية وغربية', sections: ['شرقي', 'غربي'],
    products: [['كنافة بالمانجو', 'شرقي', 120], ['بسبوسة 1 كيلو', 'شرقي', 160, 140], ['تشيز كيك', 'غربي', 75]],
  },
];

for (const store of DEMO_STORES) {
  store.products = store.products.map(([name, section, price, discountPrice = null]) => ({
    name, section, price, discountPrice, options: OPTIONS[name] ?? [],
  }));
}
