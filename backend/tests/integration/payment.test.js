import { jest } from '@jest/globals';
import crypto from 'node:crypto';
import request from 'supertest';
import { startDb, stopDb, clearDb } from './setup.js';
import { createApp } from '../../src/app.js';
import { registerUser, seedCatalog, auth } from './helpers.js';
import { Payment, Order, Product } from '../../src/models/index.js';

jest.setTimeout(60000);
let app;

beforeAll(async () => { await startDb(); app = createApp(); });
afterAll(stopDb);
afterEach(clearDb);

const address = { fullName: 'Mina', phone: '+2011', street: 'St', city: 'Cairo', country: 'Egypt' };

const HMAC_KEYS = [
  'amount_cents', 'created_at', 'currency', 'error_occured', 'has_parent_transaction',
  'id', 'integration_id', 'is_3d_secure', 'is_auth', 'is_capture', 'is_refunded',
  'is_standalone_payment', 'is_voided', 'order.id', 'owner', 'pending',
  'source_data.pan', 'source_data.sub_type', 'source_data.type', 'success',
];

const signPayload = (obj) => {
  const lookup = (o, dotted) => dotted.split('.').reduce((acc, k) => (acc == null ? acc : acc[k]), o);
  const concatenated = HMAC_KEYS.map((k) => {
    const v = lookup(obj, k);
    return v === undefined || v === null ? '' : String(v);
  }).join('');
  return crypto.createHmac('sha512', 'test-hmac-secret').update(concatenated).digest('hex');
};

const makeCallback = ({ providerOrderId, amountCents, success = true, txId = '9911' }) => {
  const obj = {
    amount_cents: amountCents,
    created_at: '2026-01-01T00:00:00',
    currency: 'EGP',
    error_occured: false,
    has_parent_transaction: false,
    id: txId,
    integration_id: 111,
    is_3d_secure: true,
    is_auth: false,
    is_capture: false,
    is_refunded: false,
    is_standalone_payment: true,
    is_voided: false,
    order: { id: providerOrderId },
    owner: 1,
    pending: false,
    source_data: { pan: '1234', sub_type: 'MasterCard', type: 'card' },
    success,
  };
  return { body: { obj }, hmac: signPayload(obj) };
};

/** Create a paymob order + a payment session record without calling Paymob. */
const setupPaidScenario = async () => {
  const { product } = await seedCatalog();
  const { accessToken, user } = await registerUser(app);
  await request(app).post('/api/v1/cart/items').set(auth(accessToken))
    .send({ productId: String(product._id), quantity: 1 });
  const created = await request(app).post('/api/v1/orders').set(auth(accessToken)).send({
    shippingAddress: address, paymentMethod: 'paymob',
  });
  const order = created.body.data.order;
  const payment = await Payment.create({
    order: order._id,
    user: user._id || user.id,
    provider: 'paymob',
    providerOrderId: 'PMB-777',
    amountCents: Math.round(order.total * 100),
    currency: 'EGP',
    status: 'processing',
  });
  return { order, payment, accessToken, product };
};

describe('Paymob webhook', () => {
  test('valid HMAC success callback marks payment & order paid and commits sale', async () => {
    const { order, payment, accessToken } = await setupPaidScenario();
    const { body, hmac } = makeCallback({ providerOrderId: 'PMB-777', amountCents: payment.amountCents });

    const res = await request(app).post(`/api/v1/payments/paymob/webhook?hmac=${hmac}`).send(body);
    expect(res.status).toBe(200);
    expect(res.body.data.outcome).toBe('apply');

    const freshOrder = await Order.findById(order._id);
    expect(freshOrder.paymentStatus).toBe('paid');
    expect(freshOrder.status).toBe('confirmed');

    const status = await request(app).get(`/api/v1/payments/orders/${order._id}/status`).set(auth(accessToken));
    expect(status.body.data.paymentStatus).toBe('paid');
    expect(status.body.data.transactionId).toBe('9911');
  });

  test('invalid HMAC is rejected with 401 and nothing changes', async () => {
    const { order, payment } = await setupPaidScenario();
    const { body } = makeCallback({ providerOrderId: 'PMB-777', amountCents: payment.amountCents });
    const res = await request(app).post('/api/v1/payments/paymob/webhook?hmac=deadbeef').send(body);
    expect(res.status).toBe(401);
    expect((await Order.findById(order._id)).paymentStatus).not.toBe('paid');
  });

  test('duplicate success callback is idempotent', async () => {
    const { order, payment } = await setupPaidScenario();
    const { body, hmac } = makeCallback({ providerOrderId: 'PMB-777', amountCents: payment.amountCents });
    await request(app).post(`/api/v1/payments/paymob/webhook?hmac=${hmac}`).send(body);
    const second = await request(app).post(`/api/v1/payments/paymob/webhook?hmac=${hmac}`).send(body);
    expect(second.status).toBe(200);
    expect(second.body.data.outcome).toBe('ignore_duplicate');
    expect((await Order.findById(order._id)).paymentStatus).toBe('paid');
  });

  test('late failure callback cannot downgrade a paid order', async () => {
    const { order, payment } = await setupPaidScenario();
    const success = makeCallback({ providerOrderId: 'PMB-777', amountCents: payment.amountCents, txId: 't1' });
    await request(app).post(`/api/v1/payments/paymob/webhook?hmac=${success.hmac}`).send(success.body);

    const failure = makeCallback({ providerOrderId: 'PMB-777', amountCents: payment.amountCents, success: false, txId: 't2' });
    const res = await request(app).post(`/api/v1/payments/paymob/webhook?hmac=${failure.hmac}`).send(failure.body);
    expect(res.body.data.outcome).toBe('ignore_duplicate');
    expect((await Order.findById(order._id)).paymentStatus).toBe('paid');
  });

  test('amount mismatch is flagged and payment NOT marked paid', async () => {
    const { order, payment } = await setupPaidScenario();
    const { body, hmac } = makeCallback({ providerOrderId: 'PMB-777', amountCents: payment.amountCents + 5000 });
    const res = await request(app).post(`/api/v1/payments/paymob/webhook?hmac=${hmac}`).send(body);
    expect(res.status).toBe(200);
    const fresh = await Payment.findById(payment._id);
    expect(fresh.status).toBe('failed');
    expect(fresh.failureReason).toBe('AMOUNT_MISMATCH');
    expect((await Order.findById(order._id)).paymentStatus).not.toBe('paid');
  });

  test('failed payment keeps order payable (retry flow)', async () => {
    const { order, payment } = await setupPaidScenario();
    const failure = makeCallback({ providerOrderId: 'PMB-777', amountCents: payment.amountCents, success: false });
    await request(app).post(`/api/v1/payments/paymob/webhook?hmac=${failure.hmac}`).send(failure.body);
    const fresh = await Order.findById(order._id);
    expect(fresh.paymentStatus).toBe('failed');
    expect(fresh.status).toBe('pending'); // still awaiting successful payment
  });

  test('paid webhook confirms order and stock stays committed', async () => {
    const { payment, product } = await setupPaidScenario();
    const before = (await Product.findById(product._id)).stock; // reserved at checkout
    const { body, hmac } = makeCallback({ providerOrderId: 'PMB-777', amountCents: payment.amountCents });
    await request(app).post(`/api/v1/payments/paymob/webhook?hmac=${hmac}`).send(body);
    expect((await Product.findById(product._id)).stock).toBe(before); // no double decrement
  });
});
