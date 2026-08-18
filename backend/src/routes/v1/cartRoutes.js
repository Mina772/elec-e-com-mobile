import { Router } from 'express';
import * as ctrl from '../../controllers/cartController.js';
import { authenticate } from '../../middleware/auth.js';
import { validate, objectIdParam } from '../../middleware/validate.js';

const router = Router();
router.use(authenticate);

router.get('/', ctrl.getCart);
router.post('/items', validate({
  body: {
    productId: { required: true, type: 'string', objectId: true },
    variantSku: { type: 'string', maxLength: 60 },
    quantity: { type: 'number', min: 1, max: 99 },
  },
}), ctrl.addItem);
router.patch('/items', validate({
  body: {
    productId: { required: true, type: 'string', objectId: true },
    variantSku: { type: 'string', maxLength: 60 },
    quantity: { required: true, type: 'number', min: 0, max: 99 },
  },
}), ctrl.updateItem);
router.delete('/items/:productId', objectIdParam('productId'), ctrl.removeItem);
router.delete('/', ctrl.clear);
router.post('/coupon', validate({
  body: { code: { required: true, type: 'string', minLength: 2, maxLength: 40 } },
}), ctrl.applyCoupon);
router.delete('/coupon', ctrl.removeCoupon);

export default router;
