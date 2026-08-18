import { Router } from 'express';
import * as ctrl from '../../controllers/reviewController.js';
import { authenticate } from '../../middleware/auth.js';
import { validate, objectIdParam } from '../../middleware/validate.js';

const router = Router();
router.use(authenticate);

router.post('/', validate({
  body: {
    productId: { required: true, type: 'string', objectId: true },
    rating: { required: true, type: 'number', min: 1, max: 5 },
    title: { type: 'string', maxLength: 150 },
    comment: { type: 'string', maxLength: 3000 },
    images: { type: 'array', items: { type: 'string', maxLength: 500 } },
  },
}), ctrl.create);

router.post('/:id/helpful', objectIdParam(), ctrl.voteHelpful);
router.delete('/:id', objectIdParam(), ctrl.remove);

export default router;
