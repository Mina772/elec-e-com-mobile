import { Notification } from '../models/index.js';
import { parsePagination } from '../utils/pagination.js';
import ApiError from '../utils/ApiError.js';

/**
 * Notification service. Persists in-app notifications now; push delivery
 * (FCM/APNs) plugs into `dispatchPush` without changing call sites.
 */
export const notify = async (userId, { title, message, type = 'system', metadata = {} }) => {
  const notification = await Notification.create({ user: userId, title, message, type, metadata });
  // Push-notification hook — integrate FCM here.
  return notification;
};

export const listForUser = async (userId, query) => {
  const { page, limit, skip } = parsePagination(query, { defaultLimit: 25 });
  const filter = { user: userId };
  if (query.unread === 'true') filter.isRead = false;
  const [items, total, unreadCount] = await Promise.all([
    Notification.find(filter).sort({ createdAt: -1 }).skip(skip).limit(limit).lean(),
    Notification.countDocuments(filter),
    Notification.countDocuments({ user: userId, isRead: false }),
  ]);
  return { items, total, page, limit, unreadCount };
};

export const markRead = async (userId, notificationId) => {
  const updated = await Notification.findOneAndUpdate(
    { _id: notificationId, user: userId },
    { $set: { isRead: true } },
    { new: true }
  );
  if (!updated) throw ApiError.notFound('Notification not found');
  return updated;
};

export const markAllRead = (userId) =>
  Notification.updateMany({ user: userId, isRead: false }, { $set: { isRead: true } });

export default { notify, listForUser, markRead, markAllRead };
