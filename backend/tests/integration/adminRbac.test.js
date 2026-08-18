import { jest } from '@jest/globals';
import request from 'supertest';
import { startDb, stopDb, clearDb } from './setup.js';
import { createApp } from '../../src/app.js';
import { registerUser, createStaff, loginAs, seedCatalog, auth } from './helpers.js';
import { Product, AuditLog, Review } from '../../src/models/index.js';

jest.setTimeout(60000);
let app;

beforeAll(async () => { await startDb(); app = createApp(); });
afterAll(stopDb);
afterEach(clearDb);

describe('RBAC enforcement (server-side)', () => {
  test('customers cannot access any admin endpoint', async () => {
    const { accessToken } = await registerUser(app);
    for (const path of ['/api/v1/admin/dashboard', '/api/v1/admin/products', '/api/v1/admin/orders', '/api/v1/admin/users']) {
      const res = await request(app).get(path).set(auth(accessToken));
      expect(res.status).toBe(403);
    }
  });

  test('support role can read orders but cannot write products', async () => {
    await createStaff('support');
    const staff = await loginAs(app, (await createStaff('support')).email);
    const orders = await request(app).get('/api/v1/admin/orders').set(auth(staff.accessToken));
    expect(orders.status).toBe(200);
    const create = await request(app).post('/api/v1/admin/products').set(auth(staff.accessToken)).send({});
    expect(create.status).toBe(403);
  });

  test('inventory_manager can adjust stock but cannot manage coupons', async () => {
    const { product } = await seedCatalog();
    const im = await loginAs(app, (await createStaff('inventory_manager')).email);
    const adjust = await request(app).post('/api/v1/admin/inventory/adjust').set(auth(im.accessToken))
      .send({ productId: String(product._id), delta: 5, note: 'restock' });
    expect(adjust.status).toBe(200);
    expect(adjust.body.data.stockAfter).toBe(15);

    const coupons = await request(app).get('/api/v1/admin/coupons').set(auth(im.accessToken));
    expect(coupons.status).toBe(403);
  });

  test('only admin can change roles', async () => {
    const manager = await loginAs(app, (await createStaff('manager')).email);
    const { user } = await registerUser(app);
    const denied = await request(app).patch(`/api/v1/admin/users/${user._id}/role`)
      .set(auth(manager.accessToken)).send({ role: 'support' });
    expect(denied.status).toBe(403);

    const admin = await loginAs(app, (await createStaff('admin')).email);
    const allowed = await request(app).patch(`/api/v1/admin/users/${user._id}/role`)
      .set(auth(admin.accessToken)).send({ role: 'support' });
    expect(allowed.status).toBe(200);
    expect(allowed.body.data.user.role).toBe('support');
  });
});

describe('Admin product management', () => {
  test('create, update, soft-delete product with audit trail', async () => {
    const { brand, category } = await seedCatalog();
    const admin = await loginAs(app, (await createStaff('admin')).email);

    const created = await request(app).post('/api/v1/admin/products').set(auth(admin.accessToken)).send({
      name: 'New Router', sku: 'RTR-9', brand: String(brand._id), category: String(category._id),
      description: 'A blazing fast WiFi 7 router.', price: 7999, stock: 30,
    });
    expect(created.status).toBe(201);
    const id = created.body.data.product._id;

    const updated = await request(app).patch(`/api/v1/admin/products/${id}`)
      .set(auth(admin.accessToken)).send({ price: 7499, isFeatured: true });
    expect(updated.body.data.product.price).toBe(7499);

    const deleted = await request(app).delete(`/api/v1/admin/products/${id}`).set(auth(admin.accessToken));
    expect(deleted.status).toBe(200);
    const fresh = await Product.findById(id);
    expect(fresh.deletedAt).not.toBeNull();

    // audit log wrote entries (async fire-and-forget — allow a tick)
    await new Promise((r) => setTimeout(r, 150));
    const logs = await AuditLog.find({ resourceType: 'Product' });
    expect(logs.length).toBeGreaterThanOrEqual(3);
    expect(logs.map((l) => l.action)).toEqual(
      expect.arrayContaining(['product.create', 'product.update', 'product.delete'])
    );
  });

  test('deactivating a user bumps tokenVersion and kills their session', async () => {
    const admin = await loginAs(app, (await createStaff('admin')).email);
    const customer = await registerUser(app);
    const res = await request(app).patch(`/api/v1/admin/users/${customer.user._id}/status`)
      .set(auth(admin.accessToken)).send({ isActive: false });
    expect(res.status).toBe(200);
    const me = await request(app).get('/api/v1/auth/me').set(auth(customer.accessToken));
    expect([401, 403]).toContain(me.status);
  });
});

describe('Reviews & moderation', () => {
  test('review lifecycle: create → moderate → public visibility → rating updates', async () => {
    const { product } = await seedCatalog();
    const customer = await registerUser(app);

    const created = await request(app).post('/api/v1/reviews').set(auth(customer.accessToken)).send({
      productId: String(product._id), rating: 5, title: 'Great', comment: 'Loved it',
    });
    expect(created.status).toBe(201);
    expect(created.body.data.review.status).toBe('pending');

    // duplicate review blocked
    const dup = await request(app).post('/api/v1/reviews').set(auth(customer.accessToken)).send({
      productId: String(product._id), rating: 4,
    });
    expect(dup.status).toBe(409);

    // hidden until approved
    const before = await request(app).get(`/api/v1/products/${product.slug}/reviews`);
    expect(before.body.data.items).toHaveLength(0);

    const admin = await loginAs(app, (await createStaff('admin')).email);
    const reviewId = created.body.data.review._id;
    const moderated = await request(app).patch(`/api/v1/admin/reviews/${reviewId}/moderate`)
      .set(auth(admin.accessToken)).send({ status: 'approved' });
    expect(moderated.status).toBe(200);

    const after = await request(app).get(`/api/v1/products/${product.slug}/reviews`);
    expect(after.body.data.items).toHaveLength(1);
    expect((await Product.findById(product._id)).ratingAverage).toBe(5);
    expect(await Review.countDocuments({ status: 'approved' })).toBe(1);
  });
});

describe('Admin dashboard & analytics', () => {
  test('dashboard returns KPIs', async () => {
    await seedCatalog();
    const admin = await loginAs(app, (await createStaff('admin')).email);
    const res = await request(app).get('/api/v1/admin/dashboard').set(auth(admin.accessToken));
    expect(res.status).toBe(200);
    expect(res.body.data).toEqual(expect.objectContaining({
      revenue: expect.any(Number),
      totalOrders: expect.any(Number),
      customers: expect.any(Number),
      products: 1,
    }));
    const sales = await request(app).get('/api/v1/admin/analytics/sales?period=daily').set(auth(admin.accessToken));
    expect(sales.status).toBe(200);
    expect(Array.isArray(sales.body.data.series)).toBe(true);
  });
});
