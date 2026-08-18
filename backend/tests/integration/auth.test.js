import { jest } from '@jest/globals';
import request from 'supertest';
import { startDb, stopDb, clearDb } from './setup.js';
import { createApp } from '../../src/app.js';
import { registerUser, auth } from './helpers.js';

jest.setTimeout(60000);
let app;

beforeAll(async () => { await startDb(); app = createApp(); });
afterAll(stopDb);
afterEach(clearDb);

describe('Auth API', () => {
  test('register → login → me', async () => {
    const reg = await request(app).post('/api/v1/auth/register').send({
      name: 'Mina', email: 'mina@test.dev', password: 'Password123!',
    });
    expect(reg.status).toBe(201);
    expect(reg.body.success).toBe(true);
    expect(reg.body.data.accessToken).toBeDefined();
    expect(reg.body.data.user.passwordHash).toBeUndefined();

    const login = await request(app).post('/api/v1/auth/login').send({
      email: 'mina@test.dev', password: 'Password123!',
    });
    expect(login.status).toBe(200);

    const me = await request(app).get('/api/v1/auth/me').set(auth(login.body.data.accessToken));
    expect(me.status).toBe(200);
    expect(me.body.data.user.email).toBe('mina@test.dev');
  });

  test('duplicate email is rejected', async () => {
    await registerUser(app, { email: 'dup@test.dev' });
    const res = await request(app).post('/api/v1/auth/register').send({
      name: 'X', email: 'dup@test.dev', password: 'Password123!',
    });
    expect(res.status).toBe(409);
  });

  test('wrong password rejected without leaking which field failed', async () => {
    await registerUser(app, { email: 'a@test.dev' });
    const res = await request(app).post('/api/v1/auth/login').send({ email: 'a@test.dev', password: 'wrongpass1!' });
    expect(res.status).toBe(401);
    expect(res.body.error.message).toMatch(/invalid email or password/i);
  });

  test('validation: weak password rejected', async () => {
    const res = await request(app).post('/api/v1/auth/register').send({
      name: 'X', email: 'x@test.dev', password: 'short',
    });
    expect(res.status).toBe(422);
  });

  test('refresh token rotation and reuse detection', async () => {
    const { refreshToken } = await registerUser(app, { email: 'rot@test.dev' });

    const first = await request(app).post('/api/v1/auth/refresh').send({ refreshToken });
    expect(first.status).toBe(200);
    const newRefresh = first.body.data.refreshToken;
    expect(newRefresh).not.toBe(refreshToken);

    // Reusing the old (rotated-out) token must be rejected and revoke the family.
    const reuse = await request(app).post('/api/v1/auth/refresh').send({ refreshToken });
    expect(reuse.status).toBe(401);
    const afterReuse = await request(app).post('/api/v1/auth/refresh').send({ refreshToken: newRefresh });
    expect(afterReuse.status).toBe(401);
  });

  test('forgot/reset password flow revokes sessions', async () => {
    const { accessToken } = await registerUser(app, { email: 'fp@test.dev' });
    const forgot = await request(app).post('/api/v1/auth/forgot-password').send({ email: 'fp@test.dev' });
    expect(forgot.status).toBe(200);
    const { resetToken } = forgot.body.data;
    expect(resetToken).toBeDefined();

    const reset = await request(app).post('/api/v1/auth/reset-password').send({
      token: resetToken, password: 'NewPassword123!',
    });
    expect(reset.status).toBe(200);

    // Old access token is now invalid (tokenVersion bumped).
    const me = await request(app).get('/api/v1/auth/me').set(auth(accessToken));
    expect(me.status).toBe(401);

    const login = await request(app).post('/api/v1/auth/login').send({
      email: 'fp@test.dev', password: 'NewPassword123!',
    });
    expect(login.status).toBe(200);
  });

  test('change password requires the current password', async () => {
    const { accessToken } = await registerUser(app, { email: 'cp@test.dev' });
    const bad = await request(app).post('/api/v1/auth/change-password')
      .set(auth(accessToken))
      .send({ currentPassword: 'nope-wrong', newPassword: 'NewPassword123!' });
    expect(bad.status).toBe(400);
  });

  test('protected route without token → 401', async () => {
    const res = await request(app).get('/api/v1/cart');
    expect(res.status).toBe(401);
  });
});
