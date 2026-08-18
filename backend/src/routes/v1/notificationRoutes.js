import { Router } from 'express';
import * as ctrl from '../../controllers/notificationController.js';
import { authenticate } from '../../middleware/auth.js';
import { objectIdParam } from '../../middleware/validate.js';

const router = Router();
router.use(authenticate);

router.get('/', ctrl.list);
router.post('/read-all', ctrl.markAllRead);
router.post('/:id/read', objectIdParam(), ctrl.markRead);

export default router;
