import * as analyticsService from '../services/analyticsService.js';
import * as inventoryService from '../services/inventoryService.js';
import { AuditLog } from '../models/index.js';
import asyncHandler from '../utils/asyncHandler.js';
import { ok, paginated } from '../utils/apiResponse.js';
import { parsePagination } from '../utils/pagination.js';

export const dashboard = asyncHandler(async (_req, res) =>
  ok(res, await analyticsService.dashboard()));

export const salesSeries = asyncHandler(async (req, res) =>
  ok(res, {
    series: await analyticsService.salesSeries({
      period: req.query.period,
      days: Math.min(365, parseInt(req.query.days, 10) || 30),
    }),
  }));

export const topCategories = asyncHandler(async (_req, res) =>
  ok(res, { categories: await analyticsService.topCategories() }));

export const customerGrowth = asyncHandler(async (req, res) =>
  ok(res, { growth: await analyticsService.customerGrowth(parseInt(req.query.days, 10) || 90) }));

export const lowStock = asyncHandler(async (_req, res) =>
  ok(res, { products: await inventoryService.lowStockProducts() }));

export const adjustStock = asyncHandler(async (req, res) => {
  const { stockAfter, product } = await inventoryService.adjustStock({
    productId: req.body.productId,
    variantSku: req.body.variantSku || null,
    delta: Number(req.body.delta),
    note: req.body.note,
    actor: req.user._id,
  });
  res.locals.auditResourceId = String(product._id);
  res.locals.auditMeta = { delta: req.body.delta, stockAfter };
  return ok(res, { stockAfter }, 'Stock adjusted');
});

export const stockHistory = asyncHandler(async (req, res) => {
  const { page, limit } = parsePagination(req.query, { defaultLimit: 50 });
  const result = await inventoryService.stockHistory(req.query.productId || null, { page, limit });
  return paginated(res, result);
});

export const auditLogs = asyncHandler(async (req, res) => {
  const { page, limit, skip } = parsePagination(req.query, { defaultLimit: 50 });
  const filter = {};
  if (req.query.action) filter.action = req.query.action;
  const [items, total] = await Promise.all([
    AuditLog.find(filter).sort({ createdAt: -1 }).skip(skip).limit(limit)
      .populate('actor', 'name email role').lean(),
    AuditLog.countDocuments(filter),
  ]);
  return paginated(res, { items, page, limit, total });
});
