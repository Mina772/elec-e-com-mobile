import { Router } from 'express';
import * as productCtrl from '../../controllers/productController.js';
import * as catalogCtrl from '../../controllers/catalogController.js';
import * as orderCtrl from '../../controllers/orderController.js';
import * as userCtrl from '../../controllers/userController.js';
import * as couponCtrl from '../../controllers/couponController.js';
import * as reviewCtrl from '../../controllers/reviewController.js';
import * as adminCtrl from '../../controllers/adminController.js';
import { authenticate } from '../../middleware/auth.js';
import { requirePermission, requireRole, requireStaff } from '../../middleware/rbac.js';
import { audit } from '../../middleware/audit.js';
import { validate, objectIdParam } from '../../middleware/validate.js';
import { ORDER_STATUSES } from '../../domain/orderStateMachine.js';
import { ROLES } from '../../models/User.js';

const router = Router();
router.use(authenticate, requireStaff);

// ---- Dashboard & analytics ----
router.get('/dashboard', requirePermission('analytics:read'), adminCtrl.dashboard);
router.get('/analytics/sales', requirePermission('analytics:read'), adminCtrl.salesSeries);
router.get('/analytics/top-categories', requirePermission('analytics:read'), adminCtrl.topCategories);
router.get('/analytics/customer-growth', requirePermission('analytics:read'), adminCtrl.customerGrowth);

// ---- Products ----
router.get('/products', requirePermission('products:read'), productCtrl.adminList);
router.post('/products', requirePermission('products:write'), validate({
  body: {
    name: { required: true, type: 'string', minLength: 2, maxLength: 200 },
    sku: { required: true, type: 'string', minLength: 2, maxLength: 60 },
    brand: { required: true, type: 'string', objectId: true },
    category: { required: true, type: 'string', objectId: true },
    description: { required: true, type: 'string', minLength: 10, maxLength: 10000 },
    price: { required: true, type: 'number', min: 0 },
    stock: { type: 'number', min: 0 },
  },
}), audit('product.create', 'Product'), productCtrl.adminCreate);
router.patch('/products/:id', requirePermission('products:write'), objectIdParam(),
  audit('product.update', 'Product'), productCtrl.adminUpdate);
router.delete('/products/:id', requirePermission('products:write'), objectIdParam(),
  audit('product.delete', 'Product'), productCtrl.adminDelete);

// ---- Categories / Brands / Banners ----
router.get('/categories', requirePermission('categories:read'), catalogCtrl.listCategories);
router.post('/categories', requirePermission('categories:write'), audit('category.create', 'Category'), catalogCtrl.createCategory);
router.patch('/categories/:id', requirePermission('categories:write'), objectIdParam(), audit('category.update', 'Category'), catalogCtrl.updateCategory);
router.delete('/categories/:id', requirePermission('categories:write'), objectIdParam(), audit('category.delete', 'Category'), catalogCtrl.deleteCategory);

router.get('/brands', requirePermission('brands:read'), catalogCtrl.listBrands);
router.post('/brands', requirePermission('brands:write'), audit('brand.create', 'Brand'), catalogCtrl.createBrand);
router.patch('/brands/:id', requirePermission('brands:write'), objectIdParam(), audit('brand.update', 'Brand'), catalogCtrl.updateBrand);
router.delete('/brands/:id', requirePermission('brands:write'), objectIdParam(), audit('brand.delete', 'Brand'), catalogCtrl.deleteBrand);

router.get('/banners', requirePermission('banners:read'), catalogCtrl.adminListBanners);
router.post('/banners', requirePermission('banners:write'), audit('banner.create', 'Banner'), catalogCtrl.createBanner);
router.patch('/banners/:id', requirePermission('banners:write'), objectIdParam(), audit('banner.update', 'Banner'), catalogCtrl.updateBanner);
router.delete('/banners/:id', requirePermission('banners:write'), objectIdParam(), audit('banner.delete', 'Banner'), catalogCtrl.deleteBanner);

// ---- Orders ----
router.get('/orders', requirePermission('orders:read'), orderCtrl.adminList);
router.get('/orders/:id', requirePermission('orders:read'), objectIdParam(), orderCtrl.adminGet);
router.patch('/orders/:id', requirePermission('orders:write'), objectIdParam(), validate({
  body: {
    status: { type: 'string', enum: ORDER_STATUSES },
    note: { type: 'string', maxLength: 500 },
    trackingNumber: { type: 'string', maxLength: 100 },
    carrier: { type: 'string', maxLength: 100 },
  },
}), audit('order.update', 'Order'), orderCtrl.adminUpdateStatus);

// ---- Customers ----
router.get('/users', requirePermission('customers:read'), userCtrl.adminListUsers);
router.get('/users/:id', requirePermission('customers:read'), objectIdParam(), userCtrl.adminGetUser);
router.patch('/users/:id/status', requireRole('admin', 'manager'), objectIdParam(), validate({
  body: { isActive: { required: true, type: 'boolean' } },
}), audit('user.status', 'User'), userCtrl.adminSetUserStatus);
router.patch('/users/:id/role', requireRole('admin'), objectIdParam(), validate({
  body: { role: { required: true, type: 'string', enum: [...ROLES] } },
}), audit('user.role', 'User'), userCtrl.adminSetUserRole);

// ---- Coupons ----
router.get('/coupons', requirePermission('coupons:read'), couponCtrl.adminList);
router.post('/coupons', requirePermission('coupons:write'), validate({
  body: {
    code: { required: true, type: 'string', minLength: 2, maxLength: 40 },
    type: { required: true, type: 'string', enum: ['percentage', 'fixed'] },
    value: { required: true, type: 'number', min: 0 },
    minOrderAmount: { type: 'number', min: 0 },
    maxDiscount: { type: 'number', min: 0 },
    usageLimit: { type: 'number', min: 1 },
    perUserLimit: { type: 'number', min: 1 },
  },
}), audit('coupon.create', 'Coupon'), couponCtrl.adminCreate);
router.patch('/coupons/:id', requirePermission('coupons:write'), objectIdParam(), audit('coupon.update', 'Coupon'), couponCtrl.adminUpdate);
router.delete('/coupons/:id', requirePermission('coupons:write'), objectIdParam(), audit('coupon.delete', 'Coupon'), couponCtrl.adminDelete);

// ---- Reviews moderation ----
router.get('/reviews', requirePermission('reviews:read'), reviewCtrl.adminList);
router.patch('/reviews/:id/moderate', requirePermission('reviews:moderate'), objectIdParam(), validate({
  body: { status: { required: true, type: 'string', enum: ['approved', 'rejected'] }, note: { type: 'string', maxLength: 500 } },
}), audit('review.moderate', 'Review'), reviewCtrl.adminModerate);

// ---- Inventory ----
router.get('/inventory/low-stock', requirePermission('inventory:read'), adminCtrl.lowStock);
router.get('/inventory/history', requirePermission('inventory:read'), adminCtrl.stockHistory);
router.post('/inventory/adjust', requirePermission('inventory:write'), validate({
  body: {
    productId: { required: true, type: 'string', objectId: true },
    variantSku: { type: 'string', maxLength: 60 },
    delta: { required: true, type: 'number', min: -100000, max: 100000 },
    note: { type: 'string', maxLength: 500 },
  },
}), audit('inventory.adjust', 'Product'), adminCtrl.adjustStock);

// ---- Audit trail ----
router.get('/audit-logs', requireRole('admin'), adminCtrl.auditLogs);

export default router;
