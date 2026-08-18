import { Router } from 'express';
import * as ctrl from '../../controllers/productController.js';

const router = Router();

router.get('/', ctrl.list);
router.get('/suggestions', ctrl.suggestions);
router.get('/:idOrSlug', ctrl.get);
router.get('/:idOrSlug/reviews', ctrl.reviews);

export default router;
