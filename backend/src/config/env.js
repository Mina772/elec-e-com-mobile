import dotenv from 'dotenv';

dotenv.config();

const required = (name, fallback) => {
  const value = process.env[name] ?? fallback;
  if (value === undefined && process.env.NODE_ENV === 'production') {
    throw new Error(`Missing required environment variable: ${name}`);
  }
  return value;
};

export const env = {
  nodeEnv: process.env.NODE_ENV || 'development',
  isProduction: process.env.NODE_ENV === 'production',
  isTest: process.env.NODE_ENV === 'test',
  port: parseInt(process.env.PORT || '5000', 10),
  apiPrefix: '/api/v1',
  appName: process.env.APP_NAME || 'ElectroMart',
  appUrl: process.env.APP_URL || 'http://localhost:5000',

  mongoUri: required('MONGODB_URI', 'mongodb://127.0.0.1:27017/electromart'),

  jwt: {
    accessSecret: required('JWT_ACCESS_SECRET', 'dev-only-access-secret-change-me'),
    refreshSecret: required('JWT_REFRESH_SECRET', 'dev-only-refresh-secret-change-me'),
    accessExpiresIn: process.env.JWT_ACCESS_EXPIRES_IN || '15m',
    refreshExpiresIn: process.env.JWT_REFRESH_EXPIRES_IN || '30d',
  },

  paymob: {
    baseUrl: process.env.PAYMOB_BASE_URL || 'https://accept.paymob.com',
    apiKey: process.env.PAYMOB_API_KEY || '',
    secretKey: process.env.PAYMOB_SECRET_KEY || '',
    publicKey: process.env.PAYMOB_PUBLIC_KEY || '',
    integrationId: process.env.PAYMOB_INTEGRATION_ID || '',
    iframeId: process.env.PAYMOB_IFRAME_ID || '',
    hmacSecret: process.env.PAYMOB_HMAC_SECRET || '',
    currency: process.env.PAYMOB_CURRENCY || 'EGP',
    callbackUrl: process.env.PAYMOB_CALLBACK_URL || '',
  },

  currency: process.env.DEFAULT_CURRENCY || 'EGP',
  taxRate: parseFloat(process.env.TAX_RATE || '0.14'),
  freeShippingThreshold: parseFloat(process.env.FREE_SHIPPING_THRESHOLD || '5000'),

  cors: {
    origins: (process.env.CORS_ORIGINS || '*').split(',').map((s) => s.trim()),
  },

  rateLimit: {
    windowMs: parseInt(process.env.RATE_LIMIT_WINDOW_MS || '900000', 10),
    max: parseInt(process.env.RATE_LIMIT_MAX || '300', 10),
    authMax: parseInt(process.env.RATE_LIMIT_AUTH_MAX || '20', 10),
  },

  uploads: {
    dir: process.env.UPLOAD_DIR || 'uploads',
    maxFileSizeMb: parseInt(process.env.UPLOAD_MAX_FILE_SIZE_MB || '5', 10),
  },

  email: {
    host: process.env.SMTP_HOST || '',
    port: parseInt(process.env.SMTP_PORT || '587', 10),
    user: process.env.SMTP_USER || '',
    pass: process.env.SMTP_PASS || '',
    from: process.env.EMAIL_FROM || 'no-reply@electromart.example',
  },

  logLevel: process.env.LOG_LEVEL || 'info',
};

export default env;
