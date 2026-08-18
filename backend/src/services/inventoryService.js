import { Product, InventoryTransaction } from '../models/index.js';
import ApiError from '../utils/ApiError.js';

/**
 * Inventory service — all stock mutations are atomic ($inc with guards)
 * to prevent overselling under concurrent checkouts.
 */

const logTx = (fields) => InventoryTransaction.create(fields);

/**
 * Atomically reserve stock for a set of order lines.
 * Rolls back partial reservations if any line fails.
 * @param {Array<{productId, variantSku, quantity, sku, name}>} lines
 * @param {string} reference order number
 */
export const reserveStock = async (lines, reference, actor = null) => {
  const reserved = [];
  try {
    for (const line of lines) {
      let updated;
      if (line.variantSku) {
        updated = await Product.findOneAndUpdate(
          {
            _id: line.productId,
            variants: { $elemMatch: { sku: line.variantSku, stock: { $gte: line.quantity }, isActive: true } },
          },
          { $inc: { 'variants.$.stock': -line.quantity } },
          { new: true }
        );
      } else {
        updated = await Product.findOneAndUpdate(
          { _id: line.productId, stock: { $gte: line.quantity } },
          { $inc: { stock: -line.quantity } },
          { new: true }
        );
      }
      if (!updated) {
        const err = ApiError.conflict(`Insufficient stock for "${line.name}"`, [
          { field: 'items', productId: String(line.productId), variantSku: line.variantSku || null, code: 'OUT_OF_STOCK' },
        ]);
        err.code = 'OUT_OF_STOCK';
        throw err;
      }
      reserved.push(line);
      const stockAfter = line.variantSku
        ? updated.variants.find((v) => v.sku === line.variantSku)?.stock
        : updated.stock;
      await logTx({
        product: line.productId, variantSku: line.variantSku || null, sku: line.sku,
        type: 'reservation', quantity: -line.quantity, stockAfter, reference, actor,
      });
    }
  } catch (err) {
    // rollback whatever was reserved
    await releaseStock(reserved, reference, actor, 'release');
    throw err;
  }
};

/** Return reserved stock (cancellation, failed payment, return). */
export const releaseStock = async (lines, reference, actor = null, type = 'release') => {
  for (const line of lines) {
    let updated;
    if (line.variantSku) {
      updated = await Product.findOneAndUpdate(
        { _id: line.productId, 'variants.sku': line.variantSku },
        { $inc: { 'variants.$.stock': line.quantity } },
        { new: true }
      );
    } else {
      updated = await Product.findOneAndUpdate(
        { _id: line.productId },
        { $inc: { stock: line.quantity } },
        { new: true }
      );
    }
    if (updated) {
      const stockAfter = line.variantSku
        ? updated.variants.find((v) => v.sku === line.variantSku)?.stock
        : updated.stock;
      await logTx({
        product: line.productId, variantSku: line.variantSku || null, sku: line.sku,
        type, quantity: line.quantity, stockAfter, reference, actor,
      });
    }
  }
};

/** Mark reserved quantities as sold (order confirmed/paid). */
export const commitSale = async (lines, reference) => {
  for (const line of lines) {
    await Product.updateOne({ _id: line.productId }, { $inc: { soldCount: line.quantity } });
    await logTx({
      product: line.productId, variantSku: line.variantSku || null, sku: line.sku,
      type: 'sale', quantity: -line.quantity, reference,
    });
  }
};

/** Manual admin stock adjustment (+/-). */
export const adjustStock = async ({ productId, variantSku, delta, note, actor }) => {
  const product = await Product.findById(productId);
  if (!product || product.deletedAt) throw ApiError.notFound('Product not found');

  let stockAfter;
  let sku = product.sku;
  if (variantSku) {
    const variant = product.variants.find((v) => v.sku === variantSku);
    if (!variant) throw ApiError.notFound('Variant not found');
    if (variant.stock + delta < 0) throw ApiError.badRequest('Adjustment would make stock negative');
    variant.stock += delta;
    stockAfter = variant.stock;
    sku = variant.sku;
  } else {
    if (product.stock + delta < 0) throw ApiError.badRequest('Adjustment would make stock negative');
    product.stock += delta;
    stockAfter = product.stock;
  }
  await product.save();
  await logTx({
    product: product._id, variantSku: variantSku || null, sku,
    type: delta >= 0 ? 'restock' : 'adjustment', quantity: delta, stockAfter,
    note, actor,
  });
  return { product, stockAfter };
};

export const lowStockProducts = async (limit = 50) =>
  Product.find({
    isActive: true,
    deletedAt: null,
    $expr: { $lte: ['$stock', '$lowStockThreshold'] },
  })
    .sort({ stock: 1 })
    .limit(limit)
    .select('name sku stock lowStockThreshold images price')
    .lean();

export const stockHistory = async (productId, { page = 1, limit = 50 } = {}) => {
  const filter = productId ? { product: productId } : {};
  const [items, total] = await Promise.all([
    InventoryTransaction.find(filter)
      .sort({ createdAt: -1 })
      .skip((page - 1) * limit)
      .limit(limit)
      .populate('actor', 'name role')
      .populate('product', 'name sku')
      .lean(),
    InventoryTransaction.countDocuments(filter),
  ]);
  return { items, total, page, limit };
};

export default { reserveStock, releaseStock, commitSale, adjustStock, lowStockProducts, stockHistory };
