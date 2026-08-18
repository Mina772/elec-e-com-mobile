import { Order, User, Product, Payment, Review } from '../models/index.js';
import { PAYMENT_STATUS } from '../domain/paymentStateMachine.js';
import { ORDER_STATUS } from '../domain/orderStateMachine.js';
import * as inventoryService from './inventoryService.js';

const REVENUE_MATCH = { paymentStatus: PAYMENT_STATUS.PAID, status: { $nin: [ORDER_STATUS.CANCELLED, ORDER_STATUS.RETURNED] } };
const codMatch = { paymentMethod: 'cod', status: { $nin: [ORDER_STATUS.CANCELLED, ORDER_STATUS.RETURNED] } };

/** High-level KPIs for the admin dashboard. */
export const dashboard = async () => {
  const [
    revenueAgg, orderCount, pendingOrders, customerCount, productCount,
    failedPayments, lowStock, recentOrders, topProducts,
  ] = await Promise.all([
    Order.aggregate([
      { $match: { $or: [REVENUE_MATCH, codMatch] } },
      { $group: { _id: null, revenue: { $sum: '$total' }, orders: { $sum: 1 }, aov: { $avg: '$total' } } },
    ]),
    Order.countDocuments({}),
    Order.countDocuments({ status: ORDER_STATUS.PENDING }),
    User.countDocuments({ role: 'customer', deletedAt: null }),
    Product.countDocuments({ deletedAt: null }),
    Payment.countDocuments({ status: PAYMENT_STATUS.FAILED }),
    inventoryService.lowStockProducts(10),
    Order.find().sort({ createdAt: -1 }).limit(10).populate('user', 'name email').lean(),
    Product.find({ deletedAt: null }).sort({ soldCount: -1 }).limit(10)
      .select('name sku soldCount price stock images ratingAverage').lean(),
  ]);

  return {
    revenue: revenueAgg[0]?.revenue || 0,
    averageOrderValue: Math.round((revenueAgg[0]?.aov || 0) * 100) / 100,
    paidOrders: revenueAgg[0]?.orders || 0,
    totalOrders: orderCount,
    pendingOrders,
    customers: customerCount,
    products: productCount,
    failedPayments,
    lowStockProducts: lowStock,
    recentOrders,
    topProducts,
  };
};

/** Sales time-series: period = daily | weekly | monthly. */
export const salesSeries = async ({ period = 'daily', days = 30 } = {}) => {
  const formats = { daily: '%Y-%m-%d', weekly: '%G-W%V', monthly: '%Y-%m' };
  const format = formats[period] || formats.daily;
  const since = new Date(Date.now() - days * 24 * 60 * 60 * 1000);
  return Order.aggregate([
    { $match: { createdAt: { $gte: since }, $or: [REVENUE_MATCH, codMatch] } },
    {
      $group: {
        _id: { $dateToString: { format, date: '$createdAt' } },
        revenue: { $sum: '$total' },
        orders: { $sum: 1 },
        items: { $sum: { $sum: '$items.quantity' } },
      },
    },
    { $sort: { _id: 1 } },
    { $project: { _id: 0, period: '$_id', revenue: 1, orders: 1, items: 1 } },
  ]);
};

export const topCategories = async (limit = 10) =>
  Order.aggregate([
    { $match: { $or: [REVENUE_MATCH, codMatch] } },
    { $unwind: '$items' },
    { $lookup: { from: 'products', localField: 'items.product', foreignField: '_id', as: 'product' } },
    { $unwind: '$product' },
    { $lookup: { from: 'categories', localField: 'product.category', foreignField: '_id', as: 'category' } },
    { $unwind: '$category' },
    {
      $group: {
        _id: '$category._id',
        name: { $first: '$category.name' },
        revenue: { $sum: '$items.lineTotal' },
        units: { $sum: '$items.quantity' },
      },
    },
    { $sort: { revenue: -1 } },
    { $limit: limit },
  ]);

export const customerGrowth = async (days = 90) => {
  const since = new Date(Date.now() - days * 24 * 60 * 60 * 1000);
  return User.aggregate([
    { $match: { role: 'customer', createdAt: { $gte: since } } },
    { $group: { _id: { $dateToString: { format: '%Y-%m-%d', date: '$createdAt' } }, count: { $sum: 1 } } },
    { $sort: { _id: 1 } },
    { $project: { _id: 0, date: '$_id', count: 1 } },
  ]);
};

export const reviewStats = async () => {
  const [byStatus] = await Promise.all([
    Review.aggregate([{ $group: { _id: '$status', count: { $sum: 1 } } }]),
  ]);
  return Object.fromEntries(byStatus.map((s) => [s._id, s.count]));
};

export default { dashboard, salesSeries, topCategories, customerGrowth, reviewStats };
