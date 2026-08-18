import { Router } from 'express';
import * as ctrl from '../../controllers/wishlistController.js';
import { authenticate } from '../../middleware/auth.js';
import { validate, objectIdParam } from '../../middleware/validate.js';

const router = Router();
router.use(authenticate);

router.get('/', ctrl.getWishlist);
router.post('/', validate({
  body: { productId: { required: true, type: 'string', objectId: true } },
}), ctrl.addProduct);
router.delete('/:productId', objectIdParam('productId'), ctrl.removeProduct);
router.post('/:productId/move-to-cart', objectIdParam('productId'), ctrl.moveToCart);

export default router;
