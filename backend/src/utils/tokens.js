import jwt from 'jsonwebtoken';
import crypto from 'node:crypto';
import { env } from '../config/env.js';

export const signAccessToken = (user) =>
  jwt.sign(
    { sub: user._id.toString(), role: user.role, tv: user.tokenVersion || 0 },
    env.jwt.accessSecret,
    { expiresIn: env.jwt.accessExpiresIn, issuer: 'electromart' }
  );

export const signRefreshToken = (user, jti) =>
  jwt.sign(
    { sub: user._id.toString(), jti, tv: user.tokenVersion || 0 },
    env.jwt.refreshSecret,
    { expiresIn: env.jwt.refreshExpiresIn, issuer: 'electromart' }
  );

export const verifyAccessToken = (token) =>
  jwt.verify(token, env.jwt.accessSecret, { issuer: 'electromart' });

export const verifyRefreshToken = (token) =>
  jwt.verify(token, env.jwt.refreshSecret, { issuer: 'electromart' });

/** SHA-256 hash used to persist refresh tokens & reset tokens (never store raw). */
export const hashToken = (token) =>
  crypto.createHash('sha256').update(token).digest('hex');

export const randomToken = (bytes = 32) => crypto.randomBytes(bytes).toString('hex');

export default { signAccessToken, signRefreshToken, verifyAccessToken, verifyRefreshToken, hashToken, randomToken };
