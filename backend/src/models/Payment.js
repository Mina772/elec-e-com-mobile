import mongoose from 'mongoose';
import { PAYMENT_STATUSES, PAYMENT_STATUS } from '../domain/paymentStateMachine.js';

const paymentSchema = new mongoose.Schema(
  {
    order: { type: mongoose.Schema.Types.ObjectId, ref: 'Order', required: true, index: true },
    user: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true, index: true },
    provider: { type: String, enum: ['paymob', 'cod'], required: true },
    providerOrderId: { type: String, default: null, index: true },
    transactionId: { type: String, default: null, index: true },
    paymentKey: { type: String, default: null, select: false },
    amountCents: { type: Number, required: true, min: 0 },
    currency: { type: String, default: 'EGP' },
    status: { type: String, enum: PAYMENT_STATUSES, default: PAYMENT_STATUS.PENDING, index: true },
    /** raw (sanitized) callback payloads for audit/debug */
    callbacks: [
      {
        receivedAt: { type: Date, default: Date.now },
        success: Boolean,
        transactionId: String,
        hmacValid: Boolean,
        outcome: String, // apply | ignore_duplicate | reject
        raw: mongoose.Schema.Types.Mixed,
      },
    ],
    failureReason: { type: String, default: null },
    paidAt: { type: Date, default: null },
  },
  { timestamps: true }
);

// Idempotency guard: a provider transaction may be recorded only once.
paymentSchema.index(
  { provider: 1, transactionId: 1 },
  { unique: true, partialFilterExpression: { transactionId: { $type: 'string' } } }
);

export const Payment = mongoose.model('Payment', paymentSchema);
export default Payment;
