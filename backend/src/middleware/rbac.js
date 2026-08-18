import ApiError from '../utils/ApiError.js';

/**
 * Role-Based Access Control — permissions are enforced here on the backend;
 * Flutter UI restrictions are cosmetic only.
 */
export const PERMISSIONS = Object.freeze({
  admin: ['*'],
  manager: [
    'products:read', 'products:write',
    'categories:read', 'categories:write',
    'brands:read', 'brands:write',
    'orders:read', 'orders:write',
    'customers:read',
    'coupons:read', 'coupons:write',
    'reviews:read', 'reviews:moderate',
    'banners:read', 'banners:write',
    'inventory:read', 'inventory:write',
    'analytics:read',
  ],
  inventory_manager: [
    'products:read',
    'inventory:read', 'inventory:write',
    'orders:read',
  ],
  support: [
    'orders:read', 'orders:write',
    'customers:read',
    'reviews:read', 'reviews:moderate',
  ],
  customer: [],
});

export const hasPermission = (role, permission) => {
  const perms = PERMISSIONS[role] || [];
  return perms.includes('*') || perms.includes(permission);
};

/** Restrict a route to specific roles. */
export const requireRole = (...roles) => (req, _res, next) => {
  if (!req.user) return next(ApiError.unauthorized());
  if (!roles.includes(req.user.role)) return next(ApiError.forbidden());
  return next();
};

/** Restrict a route to holders of a fine-grained permission. */
export const requirePermission = (permission) => (req, _res, next) => {
  if (!req.user) return next(ApiError.unauthorized());
  if (!hasPermission(req.user.role, permission)) return next(ApiError.forbidden());
  return next();
};

/** Any staff role (non-customer). */
export const requireStaff = (req, _res, next) => {
  if (!req.user) return next(ApiError.unauthorized());
  if (req.user.role === 'customer') return next(ApiError.forbidden());
  return next();
};

export default { PERMISSIONS, hasPermission, requireRole, requirePermission, requireStaff };
