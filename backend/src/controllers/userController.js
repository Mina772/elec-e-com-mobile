import { User } from '../models/index.js';
import ApiError from '../utils/ApiError.js';
import asyncHandler from '../utils/asyncHandler.js';
import { ok, paginated } from '../utils/apiResponse.js';
import { parsePagination } from '../utils/pagination.js';

export const updateProfile = asyncHandler(async (req, res) => {
  const allowed = ['name', 'phone', 'avatar', 'preferences'];
  for (const key of allowed) {
    if (req.body[key] !== undefined) {
      if (key === 'preferences') Object.assign(req.user.preferences, req.body.preferences);
      else req.user[key] = req.body[key];
    }
  }
  await req.user.save();
  return ok(res, { user: req.user.toSafeJSON() }, 'Profile updated');
});

export const listAddresses = asyncHandler(async (req, res) =>
  ok(res, { addresses: req.user.addresses }));

export const addAddress = asyncHandler(async (req, res) => {
  if (req.body.isDefault) req.user.addresses.forEach((a) => { a.isDefault = false; });
  req.user.addresses.push(req.body);
  await req.user.save();
  return ok(res, { addresses: req.user.addresses }, 'Address added');
});

export const updateAddress = asyncHandler(async (req, res) => {
  const address = req.user.addresses.id(req.params.addressId);
  if (!address) throw ApiError.notFound('Address not found');
  if (req.body.isDefault) req.user.addresses.forEach((a) => { a.isDefault = false; });
  Object.assign(address, req.body);
  await req.user.save();
  return ok(res, { addresses: req.user.addresses }, 'Address updated');
});

export const deleteAddress = asyncHandler(async (req, res) => {
  const address = req.user.addresses.id(req.params.addressId);
  if (!address) throw ApiError.notFound('Address not found');
  address.deleteOne();
  await req.user.save();
  return ok(res, { addresses: req.user.addresses }, 'Address deleted');
});

// ---- Admin customer management ----

export const adminListUsers = asyncHandler(async (req, res) => {
  const { page, limit, skip } = parsePagination(req.query);
  const filter = { deletedAt: null };
  if (req.query.role) filter.role = req.query.role;
  if (req.query.active) filter.isActive = req.query.active === 'true';
  if (req.query.q) {
    const re = new RegExp(String(req.query.q).replace(/[.*+?^${}()|[\]\\]/g, '\\$&'), 'i');
    filter.$or = [{ name: re }, { email: re }, { phone: re }];
  }
  const [items, total] = await Promise.all([
    User.find(filter).sort({ createdAt: -1 }).skip(skip).limit(limit).lean(),
    User.countDocuments(filter),
  ]);
  return paginated(res, { items, page, limit, total });
});

export const adminGetUser = asyncHandler(async (req, res) => {
  const user = await User.findById(req.params.id);
  if (!user) throw ApiError.notFound('User not found');
  return ok(res, { user: user.toSafeJSON() });
});

export const adminSetUserStatus = asyncHandler(async (req, res) => {
  const user = await User.findById(req.params.id).select('+tokenVersion');
  if (!user) throw ApiError.notFound('User not found');
  if (user._id.equals(req.user._id)) throw ApiError.badRequest('You cannot change your own status');
  user.isActive = Boolean(req.body.isActive);
  if (!user.isActive) user.tokenVersion = (user.tokenVersion || 0) + 1;
  await user.save();
  res.locals.auditResourceId = user._id.toString();
  return ok(res, { user: user.toSafeJSON() }, `Account ${user.isActive ? 'activated' : 'deactivated'}`);
});

export const adminSetUserRole = asyncHandler(async (req, res) => {
  const user = await User.findById(req.params.id);
  if (!user) throw ApiError.notFound('User not found');
  if (user._id.equals(req.user._id)) throw ApiError.badRequest('You cannot change your own role');
  user.role = req.body.role;
  await user.save();
  res.locals.auditResourceId = user._id.toString();
  res.locals.auditMeta = { newRole: user.role };
  return ok(res, { user: user.toSafeJSON() }, 'Role updated');
});
