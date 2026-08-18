import { Router } from 'express';
import * as ctrl from '../../controllers/authController.js';
import { authenticate } from '../../middleware/auth.js';
import { validate } from '../../middleware/validate.js';
import { authLimiter } from '../../middleware/security.js';

const router = Router();

const password = { required: true, type: 'string', minLength: 8, maxLength: 128 };

router.post('/register', authLimiter, validate({
  body: {
    name: { required: true, type: 'string', minLength: 2, maxLength: 100 },
    email: { required: true, type: 'string', email: true },
    phone: { type: 'string', maxLength: 20 },
    password,
  },
}), ctrl.register);

router.post('/login', authLimiter, validate({
  body: { email: { required: true, type: 'string', email: true }, password: { required: true, type: 'string' } },
}), ctrl.login);

router.post('/refresh', validate({ body: { refreshToken: { required: true, type: 'string' } } }), ctrl.refresh);
router.post('/logout', validate({ body: { refreshToken: { required: true, type: 'string' } } }), ctrl.logout);

router.post('/forgot-password', authLimiter, validate({
  body: { email: { required: true, type: 'string', email: true } },
}), ctrl.forgotPassword);

router.post('/reset-password', authLimiter, validate({
  body: { token: { required: true, type: 'string' }, password },
}), ctrl.resetPassword);

router.post('/verify-email', validate({ body: { token: { required: true, type: 'string' } } }), ctrl.verifyEmail);

router.get('/me', authenticate, ctrl.me);

router.post('/change-password', authenticate, validate({
  body: { currentPassword: { required: true, type: 'string' }, newPassword: password },
}), ctrl.changePassword);

router.delete('/account', authenticate, validate({
  body: { password: { required: true, type: 'string' } },
}), ctrl.deleteAccount);

export default router;
