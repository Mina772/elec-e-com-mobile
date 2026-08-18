import request from 'supertest';
import { User, Brand, Category, Product, Coupon } from '../../src/models/index.js';

export const registerUser = async (app, overrides = {}) => {
  const res = await request(app).post('/api/v1/auth/register').send({
    name: 'Test User',
    email: `user-${Date.now()}-${Math.random().toString(36).slice(2)}@test.dev`,
    password: 'Password123!',
    ...overrides,
  });
  return res.body.data; // { user, accessToken, refreshToken }
};

export const createStaff = async (role = 'admin') => {
  const passwordHash = await User.hashPassword('Password123!');
  return User.create({
    name: `${role} user`,
    email: `${role}-${Date.now()}-${Math.random().toString(36).slice(2)}@test.dev`,
    role,
    passwordHash,
    isEmailVerified: true,
  });
};

export const loginAs = async (app, email, password = 'Password123!') => {
  const res = await request(app).post('/api/v1/auth/login').send({ email, password });
  return res.body.data;
};

export const seedCatalog = async () => {
  const brand = await Brand.create({ name: `Brand${Date.now()}` });
  const category = await Category.create({ name: `Category${Date.now()}` });
  const product = await Product.create({
    name: 'Test Phone X',
    sku: `TPX-${Date.now()}`,
    brand: brand._id,
    category: category._id,
    description: 'A very nice test phone with a long description.',
    price: 1000,
    compareAtPrice: 1200,
    discountPrice: 900,
    stock: 10,
    images: [{ url: 'https://example.com/p.jpg', isPrimary: true }],
  });
  return { brand, category, product };
};

export const seedCoupon = (overrides = {}) =>
  Coupon.create({
    code: 'TEST10',
    type: 'percentage',
    value: 10,
    perUserLimit: 1,
    ...overrides,
  });

export const auth = (token) => ({ Authorization: `Bearer ${token}` });
