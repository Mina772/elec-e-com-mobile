import { test, describe } from 'node:test';
import assert from 'node:assert/strict';
import { validate } from '../../src/middleware/validate.js';
import { slugify } from '../../src/utils/slugify.js';
import ApiError from '../../src/utils/ApiError.js';

const run = (schema, req) =>
  new Promise((resolve) => {
    validate(schema)(req, {}, (err) => resolve(err));
  });

describe('validate middleware', () => {
  test('passes valid body', async () => {
    const err = await run(
      { body: { email: { required: true, type: 'string', email: true }, age: { type: 'number', min: 18 } } },
      { body: { email: 'a@b.com', age: 30 } }
    );
    assert.equal(err, undefined);
  });

  test('collects multiple errors', async () => {
    const err = await run(
      { body: { email: { required: true, email: true }, name: { required: true, minLength: 2 } } },
      { body: { email: 'not-an-email', name: 'x' } }
    );
    assert.ok(err instanceof ApiError);
    assert.equal(err.statusCode, 422);
    assert.equal(err.details.length, 2);
  });

  test('enum and objectId rules', async () => {
    const err = await run(
      { body: { role: { enum: ['admin', 'customer'] }, id: { objectId: true } } },
      { body: { role: 'hacker', id: 'nope' } }
    );
    assert.equal(err.details.length, 2);
  });

  test('optional missing fields are fine', async () => {
    const err = await run({ body: { phone: { type: 'string' } } }, { body: {} });
    assert.equal(err, undefined);
  });
});

describe('slugify', () => {
  test('generates url-safe slugs', () => {
    assert.equal(slugify('iPhone 15 Pro Max!'), 'iphone-15-pro-max');
    assert.equal(slugify('  Café  Über__Cool  '), 'cafe-uber-cool');
  });
});
