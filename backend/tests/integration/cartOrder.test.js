import { jest } from '@jest/globals';
import request from 'supertest';
import { startDb, stopDb, clearDb } from './setup.js';
import { createApp } from '../../src/app.js';
import { registerUser, seedCatalog, seedCoupon, auth } from './helpers.js';
import { Product, Order } from '../../src/models/index.js';

jest.setTimeout(60000);
let app;

beforeAll(async () => { await startDb(); app = createApp(); });
afterAll(stopDb);
afterEach(clearDb);

const address = {
  fullName: 'Mina Magdy', phone: '+201111111111', street: '12 Tahrir St', city: 'Cairo', country: 'Egypt',
};

const setupCheckout = async () => {
  const { product } = await seedCatalog(); // price 1000, discountPrice 900, stock 10
  const { accessToken } = await registerUser(app);
  await request(app).post('/api/v1/cart/items').set(auth(accessToken))
    .send({ productId: String(product._id), quantity: 2 });
  return { product, accessToken };
};

describe('Cart API', () => {
  test('server computes prices — client price is ignored', async () => {
    const { accessToken } = await setupCheckout();
    const cart = await request(app).get('/api/v1/cart').set(auth(accessToken));
    expect(cart.status).toBe(200);
    expect(cart.body.data.lines[0].unitPrice).toBe(900); // discount price from DB
    expect(cart.body.data.totals.subtotal).toBe(1800);
    expect(cart.body.data.totals.tax).toBeCloseTo(252); // 14%
  });

  test('quantity is capped at available stock', async () => {
    const { product } = await seedCatalog();
    const { accessToken } = await registerUser(app);
    const res = await request(app).post('/api/v1/cart/items').set(auth(accessToken))
      .send({ productId: String(product._id), quantity: 50 });
    expect(res.status).toBe(200);
    expect(res.body.data.lines[0].quantity).toBe(10);
  });

  test('price change while in cart is reflected on next read', async () => {
    const { product, accessToken } = await setupCheckout();
    await Product.updateOne({ _id: product._id }, { discountPrice: 800 });
    const cart = await request(app).get('/api/v1/cart').set(auth(accessToken));
    expect(cart.body.data.lines[0].unitPrice).toBe(800);
  });

  test('product deleted while in cart surfaces an issue, not a crash', async () => {
    const { product, accessToken } = await setupCheckout();
    await Product.updateOne({ _id: product._id }, { deletedAt: new Date() });
    const cart = await request(app).get('/api/v1/cart').set(auth(accessToken));
    expect(cart.status).toBe(200);
    expect(cart.body.data.lines).toHaveLength(0);
    expect(cart.body.data.issues[0].code).toBe('UNAVAILABLE');
  });

  test('apply and remove coupon', async () => {
    await seedCoupon(); // TEST10 = 10%
    const { accessToken } = await setupCheckout();
    const applied = await request(app).post('/api/v1/cart/coupon').set(auth(accessToken)).send({ code: 'test10' });
    expect(applied.status).toBe(200);
    expect(applied.body.data.totals.discount).toBe(180);

    const removed = await request(app).delete('/api/v1/cart/coupon').set(auth(accessToken));
    expect(removed.body.data.totals.discount).toBe(0);
  });

  test('invalid/expired coupon rejected', async () => {
    await seedCoupon({ code: 'OLD', expiresAt: new Date(Date.now() - 1000) });
    const { accessToken } = await setupCheckout();
    const res = await request(app).post('/api/v1/cart/coupon').set(auth(accessToken)).send({ code: 'OLD' });
    expect(res.status).toBe(400);
    const nores = await request(app).post('/api/v1/cart/coupon').set(auth(accessToken)).send({ code: 'NOPE' });
    expect(nores.status).toBe(400);
  });
});

describe('Order API', () => {
  test('checkout decrements stock atomically and clears cart', async () => {
    const { product, accessToken } = await setupCheckout();
    const res = await request(app).post('/api/v1/orders').set(auth(accessToken)).send({
      shippingAddress: address, paymentMethod: 'cod', shippingMethod: 'standard',
    });
    expect(res.status).toBe(201);
    const order = res.body.data.order;
    expect(order.subtotal).toBe(1800);
    expect(order.status).toBe('confirmed'); // COD confirms immediately
    expect(order.items[0].unitPrice).toBe(900);

    const fresh = await Product.findById(product._id);
    expect(fresh.stock).toBe(8);

    const cart = await request(app).get('/api/v1/cart').set(auth(accessToken));
    expect(cart.body.data.lines).toHaveLength(0);
  });

  test('idempotency key prevents duplicate orders', async () => {
    const { accessToken } = await setupCheckout();
    const key = 'idem-123';
    const first = await request(app).post('/api/v1/orders').set(auth(accessToken))
      .set('X-Idempotency-Key', key)
      .send({ shippingAddress: address, paymentMethod: 'cod' });
    expect(first.status).toBe(201);
    const second = await request(app).post('/api/v1/orders').set(auth(accessToken))
      .set('X-Idempotency-Key', key)
      .send({ shippingAddress: address, paymentMethod: 'cod' });
    expect(second.status).toBe(200);
    expect(second.body.data.order._id).toBe(first.body.data.order._id);
    expect(await Order.countDocuments()).toBe(1);
  });

  test('overselling is impossible: stock change between cart & checkout blocks order', async () => {
    const { product, accessToken } = await setupCheckout();
    await Product.updateOne({ _id: product._id }, { stock: 1 });
    const res = await request(app).post('/api/v1/orders').set(auth(accessToken)).send({
      shippingAddress: address, paymentMethod: 'cod',
    });
    expect(res.status).toBe(409);
    expect((await Product.findById(product._id)).stock).toBe(1); // nothing reserved
  });

  test('customer cancellation releases stock; late cancel is blocked', async () => {
    const { product, accessToken } = await setupCheckout();
    const created = await request(app).post('/api/v1/orders').set(auth(accessToken)).send({
      shippingAddress: address, paymentMethod: 'cod',
    });
    const orderId = created.body.data.order._id;

    const cancel = await request(app).post(`/api/v1/orders/${orderId}/cancel`).set(auth(accessToken)).send({});
    expect(cancel.status).toBe(200);
    expect((await Product.findById(product._id)).stock).toBe(10);

    // move a new order to shipped and try to cancel
    await Order.updateOne({ _id: orderId }, { status: 'shipped' });
    const late = await request(app).post(`/api/v1/orders/${orderId}/cancel`).set(auth(accessToken)).send({});
    expect(late.status).toBe(409);
  });

  test('users cannot read others\' orders', async () => {
    const { accessToken } = await setupCheckout();
    const created = await request(app).post('/api/v1/orders').set(auth(accessToken)).send({
      shippingAddress: address, paymentMethod: 'cod',
    });
    const stranger = await registerUser(app);
    const res = await request(app).get(`/api/v1/orders/${created.body.data.order._id}`)
      .set(auth(stranger.accessToken));
    expect(res.status).toBe(403);
  });

  test('coupon per-user limit enforced across orders', async () => {
    await seedCoupon({ code: 'ONCE', perUserLimit: 1 });
    const { product, accessToken } = await setupCheckout();
    await request(app).post('/api/v1/cart/coupon').set(auth(accessToken)).send({ code: 'ONCE' });
    const first = await request(app).post('/api/v1/orders').set(auth(accessToken)).send({
      shippingAddress: address, paymentMethod: 'cod',
    });
    expect(first.status).toBe(201);
    expect(first.body.data.order.discount).toBe(180);

    // second attempt with the same coupon
    await request(app).post('/api/v1/cart/items').set(auth(accessToken))
      .send({ productId: String(product._id), quantity: 1 });
    const applyAgain = await request(app).post('/api/v1/cart/coupon').set(auth(accessToken)).send({ code: 'ONCE' });
    expect(applyAgain.status).toBe(400);
  });
});

describe('Wishlist API', () => {
  test('add, list, move-to-cart', async () => {
    const { product } = await seedCatalog();
    const { accessToken } = await registerUser(app);
    await request(app).post('/api/v1/wishlist').set(auth(accessToken)).send({ productId: String(product._id) });
    const list = await request(app).get('/api/v1/wishlist').set(auth(accessToken));
    expect(list.body.data.products).toHaveLength(1);

    const moved = await request(app).post(`/api/v1/wishlist/${product._id}/move-to-cart`).set(auth(accessToken)).send({});
    expect(moved.status).toBe(200);
    const after = await request(app).get('/api/v1/wishlist').set(auth(accessToken));
    expect(after.body.data.products).toHaveLength(0);
  });
});
