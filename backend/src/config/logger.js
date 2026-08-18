import winston from 'winston';
import { env } from './env.js';

const SENSITIVE_KEYS = new Set([
  'password', 'passwordhash', 'newpassword', 'currentpassword', 'confirmpassword',
  'token', 'accesstoken', 'refreshtoken', 'authorization', 'apikey', 'secret',
  'secretkey', 'hmac', 'cardnumber', 'cvv', 'pan',
]);

/** Recursively redact sensitive keys before anything reaches the logs. */
export const redact = (value, depth = 0) => {
  if (depth > 6 || value === null || typeof value !== 'object') return value;
  if (Array.isArray(value)) return value.map((v) => redact(v, depth + 1));
  const out = {};
  for (const [k, v] of Object.entries(value)) {
    out[k] = SENSITIVE_KEYS.has(k.toLowerCase()) ? '[REDACTED]' : redact(v, depth + 1);
  }
  return out;
};

const logger = winston.createLogger({
  level: env.logLevel,
  format: winston.format.combine(
    winston.format.timestamp(),
    winston.format.errors({ stack: true }),
    winston.format.json()
  ),
  defaultMeta: { service: 'electromart-api' },
  transports: [
    new winston.transports.Console({
      format: env.isProduction
        ? winston.format.json()
        : winston.format.combine(winston.format.colorize(), winston.format.simple()),
      silent: env.isTest,
    }),
  ],
});

export default logger;
