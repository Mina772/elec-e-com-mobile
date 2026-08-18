import { jest } from '@jest/globals';
import request from 'supertest';
import { startDb, stopDb, clearDb } from './setup.js';
import { createApp } from '../../src/app.js';
import { seedCatalog } from './helpers.js';
import { Product, Brand, Category } from '../../src/models/index.js';

jest.setTimeout(60000);
let app;

beforeAll(async () => { await startDb(); app = createApp(); });
afterAll(stopDb);
afterEach(clearDb);

describe('Product catalog API', () => {
  test('lists active products with pagination meta', async () => {
    await seedCatalog();
    const res = await request(app).get('/api/v1/products');
    expect(res.status).toBe(200);
    expect(res.body.data.items).toHaveLength(1);
    expect(res.body.meta.pagination.total).toBe(1);
  });

  test('inactive products are hidden from customers', async () => {
    const { product } = await seedCatalog();
    await Product.updateOne({ _id: product._id }, { isActive: false });
    const res = await request(app).get('/api/v1/products');
    expect(res.body.data.items).toHaveLength(0);
  });

  test('filters actually hit the database: price range & brand', async () => {
    const { brand, category } = await seedCatalog();
    await Product.create({
      name: 'Cheap Cable', sku: 'CBL-1', brand: brand._id, category: category._id,
      description: 'A cheap but reliable cable.', price: 50, stock: 100,
    });

    const cheap = await request(app).get('/api/v1/products?maxPrice=100');
    expect(cheap.body.data.items).toHaveLength(1);
    expect(cheap.body.data.items[0].name).toBe('Cheap Cable');

    const byBrand = await request(app).get(`/api/v1/products?brand=${brand.slug}`);
    expect(byBrand.body.data.items).toHaveLength(2);

    const noBrand = await request(app).get('/api/v1/products?brand=nonexistent-brand');
    expect(noBrand.body.data.items).toHaveLength(0);
  });

  test('sorting by price', async () => {
    const { brand, category } = await seedCatalog();
    await Product.create({
      name: 'Expensive TV', sku: 'TV-1', brand: brand._id, category: category._id,
      description: 'A very expensive television set.', price: 99999, stock: 3,
    });
    const asc = await request(app).get('/api/v1/products?sort=price_asc');
    const prices = asc.body.data.items.map((p) => p.price);
    expect(prices).toEqual([...prices].sort((a, b) => a - b));
  });

  test('product details by slug include related products', async () => {
    const { product } = await seedCatalog();
    const res = await request(app).get(`/api/v1/products/${product.slug}`);
    expect(res.status).toBe(200);
    expect(res.body.data.product.name).toBe('Test Phone X');
    expect(res.body.data.product.effectivePrice).toBe(900);
    expect(Array.isArray(res.body.data.related)).toBe(true);
  });

  test('unknown product → 404 envelope', async () => {
    const res = await request(app).get('/api/v1/products/does-not-exist');
    expect(res.status).toBe(404);
    expect(res.body.success).toBe(false);
    expect(res.body.error.code).toBe('NOT_FOUND');
  });

  test('categories & brands are listed', async () => {
    await seedCatalog();
    const cats = await request(app).get('/api/v1/categories');
    const brands = await request(app).get('/api/v1/brands');
    expect(cats.body.data.categories).toHaveLength(1);
    expect(brands.body.data.brands).toHaveLength(1);
    expect(await Category.countDocuments()).toBe(1);
    expect(await Brand.countDocuments()).toBe(1);
  });

  test('search suggestions', async () => {
    await seedCatalog();
    const res = await request(app).get('/api/v1/products/suggestions?q=Test');
    expect(res.status).toBe(200);
    expect(res.body.data.products.length).toBeGreaterThan(0);
  });
});
