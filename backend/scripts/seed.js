/* eslint-disable no-console */
/**
 * ElectroMart database seeder.
 * Usage: npm run seed (insert only) or npm run seed:drop (reset first)
 *
 * Seeds: roles/users, categories, brands, 40+ realistic products with
 * variants & specs, banners, coupons, sample orders, reviews, notifications.
 * Images use stable, curated Unsplash photography matched to each product
 * category. Replace these URLs with owned CDN assets before production.
 */
import mongoose from 'mongoose';
import { connectDB, disconnectDB } from '../src/config/db.js';
import {
  User, Category, Brand, Product, Coupon, Banner, Order, Review, Cart, Wishlist,
  Notification, InventoryTransaction, Payment, CouponRedemption, RefreshToken, AuditLog,
} from '../src/models/index.js';
import { ORDER_STATUS } from '../src/domain/orderStateMachine.js';
import { PAYMENT_STATUS } from '../src/domain/paymentStateMachine.js';

const CATEGORY_MEDIA = {
  Smartphones: 'photo-1511707171634-5f897ff02aa9',
  Tablets: 'photo-1561154464-82e9adf32764',
  Laptops: 'photo-1496181133206-80ce9b88a853',
  Desktops: 'photo-1593642532400-2682810df593',
  Monitors: 'photo-1527443224154-c4a3942d3acf',
  TVs: 'photo-1593359677879-a4bb92f829d1',
  'Smart Watches': 'photo-1523275335684-37898b6baf30',
  Audio: 'photo-1505740420928-5e560c06d30e',
  Cameras: 'photo-1516035069371-29a1b244cc32',
  Gaming: 'photo-1606144042614-b2417e99c4e3',
  'PC Components': 'photo-1591488320449-011701bb6704',
  Networking: 'photo-1606904825846-647eb07f5be2',
  Storage: 'photo-1531492746076-161ca9bcad58',
  'Chargers & Cables': 'photo-1583863788434-e58a36330cf0',
  'Smart Home': 'photo-1558002038-1055907df827',
  Accessories: 'photo-1587829741301-dc798b83add3',
};

const mediaUrl = (category, width = 1000, height = 1000) => {
  const photoId = CATEGORY_MEDIA[category];
  if (!photoId) throw new Error(`Missing curated image for category: ${category}`);
  return `https://images.unsplash.com/${photoId}?auto=format&fit=crop&w=${width}&h=${height}&q=85`;
};

const productImages = (name, category) => [{
  url: mediaUrl(category),
  thumbnailUrl: mediaUrl(category, 400, 400),
  alt: name,
  isPrimary: true,
  sortOrder: 0,
}];

const CATEGORIES = [
  { name: 'Smartphones', icon: 'smartphone', description: 'Latest flagship and budget smartphones' },
  { name: 'Tablets', icon: 'tablet', description: 'Tablets for work, study and play' },
  { name: 'Laptops', icon: 'laptop', description: 'Ultrabooks, gaming and workstation laptops' },
  { name: 'Desktops', icon: 'desktop', description: 'Desktop computers and all-in-ones' },
  { name: 'Monitors', icon: 'monitor', description: 'Professional and gaming monitors' },
  { name: 'TVs', icon: 'tv', description: '4K, OLED and QLED televisions' },
  { name: 'Smart Watches', icon: 'watch', description: 'Smartwatches and fitness trackers' },
  { name: 'Audio', icon: 'headphones', description: 'Headphones, earbuds and speakers' },
  { name: 'Cameras', icon: 'camera', description: 'Mirrorless, DSLR and action cameras' },
  { name: 'Gaming', icon: 'gamepad', description: 'Consoles, gaming accessories and gear' },
  { name: 'PC Components', icon: 'cpu', description: 'GPUs, CPUs, RAM and motherboards' },
  { name: 'Networking', icon: 'wifi', description: 'Routers, mesh systems and switches' },
  { name: 'Storage', icon: 'hard-drive', description: 'SSDs, HDDs and memory cards' },
  { name: 'Chargers & Cables', icon: 'plug', description: 'Fast chargers, power banks and cables' },
  { name: 'Smart Home', icon: 'home', description: 'Smart plugs, cameras and assistants' },
  { name: 'Accessories', icon: 'package', description: 'Cases, stands, keyboards and mice' },
];

const BRANDS = [
  'Apple', 'Samsung', 'Sony', 'LG', 'Dell', 'HP', 'Lenovo', 'ASUS', 'Acer',
  'Xiaomi', 'Huawei', 'OnePlus', 'Anker', 'Logitech', 'JBL', 'Bose', 'Canon',
  'Nikon', 'GoPro', 'TP-Link', 'Western Digital', 'SanDisk', 'Kingston',
  'NVIDIA', 'AMD', 'Razer', 'Oppo', 'Realme',
];

// [name, brand, category, price, compareAt, stock, specs, variants?]
const PRODUCTS = [
  ['iPhone 15 Pro Max', 'Apple', 'Smartphones', 89999, 94999, 25, {
    'Screen Size': '6.7 inch', RAM: '8GB', Storage: '256GB', 'Operating System': 'iOS 17',
    Chipset: 'A17 Pro', Camera: '48MP Triple', Battery: '4422 mAh', Connectivity: '5G',
  }, [
    { color: 'Natural Titanium', colorHex: '#8A8578', storage: '256GB', stock: 10 },
    { color: 'Blue Titanium', colorHex: '#3E4C5B', storage: '256GB', stock: 8 },
    { color: 'Natural Titanium', colorHex: '#8A8578', storage: '512GB', stock: 7, priceDelta: 12000 },
  ]],
  ['iPhone 15', 'Apple', 'Smartphones', 52999, 56999, 40, {
    'Screen Size': '6.1 inch', RAM: '6GB', Storage: '128GB', 'Operating System': 'iOS 17',
    Chipset: 'A16 Bionic', Camera: '48MP Dual', Connectivity: '5G',
  }],
  ['Galaxy S24 Ultra', 'Samsung', 'Smartphones', 79999, 84999, 30, {
    'Screen Size': '6.8 inch', RAM: '12GB', Storage: '256GB', 'Operating System': 'Android 14',
    Chipset: 'Snapdragon 8 Gen 3', Camera: '200MP Quad', Battery: '5000 mAh', Connectivity: '5G',
  }, [
    { color: 'Titanium Black', colorHex: '#2B2B2B', storage: '256GB', stock: 12 },
    { color: 'Titanium Violet', colorHex: '#7C6E9C', storage: '512GB', stock: 9, priceDelta: 8000 },
  ]],
  ['Galaxy A55 5G', 'Samsung', 'Smartphones', 18999, 21999, 60, {
    'Screen Size': '6.6 inch', RAM: '8GB', Storage: '128GB', 'Operating System': 'Android 14', Connectivity: '5G',
  }],
  ['Xiaomi 14 Pro', 'Xiaomi', 'Smartphones', 45999, 49999, 35, {
    'Screen Size': '6.73 inch', RAM: '12GB', Storage: '512GB', 'Operating System': 'Android 14',
    Chipset: 'Snapdragon 8 Gen 3', Connectivity: '5G',
  }],
  ['OnePlus 12', 'OnePlus', 'Smartphones', 42999, null, 20, {
    'Screen Size': '6.82 inch', RAM: '16GB', Storage: '256GB', 'Operating System': 'Android 14', Connectivity: '5G',
  }],
  ['Reno 11 Pro', 'Oppo', 'Smartphones', 24999, 27999, 45, {
    'Screen Size': '6.7 inch', RAM: '12GB', Storage: '256GB', 'Operating System': 'Android 14', Connectivity: '5G',
  }],
  ['Realme GT 5 Pro', 'Realme', 'Smartphones', 27999, null, 28, {
    'Screen Size': '6.78 inch', RAM: '12GB', Storage: '256GB', 'Operating System': 'Android 14', Connectivity: '5G',
  }],

  ['iPad Pro 12.9 M2', 'Apple', 'Tablets', 74999, 79999, 15, {
    'Screen Size': '12.9 inch', RAM: '8GB', Storage: '256GB', 'Operating System': 'iPadOS', Chipset: 'Apple M2',
  }],
  ['iPad Air 5', 'Apple', 'Tablets', 34999, 38999, 22, {
    'Screen Size': '10.9 inch', RAM: '8GB', Storage: '64GB', 'Operating System': 'iPadOS', Chipset: 'Apple M1',
  }],
  ['Galaxy Tab S9+', 'Samsung', 'Tablets', 44999, 48999, 18, {
    'Screen Size': '12.4 inch', RAM: '12GB', Storage: '256GB', 'Operating System': 'Android 13',
  }],
  ['Xiaomi Pad 6', 'Xiaomi', 'Tablets', 14999, 16999, 40, {
    'Screen Size': '11 inch', RAM: '8GB', Storage: '256GB', 'Operating System': 'Android 13',
  }],

  ['MacBook Pro 14 M3 Pro', 'Apple', 'Laptops', 124999, 134999, 12, {
    'Screen Size': '14.2 inch', RAM: '18GB', Storage: '512GB SSD', 'Operating System': 'macOS', Chipset: 'Apple M3 Pro',
  }],
  ['MacBook Air 13 M2', 'Apple', 'Laptops', 64999, 69999, 20, {
    'Screen Size': '13.6 inch', RAM: '8GB', Storage: '256GB SSD', 'Operating System': 'macOS', Chipset: 'Apple M2',
  }],
  ['XPS 15 9530', 'Dell', 'Laptops', 94999, 104999, 10, {
    'Screen Size': '15.6 inch', RAM: '32GB', Storage: '1TB SSD', 'Operating System': 'Windows 11',
    Processor: 'Intel Core i9-13900H', Graphics: 'RTX 4070',
  }],
  ['Spectre x360 14', 'HP', 'Laptops', 74999, 79999, 14, {
    'Screen Size': '14 inch', RAM: '16GB', Storage: '1TB SSD', 'Operating System': 'Windows 11',
    Processor: 'Intel Core Ultra 7',
  }],
  ['ThinkPad X1 Carbon Gen 11', 'Lenovo', 'Laptops', 84999, null, 16, {
    'Screen Size': '14 inch', RAM: '16GB', Storage: '512GB SSD', 'Operating System': 'Windows 11',
    Processor: 'Intel Core i7-1355U',
  }],
  ['ROG Zephyrus G14', 'ASUS', 'Laptops', 89999, 99999, 8, {
    'Screen Size': '14 inch', RAM: '32GB', Storage: '1TB SSD', 'Operating System': 'Windows 11',
    Processor: 'AMD Ryzen 9', Graphics: 'RTX 4060',
  }],
  ['Nitro 5 Gaming', 'Acer', 'Laptops', 44999, 49999, 25, {
    'Screen Size': '15.6 inch', RAM: '16GB', Storage: '512GB SSD', 'Operating System': 'Windows 11',
    Processor: 'Intel Core i5-12500H', Graphics: 'RTX 3050',
  }],

  ['UltraSharp U2723QE 27" 4K', 'Dell', 'Monitors', 24999, 27999, 20, {
    'Screen Size': '27 inch', Resolution: '3840x2160', Panel: 'IPS Black', 'Refresh Rate': '60Hz', Connectivity: 'USB-C Hub',
  }],
  ['Odyssey G9 49"', 'Samsung', 'Monitors', 54999, 62999, 6, {
    'Screen Size': '49 inch', Resolution: '5120x1440', Panel: 'VA Curved', 'Refresh Rate': '240Hz',
  }],
  ['ROG Swift PG27AQDM OLED', 'ASUS', 'Monitors', 39999, null, 9, {
    'Screen Size': '27 inch', Resolution: '2560x1440', Panel: 'OLED', 'Refresh Rate': '240Hz',
  }],

  ['Bravia XR A80L OLED 65"', 'Sony', 'TVs', 89999, 99999, 7, {
    'Screen Size': '65 inch', Resolution: '4K', Panel: 'OLED', 'Operating System': 'Google TV',
  }],
  ['OLED evo C3 55"', 'LG', 'TVs', 64999, 74999, 10, {
    'Screen Size': '55 inch', Resolution: '4K', Panel: 'OLED evo', 'Operating System': 'webOS',
  }],
  ['Neo QLED QN90C 65"', 'Samsung', 'TVs', 74999, 84999, 8, {
    'Screen Size': '65 inch', Resolution: '4K', Panel: 'Neo QLED', 'Operating System': 'Tizen',
  }],

  ['Apple Watch Series 9', 'Apple', 'Smart Watches', 21999, 23999, 30, {
    'Screen Size': '45mm', 'Operating System': 'watchOS 10', Battery: '18 hours', Connectivity: 'GPS + Cellular',
  }, [
    { color: 'Midnight', colorHex: '#1D1D2C', stock: 15 },
    { color: 'Starlight', colorHex: '#E6DCCB', stock: 15 },
  ]],
  ['Galaxy Watch 6 Classic', 'Samsung', 'Smart Watches', 15999, 17999, 25, {
    'Screen Size': '47mm', 'Operating System': 'Wear OS 4', Connectivity: 'Bluetooth/GPS',
  }],
  ['Watch GT 4', 'Huawei', 'Smart Watches', 10999, 12999, 35, {
    'Screen Size': '46mm', Battery: '14 days', Connectivity: 'Bluetooth',
  }],

  ['AirPods Pro 2 (USB-C)', 'Apple', 'Audio', 12999, 13999, 50, {
    Type: 'In-ear TWS', ANC: 'Active Noise Cancellation', Battery: '30 hours with case', Connectivity: 'Bluetooth 5.3',
  }],
  ['WH-1000XM5', 'Sony', 'Audio', 18999, 21999, 30, {
    Type: 'Over-ear', ANC: 'Industry-leading ANC', Battery: '30 hours', Connectivity: 'Bluetooth 5.2',
  }],
  ['QuietComfort Ultra', 'Bose', 'Audio', 21999, null, 18, {
    Type: 'Over-ear', ANC: 'CustomTune ANC', Battery: '24 hours', Connectivity: 'Bluetooth 5.3',
  }],
  ['Flip 6 Speaker', 'JBL', 'Audio', 6499, 7499, 60, {
    Type: 'Portable speaker', Battery: '12 hours', Waterproof: 'IP67', Connectivity: 'Bluetooth 5.1',
  }],
  ['Buds 3 Pro', 'Xiaomi', 'Audio', 4999, 5999, 70, {
    Type: 'In-ear TWS', ANC: 'Hybrid ANC', Battery: '38 hours with case', Connectivity: 'Bluetooth 5.3',
  }],

  ['EOS R6 Mark II', 'Canon', 'Cameras', 114999, 124999, 5, {
    Sensor: '24.2MP Full-Frame', Video: '4K60', Mount: 'RF', Stabilization: 'IBIS 8 stops',
  }],
  ['Z6 III', 'Nikon', 'Cameras', 104999, null, 6, {
    Sensor: '24.5MP Full-Frame', Video: '6K RAW', Mount: 'Z',
  }],
  ['HERO 12 Black', 'GoPro', 'Cameras', 19999, 22999, 25, {
    Sensor: '27MP', Video: '5.3K60', Waterproof: '10m', Stabilization: 'HyperSmooth 6.0',
  }],

  ['PlayStation 5 Slim', 'Sony', 'Gaming', 32999, 34999, 20, {
    Storage: '1TB SSD', Resolution: 'Up to 8K', 'Ray Tracing': 'Yes',
  }],
  ['DualSense Edge Controller', 'Sony', 'Gaming', 9499, null, 40, {
    Type: 'Wireless controller', Battery: 'Rechargeable', Connectivity: 'Bluetooth/USB-C',
  }],
  ['BlackShark V2 Pro Headset', 'Razer', 'Gaming', 8999, 9999, 30, {
    Type: 'Wireless gaming headset', Battery: '70 hours', Connectivity: '2.4GHz/Bluetooth',
  }],

  ['GeForce RTX 4080 Super', 'NVIDIA', 'PC Components', 64999, 69999, 10, {
    Memory: '16GB GDDR6X', 'Boost Clock': '2.55 GHz', Power: '320W',
  }],
  ['Ryzen 9 7950X', 'AMD', 'PC Components', 29999, 32999, 15, {
    Cores: '16 cores / 32 threads', 'Boost Clock': '5.7 GHz', Socket: 'AM5',
  }],

  ['Deco XE75 Mesh (3-pack)', 'TP-Link', 'Networking', 12999, 14999, 25, {
    Standard: 'Wi-Fi 6E', Coverage: '650 m²', Ports: '3x Gigabit per unit', Connectivity: 'Tri-band',
  }],
  ['Archer AX73 Router', 'TP-Link', 'Networking', 4999, 5999, 40, {
    Standard: 'Wi-Fi 6', Speed: 'AX5400', Ports: '4x Gigabit LAN',
  }],

  ['WD Black SN850X 2TB NVMe', 'Western Digital', 'Storage', 8999, 10999, 45, {
    Capacity: '2TB', Interface: 'PCIe 4.0 NVMe', Speed: '7300 MB/s read',
  }],
  ['Extreme Pro 1TB Portable SSD', 'SanDisk', 'Storage', 6999, 7999, 50, {
    Capacity: '1TB', Interface: 'USB-C 3.2', Speed: '2000 MB/s', Waterproof: 'IP65',
  }],
  ['Fury Beast 32GB DDR5 Kit', 'Kingston', 'Storage', 4999, 5799, 60, {
    Capacity: '32GB (2x16GB)', Type: 'DDR5-6000', Latency: 'CL36',
  }],

  ['737 Power Bank 24K', 'Anker', 'Chargers & Cables', 4999, 5999, 80, {
    Capacity: '24000 mAh', Output: '140W max', Ports: '2x USB-C, 1x USB-A',
  }],
  ['Nano II 65W GaN Charger', 'Anker', 'Chargers & Cables', 1799, 2199, 120, {
    Output: '65W', Technology: 'GaN II', Ports: 'USB-C',
  }],

  ['Nest Hub Style Smart Display 8"', 'Xiaomi', 'Smart Home', 5999, 6999, 30, {
    'Screen Size': '8 inch', Assistant: 'Built-in voice assistant', Connectivity: 'Wi-Fi/Bluetooth',
  }],
  ['Smart Camera C300', 'Xiaomi', 'Smart Home', 1999, 2499, 90, {
    Resolution: '2K', 'Night Vision': 'Infrared', Connectivity: 'Wi-Fi',
  }],

  ['MX Master 3S Mouse', 'Logitech', 'Accessories', 4599, 5299, 70, {
    Type: 'Wireless mouse', DPI: '8000', Battery: '70 days', Connectivity: 'Bolt/Bluetooth',
  }],
  ['MX Keys S Keyboard', 'Logitech', 'Accessories', 5499, 6299, 55, {
    Type: 'Wireless keyboard', Backlight: 'Smart backlight', Connectivity: 'Bolt/Bluetooth',
  }],
];

const skuFor = (name, i) =>
  `EM-${name.split(/\s+/).map((w) => w[0]).join('').toUpperCase().replace(/[^A-Z0-9]/g, '').slice(0, 6)}${String(i + 1).padStart(3, '0')}`;

const run = async () => {
  const drop = process.argv.includes('--drop');
  await connectDB();

  if (drop) {
    console.log('Dropping existing collections…');
    await Promise.all([
      User, Category, Brand, Product, Coupon, Banner, Order, Review, Cart, Wishlist,
      Notification, InventoryTransaction, Payment, CouponRedemption, RefreshToken, AuditLog,
    ].map((m) => m.deleteMany({})));
  }

  // ---- Users ----
  console.log('Seeding users…');
  const passwordHash = await User.hashPassword('Password123!');
  const [admin, manager, inventoryManager, support, ...customers] = await User.create([
    { name: 'Amira Hassan', email: 'admin@electromart.dev', role: 'admin', passwordHash, isEmailVerified: true, phone: '+201000000001' },
    { name: 'Omar Farouk', email: 'manager@electromart.dev', role: 'manager', passwordHash, isEmailVerified: true, phone: '+201000000002' },
    { name: 'Salma Adel', email: 'inventory@electromart.dev', role: 'inventory_manager', passwordHash, isEmailVerified: true, phone: '+201000000003' },
    { name: 'Youssef Nabil', email: 'support@electromart.dev', role: 'support', passwordHash, isEmailVerified: true, phone: '+201000000004' },
    {
      name: 'Mina Magdy', email: 'customer@electromart.dev', role: 'customer', passwordHash, isEmailVerified: true, phone: '+201111111111',
      addresses: [{ label: 'Home', fullName: 'Mina Magdy', phone: '+201111111111', street: '12 Tahrir St', building: '4', apartment: '21', city: 'Cairo', state: 'Cairo', postalCode: '11511', country: 'Egypt', isDefault: true }],
    },
    { name: 'Nour El-Sayed', email: 'nour@example.dev', role: 'customer', passwordHash, isEmailVerified: true, phone: '+201222222222',
      addresses: [{ label: 'Home', fullName: 'Nour El-Sayed', phone: '+201222222222', street: '8 Corniche Rd', city: 'Alexandria', country: 'Egypt', isDefault: true }] },
    { name: 'Karim Mostafa', email: 'karim@example.dev', role: 'customer', passwordHash, isEmailVerified: true, phone: '+201333333333',
      addresses: [{ label: 'Work', fullName: 'Karim Mostafa', phone: '+201333333333', street: '90th St, Fifth Settlement', city: 'New Cairo', country: 'Egypt', isDefault: true }] },
  ]);
  await Promise.all(
    [admin, manager, inventoryManager, support, ...customers].flatMap((u) => [
      Cart.create({ user: u._id, items: [] }),
      Wishlist.create({ user: u._id, products: [] }),
    ])
  );

  // ---- Categories & brands ----
  console.log('Seeding categories & brands…');
  const categories = await Category.create(
    CATEGORIES.map((c, i) => ({ ...c, image: mediaUrl(c.name, 800, 500), sortOrder: i }))
  );
  const catByName = Object.fromEntries(categories.map((c) => [c.name, c]));
  const brands = await Brand.create(
    BRANDS.map((name, i) => ({
      name,
      logo: `https://ui-avatars.com/api/?name=${encodeURIComponent(name)}&background=0D1B2A&color=fff&size=256&bold=true`,
      description: `${name} official products`,
      sortOrder: i,
    }))
  );
  const brandByName = Object.fromEntries(brands.map((b) => [b.name, b]));

  // ---- Products ----
  console.log('Seeding products…');
  const productDocs = PRODUCTS.map(([name, brand, category, price, compareAt, stock, specs, variants], i) => {
    const sku = skuFor(name, i);
    const discounted = compareAt != null;
    const flash = i % 9 === 0;
    return {
      name,
      sku,
      brand: brandByName[brand]._id,
      category: catByName[category]._id,
      description: `${name} by ${brand}. ${Object.entries(specs).map(([k, v]) => `${k}: ${v}`).join('. ')}. Backed by ElectroMart's official ${brand} warranty and fast nationwide delivery.`,
      shortDescription: `${name} — genuine ${brand} with official warranty.`,
      specifications: Object.entries(specs).map(([key, value]) => ({ group: 'Technical', key, value })),
      price,
      compareAtPrice: compareAt,
      discountPrice: discounted ? price : null,
      ...(discounted ? { price: compareAt } : {}),
      stock,
      lowStockThreshold: 5,
      images: productImages(name, category),
      variants: (variants || []).map((v, vi) => ({
        sku: `${sku}-V${vi + 1}`,
        name: [v.color, v.storage].filter(Boolean).join(' '),
        color: v.color,
        colorHex: v.colorHex,
        storage: v.storage,
        ram: v.ram,
        price: v.priceDelta ? price + v.priceDelta : undefined,
        stock: v.stock ?? 5,
      })),
      warrantyMonths: 12,
      isFeatured: i % 5 === 0,
      isFlashDeal: flash,
      flashDealEndsAt: flash ? new Date(Date.now() + 3 * 24 * 3600 * 1000) : null,
      soldCount: (i * 73 + 41) % 400,
      seo: { title: `${name} | ElectroMart Egypt`, description: `Buy ${name} at the best price in Egypt`, keywords: [brand, category, name] },
    };
  });
  const products = await Product.create(productDocs);

  // ---- Banners ----
  console.log('Seeding banners…');
  await Banner.create([
    { title: 'iPhone 15 Pro Max', subtitle: 'Titanium. So strong. So light. So Pro.', image: mediaUrl('Smartphones', 1200, 600), target: `product:${products[0].slug}`, placement: 'hero', sortOrder: 0 },
    { title: 'Galaxy S24 Ultra', subtitle: 'Galaxy AI is here', image: mediaUrl('Smartphones', 1200, 600), target: `product:${products[2].slug}`, placement: 'hero', sortOrder: 1 },
    { title: 'Gaming Week', subtitle: 'Up to 20% off gaming gear', image: mediaUrl('Gaming', 1200, 600), target: 'category:gaming', placement: 'hero', sortOrder: 2 },
    { title: 'Audio Fest', subtitle: 'Premium sound, premium savings', image: mediaUrl('Audio', 1200, 400), target: 'category:audio', placement: 'promo', sortOrder: 0 },
    { title: 'Flash Deals', subtitle: 'Limited-time electronics offers', image: mediaUrl('Smartphones', 1200, 400), target: 'category:smartphones', placement: 'flash', sortOrder: 0 },
  ]);

  // ---- Coupons ----
  console.log('Seeding coupons…');
  await Coupon.create([
    { code: 'WELCOME10', description: '10% off your first order', type: 'percentage', value: 10, minOrderAmount: 1000, maxDiscount: 2000, perUserLimit: 1 },
    { code: 'SAVE500', description: 'EGP 500 off orders over EGP 10,000', type: 'fixed', value: 500, minOrderAmount: 10000, usageLimit: 500, perUserLimit: 2 },
    { code: 'FLASH15', description: '15% off — flash sale', type: 'percentage', value: 15, maxDiscount: 3000, usageLimit: 200, perUserLimit: 1, expiresAt: new Date(Date.now() + 14 * 24 * 3600 * 1000) },
    { code: 'EXPIRED20', description: 'Expired test coupon', type: 'percentage', value: 20, expiresAt: new Date(Date.now() - 24 * 3600 * 1000) },
  ]);

  // ---- Sample orders, payments & reviews ----
  console.log('Seeding orders & reviews…');
  const [mina, nour, karim] = customers;
  const mkOrder = async (user, product, status, paymentStatus, method = 'paymob', qty = 1) => {
    const unitPrice = product.discountPrice ?? product.price;
    const subtotal = unitPrice * qty;
    const shippingFee = subtotal >= 5000 ? 0 : 60;
    const tax = Math.round(subtotal * 0.14 * 100) / 100;
    const total = subtotal + shippingFee + tax;
    const address = user.addresses[0] || { fullName: user.name, phone: user.phone, street: 'N/A', city: 'Cairo', country: 'Egypt' };
    const order = await Order.create({
      user: user._id,
      items: [{
        product: product._id, name: product.name, sku: product.sku,
        image: product.images[0]?.url, unitPrice, quantity: qty, lineTotal: subtotal,
      }],
      subtotal, discount: 0, shippingFee, tax, total,
      paymentMethod: method, paymentStatus, status,
      shippingAddress: address, billingAddress: address,
      statusHistory: [{ status: 'pending', at: new Date(Date.now() - 5 * 24 * 3600 * 1000), note: 'Order placed' },
        ...(status !== 'pending' ? [{ status, at: new Date(), note: 'Seeded state' }] : [])],
      ...(status === 'delivered' ? { deliveredAt: new Date() } : {}),
    });
    if (paymentStatus === PAYMENT_STATUS.PAID) {
      await Payment.create({
        order: order._id, user: user._id, provider: method,
        transactionId: `SEED-${order.orderNumber}`, amountCents: Math.round(total * 100),
        status: PAYMENT_STATUS.PAID, paidAt: new Date(),
      });
    }
    return order;
  };

  await mkOrder(mina, products[0], ORDER_STATUS.DELIVERED, PAYMENT_STATUS.PAID);
  await mkOrder(mina, products[28], ORDER_STATUS.SHIPPED, PAYMENT_STATUS.PAID);
  await mkOrder(mina, products[46], ORDER_STATUS.PENDING, PAYMENT_STATUS.PENDING);
  await mkOrder(nour, products[2], ORDER_STATUS.DELIVERED, PAYMENT_STATUS.PAID);
  await mkOrder(nour, products[12], ORDER_STATUS.PROCESSING, PAYMENT_STATUS.PAID);
  await mkOrder(karim, products[36], ORDER_STATUS.DELIVERED, PAYMENT_STATUS.PAID, 'cod');
  await mkOrder(karim, products[30], ORDER_STATUS.CANCELLED, PAYMENT_STATUS.CANCELLED);

  const reviewData = [
    [mina, products[0], 5, 'Best iPhone yet', 'The titanium build feels amazing and battery life easily lasts a full day of heavy use.'],
    [nour, products[2], 5, 'Galaxy AI is genuinely useful', 'Photo editing and live translation work shockingly well. Screen is the best I have seen.'],
    [karim, products[36], 4, 'Great console, hard to find games in stock', 'Runs quiet and cool. Wish the bundle came with an extra controller.'],
    [mina, products[29], 5, 'ANC king', 'Sony still leads noise cancellation. Perfect for flights and the office.'],
    [nour, products[12], 4, 'Fantastic laptop, average webcam', 'M3 Pro handles 4K editing without breaking a sweat.'],
  ];
  for (const [user, product, rating, title, comment] of reviewData) {
    await Review.create({
      user: user._id, product: product._id, rating, title, comment,
      isVerifiedPurchase: true, status: 'approved',
    });
    const agg = await Review.aggregate([
      { $match: { product: product._id, status: 'approved' } },
      { $group: { _id: null, avg: { $avg: '$rating' }, count: { $sum: 1 } } },
    ]);
    await Product.updateOne({ _id: product._id }, { ratingAverage: agg[0].avg, reviewCount: agg[0].count });
  }

  await Notification.create([
    { user: mina._id, title: 'Welcome to ElectroMart 🎉', message: 'Use code WELCOME10 for 10% off your first order.', type: 'promotion' },
    { user: mina._id, title: 'Order delivered', message: 'Your iPhone 15 Pro Max order has been delivered.', type: 'order' },
  ]);

  console.log('\n✅ Seed complete');
  console.log('   Products:', products.length, '| Categories:', categories.length, '| Brands:', brands.length);
  console.log('   Test accounts (password: Password123!)');
  console.log('   admin@electromart.dev / manager@electromart.dev / inventory@electromart.dev / support@electromart.dev');
  console.log('   customer@electromart.dev / nour@example.dev / karim@example.dev');

  await disconnectDB();
};

run().catch(async (err) => {
  console.error('Seed failed:', err);
  await mongoose.disconnect().catch(() => {});
  process.exit(1);
});
