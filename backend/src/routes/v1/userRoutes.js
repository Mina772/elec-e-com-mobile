import { Router } from 'express';
import * as ctrl from '../../controllers/userController.js';
import { authenticate } from '../../middleware/auth.js';
import { validate, objectIdParam } from '../../middleware/validate.js';

const router = Router();
router.use(authenticate);

router.patch('/me', validate({
  body: {
    name: { type: 'string', minLength: 2, maxLength: 100 },
    phone: { type: 'string', maxLength: 20 },
    avatar: { type: 'string', maxLength: 500 },
    preferences: { type: 'object' },
  },
}), ctrl.updateProfile);

const addressBody = {
  label: { type: 'string', maxLength: 40 },
  fullName: { type: 'string', minLength: 2, maxLength: 100 },
  phone: { type: 'string', maxLength: 20 },
  street: { type: 'string', maxLength: 200 },
  building: { type: 'string', maxLength: 50 },
  apartment: { type: 'string', maxLength: 50 },
  city: { type: 'string', maxLength: 80 },
  state: { type: 'string', maxLength: 80 },
  postalCode: { type: 'string', maxLength: 20 },
  country: { type: 'string', maxLength: 80 },
  isDefault: { type: 'boolean' },
};

router.get('/me/addresses', ctrl.listAddresses);
router.post('/me/addresses', validate({
  body: {
    ...addressBody,
    fullName: { ...addressBody.fullName, required: true },
    phone: { ...addressBody.phone, required: true },
    street: { ...addressBody.street, required: true },
    city: { ...addressBody.city, required: true },
  },
}), ctrl.addAddress);
router.patch('/me/addresses/:addressId', objectIdParam('addressId'), validate({ body: addressBody }), ctrl.updateAddress);
router.delete('/me/addresses/:addressId', objectIdParam('addressId'), ctrl.deleteAddress);

export default router;
