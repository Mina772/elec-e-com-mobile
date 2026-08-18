import * as authService from '../services/authService.js';
import asyncHandler from '../utils/asyncHandler.js';
import { ok, created } from '../utils/apiResponse.js';
import { env } from '../config/env.js';

const meta = (req) => ({ userAgent: req.headers['user-agent'], ip: req.ip });

export const register = asyncHandler(async (req, res) => {
  const { name, email, phone, password } = req.body;
  const result = await authService.register({ name, email, phone, password }, meta(req));
  const data = { user: result.user, accessToken: result.accessToken, refreshToken: result.refreshToken };
  if (!env.isProduction) data.emailVerificationToken = result.emailVerificationToken;
  return created(res, data, 'Account created successfully');
});

export const login = asyncHandler(async (req, res) => {
  const result = await authService.login(req.body, meta(req));
  return ok(res, result, 'Logged in successfully');
});

export const refresh = asyncHandler(async (req, res) => {
  const result = await authService.refresh(req.body.refreshToken, meta(req));
  return ok(res, result, 'Token refreshed');
});

export const logout = asyncHandler(async (req, res) => {
  await authService.logout(req.body.refreshToken);
  return ok(res, {}, 'Logged out successfully');
});

export const forgotPassword = asyncHandler(async (req, res) => {
  const { resetToken } = await authService.forgotPassword(req.body.email);
  const data = {};
  if (!env.isProduction && resetToken) data.resetToken = resetToken;
  return ok(res, data, 'If that email exists, a reset link has been sent');
});

export const resetPassword = asyncHandler(async (req, res) => {
  await authService.resetPassword(req.body);
  return ok(res, {}, 'Password has been reset. Please log in again.');
});

export const changePassword = asyncHandler(async (req, res) => {
  await authService.changePassword(req.user._id, req.body);
  return ok(res, {}, 'Password changed. Other sessions have been signed out.');
});

export const verifyEmail = asyncHandler(async (req, res) => {
  await authService.verifyEmail(req.body.token);
  return ok(res, {}, 'Email verified successfully');
});

export const deleteAccount = asyncHandler(async (req, res) => {
  await authService.deleteAccount(req.user._id, req.body.password);
  return ok(res, {}, 'Account deleted');
});

export const me = asyncHandler(async (req, res) => ok(res, { user: req.user.toSafeJSON() }));
