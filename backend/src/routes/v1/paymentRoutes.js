import { Router } from 'express';
import * as ctrl from '../../controllers/paymentController.js';
import { authenticate } from '../../middleware/auth.js';
import { objectIdParam } from '../../middleware/validate.js';

const router = Router();

// Server-to-server webhook — authenticated by HMAC, not JWT.
router.post('/paymob/webhook', ctrl.paymobWebhook);

router.use(authenticate);
router.post('/orders/:orderId/initiate', objectIdParam('orderId'), ctrl.initiate);
router.get('/orders/:orderId/status', objectIdParam('orderId'), ctrl.status);
router.get('/history', ctrl.myPayments);

export default router;
