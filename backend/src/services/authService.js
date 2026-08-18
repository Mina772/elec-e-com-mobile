import crypto from 'node:crypto';
import { User, RefreshToken, Cart, Wishlist } from '../models/index.js';
import ApiError from '../utils/ApiError.js';
import {
  signAccessToken, signRefreshToken, verifyRefreshToken, hashToken, randomToken,
} from '../utils/tokens.js';
import logger from '../config/logger.js';

const issueTokenPair = async (user, { userAgent, ip, family } = {}) => {
  const jti = crypto.randomUUID();
  const tokenFamily = family || crypto.randomUUID();
  const refreshToken = signRefreshToken(user, jti);
  const decoded = verifyRefreshToken(refreshToken);
  await RefreshToken.create({
    user: user._id,
    jti,
    tokenHash: hashToken(refreshToken),
    family: tokenFamily,
    userAgent: userAgent || null,
    ip: ip || null,
    expiresAt: new Date(decoded.exp * 1000),
  });
  return { accessToken: signAccessToken(user), refreshToken };
};

export const register = async ({ name, email, phone, password }, meta = {}) => {
  const existing = await User.findOne({ email: email.toLowerCase() });
  if (existing) throw ApiError.conflict('An account with this email already exists');

  const passwordHash = await User.hashPassword(password);
  const verificationToken = randomToken(24);
  const user = await User.create({
    name,
    email,
    phone,
    passwordHash,
    emailVerificationTokenHash: hashToken(verificationToken),
  });

  // Provision empty cart & wishlist so the app never sees 404s.
  await Promise.all([Cart.create({ user: user._id, items: [] }), Wishlist.create({ user: user._id, products: [] })]);

  // Email delivery is pluggable; in dev the token is logged for manual verification.
  logger.info(`Email verification token issued for ${email}`);

  const tokens = await issueTokenPair(user, meta);
  return { user: user.toSafeJSON(), ...tokens, emailVerificationToken: verificationToken };
};

export const login = async ({ email, password }, meta = {}) => {
  const user = await User.findOne({ email: email.toLowerCase(), deletedAt: null })
    .select('+passwordHash +tokenVersion');
  if (!user || !(await user.comparePassword(password))) {
    throw ApiError.unauthorized('Invalid email or password');
  }
  if (!user.isActive) throw ApiError.forbidden('Account is deactivated. Contact support.');

  user.lastLoginAt = new Date();
  await user.save();

  const tokens = await issueTokenPair(user, meta);
  return { user: user.toSafeJSON(), ...tokens };
};

/** Rotating refresh: presented token is revoked, reuse revokes the family. */
export const refresh = async (presentedToken, meta = {}) => {
  let payload;
  try {
    payload = verifyRefreshToken(presentedToken);
  } catch {
    throw ApiError.unauthorized('Invalid refresh token');
  }

  const stored = await RefreshToken.findOne({ jti: payload.jti });
  if (!stored || stored.tokenHash !== hashToken(presentedToken)) {
    throw ApiError.unauthorized('Refresh token not recognized');
  }
  if (stored.revokedAt) {
    // Token reuse => possible theft: revoke entire family.
    await RefreshToken.updateMany({ family: stored.family }, { $set: { revokedAt: new Date() } });
    logger.warn(`Refresh token reuse detected for user ${payload.sub}; family revoked`);
    throw ApiError.unauthorized('Session revoked due to suspicious activity');
  }

  const user = await User.findById(payload.sub).select('+tokenVersion');
  if (!user || !user.isActive || user.deletedAt) throw ApiError.unauthorized('Account unavailable');
  if ((user.tokenVersion || 0) !== (payload.tv || 0)) throw ApiError.unauthorized('Session has been revoked');

  const pair = await issueTokenPair(user, { ...meta, family: stored.family });
  stored.revokedAt = new Date();
  stored.replacedByJti = verifyRefreshToken(pair.refreshToken).jti;
  await stored.save();

  return { user: user.toSafeJSON(), ...pair };
};

export const logout = async (presentedToken) => {
  try {
    const payload = verifyRefreshToken(presentedToken);
    await RefreshToken.updateOne({ jti: payload.jti }, { $set: { revokedAt: new Date() } });
  } catch {
    /* logout is idempotent */
  }
};

export const forgotPassword = async (email) => {
  const user = await User.findOne({ email: email.toLowerCase(), deletedAt: null });
  // Do not reveal whether the account exists.
  if (!user) return { resetToken: null };
  const resetToken = randomToken(24);
  user.passwordResetTokenHash = hashToken(resetToken);
  user.passwordResetExpiresAt = new Date(Date.now() + 30 * 60 * 1000);
  await user.save();
  logger.info(`Password reset token issued for ${email}`);
  return { resetToken }; // handed to the mailer service; returned only in tests/dev
};

export const resetPassword = async ({ token, password }) => {
  const user = await User.findOne({
    passwordResetTokenHash: hashToken(token),
    passwordResetExpiresAt: { $gt: new Date() },
  }).select('+tokenVersion');
  if (!user) throw ApiError.badRequest('Reset token is invalid or has expired');

  user.passwordHash = await User.hashPassword(password);
  user.passwordResetTokenHash = undefined;
  user.passwordResetExpiresAt = undefined;
  user.tokenVersion = (user.tokenVersion || 0) + 1; // revoke all sessions
  await user.save();
  await RefreshToken.updateMany({ user: user._id }, { $set: { revokedAt: new Date() } });
};

export const changePassword = async (userId, { currentPassword, newPassword }) => {
  const user = await User.findById(userId).select('+passwordHash +tokenVersion');
  if (!user) throw ApiError.notFound('User not found');
  if (!(await user.comparePassword(currentPassword))) {
    throw ApiError.badRequest('Current password is incorrect');
  }
  user.passwordHash = await User.hashPassword(newPassword);
  user.tokenVersion = (user.tokenVersion || 0) + 1;
  await user.save();
  await RefreshToken.updateMany({ user: user._id }, { $set: { revokedAt: new Date() } });
};

export const verifyEmail = async (token) => {
  const user = await User.findOne({ emailVerificationTokenHash: hashToken(token) })
    .select('+emailVerificationTokenHash');
  if (!user) throw ApiError.badRequest('Verification token is invalid');
  user.isEmailVerified = true;
  user.emailVerificationTokenHash = undefined;
  await user.save();
};

export const deleteAccount = async (userId, password) => {
  const user = await User.findById(userId).select('+passwordHash +tokenVersion');
  if (!user) throw ApiError.notFound('User not found');
  if (!(await user.comparePassword(password))) throw ApiError.badRequest('Password is incorrect');
  user.deletedAt = new Date();
  user.isActive = false;
  user.tokenVersion = (user.tokenVersion || 0) + 1;
  user.email = `deleted+${user._id}@deleted.electromart`;
  await user.save();
  await RefreshToken.updateMany({ user: user._id }, { $set: { revokedAt: new Date() } });
};

export default {
  register, login, refresh, logout, forgotPassword, resetPassword,
  changePassword, verifyEmail, deleteAccount,
};
