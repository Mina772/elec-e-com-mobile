import mongoose from 'mongoose';

export const NOTIFICATION_TYPES = Object.freeze([
  'order', 'payment', 'promotion', 'stock', 'wishlist', 'account', 'system',
]);

const notificationSchema = new mongoose.Schema(
  {
    user: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true, index: true },
    title: { type: String, required: true, maxlength: 150 },
    message: { type: String, required: true, maxlength: 1000 },
    type: { type: String, enum: NOTIFICATION_TYPES, default: 'system', index: true },
    isRead: { type: Boolean, default: false, index: true },
    metadata: { type: mongoose.Schema.Types.Mixed, default: {} },
  },
  { timestamps: true }
);

notificationSchema.index({ user: 1, createdAt: -1 });

export const Notification = mongoose.model('Notification', notificationSchema);
export default Notification;
