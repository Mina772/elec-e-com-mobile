import { Coupon } from '../models/index.js';
import ApiError from '../utils/ApiError.js';
import asyncHandler from '../utils/asyncHandler.js';
import { ok, created, paginated } from '../utils/apiResponse.js';
import { parsePagination } from '../utils/pagination.js';

export const adminList = asyncHandler(async (req, res) => {
  const { page, limit, skip } = parsePagination(req.query);
  const filter = {};
  if (req.query.active) filter.isActive = req.query.active === 'true';
  if (req.query.q) filter.code = new RegExp(String(req.query.q).replace(/[.*+?^${}()|[\]\\]/g, '\\$&'), 'i');
  const [items, total] = await Promise.all([
    Coupon.find(filter).sort({ createdAt: -1 }).skip(skip).limit(limit).lean(),
    Coupon.countDocuments(filter),
  ]);
  return paginated(res, { items, page, limit, total });
});

export const adminCreate = asyncHandler(async (req, res) => {
  const coupon = await Coupon.create(req.body);
  res.locals.auditResourceId = coupon._id.toString();
  return created(res, { coupon }, 'Coupon created');
});

export const adminUpdate = asyncHandler(async (req, res) => {
  const coupon = await Coupon.findByIdAndUpdate(req.params.id, req.body, { new: true, runValidators: true });
  if (!coupon) throw ApiError.notFound('Coupon not found');
  res.locals.auditResourceId = coupon._id.toString();
  return ok(res, { coupon }, 'Coupon updated');
});

export const adminDelete = asyncHandler(async (req, res) => {
  const coupon = await Coupon.findByIdAndDelete(req.params.id);
  if (!coupon) throw ApiError.notFound('Coupon not found');
  res.locals.auditResourceId = req.params.id;
  return ok(res, {}, 'Coupon deleted');
});
