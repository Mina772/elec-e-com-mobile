import { Router } from 'express';
import * as ctrl from '../../controllers/catalogController.js';
import { optionalAuth } from '../../middleware/auth.js';

const router = Router();

router.get('/categories', optionalAuth, ctrl.listCategories);
router.get('/brands', optionalAuth, ctrl.listBrands);
router.get('/banners', ctrl.listBanners);

export default router;
