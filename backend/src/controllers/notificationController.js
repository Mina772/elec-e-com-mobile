import * as notificationService from '../services/notificationService.js';
import asyncHandler from '../utils/asyncHandler.js';
import { ok } from '../utils/apiResponse.js';

export const list = asyncHandler(async (req, res) =>
  ok(res, await notificationService.listForUser(req.user._id, req.query)));

export const markRead = asyncHandler(async (req, res) =>
  ok(res, { notification: await notificationService.markRead(req.user._id, req.params.id) }, 'Marked as read'));

export const markAllRead = asyncHandler(async (req, res) => {
  await notificationService.markAllRead(req.user._id);
  return ok(res, {}, 'All notifications marked as read');
});
