import ApiError from '../utils/ApiError.js';

/**
 * Lightweight declarative validator middleware (dependency-free).
 * schema = { body: {field: rule}, query: {...}, params: {...} }
 * rule = { required, type, min, max, minLength, maxLength, enum, match, email, custom, items }
 */

const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/;
const OBJECT_ID_RE = /^[a-f\d]{24}$/i;

const checkValue = (value, rule, field, errors) => {
  if (value === undefined || value === null || value === '') {
    if (rule.required) errors.push({ field, message: `${field} is required` });
    return;
  }
  if (rule.type === 'string' && typeof value !== 'string') {
    errors.push({ field, message: `${field} must be a string` });
    return;
  }
  if (rule.type === 'number') {
    const n = Number(value);
    if (Number.isNaN(n)) { errors.push({ field, message: `${field} must be a number` }); return; }
    if (rule.min != null && n < rule.min) errors.push({ field, message: `${field} must be >= ${rule.min}` });
    if (rule.max != null && n > rule.max) errors.push({ field, message: `${field} must be <= ${rule.max}` });
  }
  if (rule.type === 'boolean' && typeof value !== 'boolean' && value !== 'true' && value !== 'false') {
    errors.push({ field, message: `${field} must be a boolean` });
  }
  if (rule.type === 'array') {
    if (!Array.isArray(value)) { errors.push({ field, message: `${field} must be an array` }); return; }
    if (rule.minItems != null && value.length < rule.minItems) {
      errors.push({ field, message: `${field} must contain at least ${rule.minItems} item(s)` });
    }
    if (rule.items) value.forEach((v, i) => checkValue(v, rule.items, `${field}[${i}]`, errors));
  }
  if (rule.type === 'object' && (typeof value !== 'object' || Array.isArray(value))) {
    errors.push({ field, message: `${field} must be an object` });
  }
  if (typeof value === 'string') {
    if (rule.minLength != null && value.length < rule.minLength) {
      errors.push({ field, message: `${field} must be at least ${rule.minLength} characters` });
    }
    if (rule.maxLength != null && value.length > rule.maxLength) {
      errors.push({ field, message: `${field} must be at most ${rule.maxLength} characters` });
    }
    if (rule.email && !EMAIL_RE.test(value)) errors.push({ field, message: `${field} must be a valid email` });
    if (rule.objectId && !OBJECT_ID_RE.test(value)) errors.push({ field, message: `${field} must be a valid id` });
    if (rule.match && !rule.match.test(value)) errors.push({ field, message: rule.message || `${field} has an invalid format` });
  }
  if (rule.enum && !rule.enum.includes(value)) {
    errors.push({ field, message: `${field} must be one of: ${rule.enum.join(', ')}` });
  }
  if (rule.custom) {
    const result = rule.custom(value);
    if (result !== true) errors.push({ field, message: typeof result === 'string' ? result : `${field} is invalid` });
  }
};

export const validate = (schema) => (req, _res, next) => {
  const errors = [];
  for (const location of ['params', 'query', 'body']) {
    const rules = schema[location];
    if (!rules) continue;
    const source = req[location] || {};
    for (const [field, rule] of Object.entries(rules)) {
      checkValue(source[field], rule, field, errors);
    }
  }
  if (errors.length) return next(ApiError.validation('Validation failed', errors));
  return next();
};

export const objectIdParam = (name = 'id') => validate({ params: { [name]: { required: true, objectId: true } } });

export default validate;
