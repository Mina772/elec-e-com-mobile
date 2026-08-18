import mongoose from 'mongoose';
import { ORDER_STATUSES, ORDER_STATUS } from '../domain/orderStateMachine.js';
import { PAYMENT_STATUSES, PAYMENT_STATUS } from '../domain/paymentStateMachine.js';

const orderItemSchema = new mongoose.Schema(
  {
    product: { type: mongoose.Schema.Types.ObjectId, ref: 'Product', required: true },
    variantSku: { type: String, default: null },
    name: { type: String, required: true },
    image: { type: String },
    sku: { type: String, required: true },
    unitPrice: { type: Number, required: true, min: 0 },
    quantity: { type: Number, required: true, min: 1 },
    lineTotal: { type: Number, required: true, min: 0 },
    variantLabel: { type: String, default: null },
  },
  { _id: true }
);

const addressSnapshotSchema = new mongoose.Schema(
  {
    fullName: String,
    phone: String,
    street: String,
    building: String,
    apartment: String,
    city: String,
    state: String,
    postalCode: String,
    country: String,
  },
  { _id: false }
);

const statusHistorySchema = new mongoose.Schema(
  {
    status: { type: String, enum: ORDER_STATUSES, required: true },
    note: String,
    actor: { type: mongoose.Schema.Types.ObjectId, ref: 'User', default: null },
    at: { type: Date, default: Date.now },
  },
  { _id: false }
);

const orderSchema = new mongoose.Schema(
  {
    user: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true, index: true },
    orderNumber: { type: String, unique: true, index: true },
    items: { type: [orderItemSchema], validate: [(v) => v.length > 0, 'Order must contain at least one item'] },
    subtotal: { type: Number, required: true, min: 0 },
    discount: { type: Number, default: 0, min: 0 },
    coupon: {
      code: String,
      discount: Number,
    },
    shippingFee: { type: Number, default: 0, min: 0 },
    shippingMethod: { type: String, enum: ['standard', 'express', 'pickup'], default: 'standard' },
    tax: { type: Number, default: 0, min: 0 },
    total: { type: Number, required: true, min: 0 },
    currency: { type: String, default: 'EGP' },
    paymentMethod: { type: String, enum: ['paymob', 'cod'], required: true },
    paymentStatus: { type: String, enum: PAYMENT_STATUSES, default: PAYMENT_STATUS.PENDING, index: true },
    status: { type: String, enum: ORDER_STATUSES, default: ORDER_STATUS.PENDING, index: true },
    statusHistory: [statusHistorySchema],
    shippingAddress: { type: addressSnapshotSchema, required: true },
    billingAddress: { type: addressSnapshotSchema },
    trackingNumber: { type: String, default: null },
    carrier: { type: String, default: null },
    paymentTransactionRef: { type: String, default: null },
    /** idempotency key supplied by the client to prevent duplicate orders */
    idempotencyKey: { type: String, default: null },
    notes: { type: String, maxlength: 1000 },
    cancelledReason: { type: String, default: null },
    deliveredAt: { type: Date, default: null },
  },
  { timestamps: true }
);

orderSchema.index(
  { user: 1, idempotencyKey: 1 },
  { unique: true, partialFilterExpression: { idempotencyKey: { $type: 'string' } } }
);
orderSchema.index({ createdAt: -1 });
orderSchema.index({ status: 1, createdAt: -1 });

orderSchema.pre('validate', function preValidate(next) {
  if (!this.orderNumber) {
    const ts = Date.now().toString(36).toUpperCase();
    const rnd = Math.random().toString(36).slice(2, 7).toUpperCase();
    this.orderNumber = `EM-${ts}-${rnd}`;
  }
  if (this.isNew && (!this.statusHistory || this.statusHistory.length === 0)) {
    this.statusHistory = [{ status: this.status, at: new Date(), note: 'Order placed' }];
  }
  next();
});

export const Order = mongoose.model('Order', orderSchema);
export default Order;
