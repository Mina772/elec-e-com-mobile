import { Router } from 'express';
import * as ctrl from '../../controllers/orderController.js';
import { authenticate } from '../../middleware/auth.js';
import { validate, objectIdParam } from '../../middleware/validate.js';

const router = Router();

router.get('/shipping-methods', ctrl.shippingMethods);

router.use(authenticate);

router.post('/', validate({
  body: {
    shippingAddress: { required: true, type: 'object' },
    billingAddress: { type: 'object' },
    shippingMethod: { type: 'string', enum: ['standard', 'express', 'pickup'] },
    paymentMethod: { required: true, type: 'string', enum: ['paymob', 'cod'] },
    notes: { type: 'string', maxLength: 1000 },
  },
}), ctrl.createOrder);

router.get('/', ctrl.listMyOrders);
router.get('/:id', objectIdParam(), ctrl.getMyOrder);
router.post('/:id/cancel', objectIdParam(), ctrl.cancelMyOrder);
router.post('/:id/reorder', objectIdParam(), ctrl.reorder);

export default router;
