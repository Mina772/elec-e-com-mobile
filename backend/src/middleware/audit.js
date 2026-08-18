import { AuditLog } from '../models/index.js';
import logger from '../config/logger.js';

/**
 * Fire-and-forget audit trail for sensitive admin operations.
 * Usage: router.post('/', authenticate, requirePermission('products:write'), audit('product.create', 'Product'), handler)
 * The handler can set res.locals.auditResourceId / res.locals.auditMeta.
 */
export const audit = (action, resourceType) => (req, res, next) => {
  res.on('finish', () => {
    if (res.statusCode >= 400 || !req.user) return;
    AuditLog.create({
      actor: req.user._id,
      actorRole: req.user.role,
      action,
      resourceType,
      resourceId: res.locals.auditResourceId || req.params.id || null,
      metadata: res.locals.auditMeta || {},
      ip: req.ip,
    }).catch((err) => logger.warn(`Audit log write failed: ${err.message}`));
  });
  next();
};

export default audit;
