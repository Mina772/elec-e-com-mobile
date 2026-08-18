import mongoose from 'mongoose';

export const INVENTORY_TX_TYPES = Object.freeze([
  'restock',       // manual stock addition
  'adjustment',    // manual correction (+/-)
  'sale',          // committed on order confirmation
  'reservation',   // reserved during checkout
  'release',       // reservation released (cancel/failed payment)
  'return',        // returned goods back to stock
]);

const inventoryTransactionSchema = new mongoose.Schema(
  {
    product: { type: mongoose.Schema.Types.ObjectId, ref: 'Product', required: true, index: true },
    variantSku: { type: String, default: null },
    sku: { type: String, required: true },
    type: { type: String, enum: INVENTORY_TX_TYPES, required: true, index: true },
    quantity: { type: Number, required: true }, // signed: negative = stock out
    stockAfter: { type: Number },
    reference: { type: String, default: null }, // e.g. order number
    warehouse: { type: String, default: 'main' },
    actor: { type: mongoose.Schema.Types.ObjectId, ref: 'User', default: null },
    note: { type: String, maxlength: 500 },
  },
  { timestamps: true }
);

inventoryTransactionSchema.index({ createdAt: -1 });

export const InventoryTransaction = mongoose.model('InventoryTransaction', inventoryTransactionSchema);
export default InventoryTransaction;
