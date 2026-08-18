import { verifyAccessToken } from '../utils/tokens.js';
import { User } from '../models/index.js';
import ApiError from '../utils/ApiError.js';
import asyncHandler from '../utils/asyncHandler.js';

/** Requires a valid Bearer access token; loads the user onto req.user. */
export const authenticate = asyncHandler(async (req, _res, next) => {
  const header = req.headers.authorization || '';
  const token = header.startsWith('Bearer ') ? header.slice(7) : null;
  if (!token) throw ApiError.unauthorized('Access token is missing');

  let payload;
  try {
    payload = verifyAccessToken(token);
  } catch (err) {
    if (err.name === 'TokenExpiredError') {
      throw new ApiError(401, 'Access token expired', { code: 'TOKEN_EXPIRED' });
    }
    throw ApiError.unauthorized('Invalid access token');
  }

  const user = await User.findById(payload.sub).select('+tokenVersion');
  if (!user || user.deletedAt) throw ApiError.unauthorized('Account no longer exists');
  if (!user.isActive) throw ApiError.forbidden('Account is deactivated');
  if ((user.tokenVersion || 0) !== (payload.tv || 0)) {
    throw ApiError.unauthorized('Session has been revoked');
  }

  req.user = user;
  next();
});

/** Optional authentication: attaches user if a valid token is present. */
export const optionalAuth = asyncHandler(async (req, _res, next) => {
  const header = req.headers.authorization || '';
  if (!header.startsWith('Bearer ')) return next();
  try {
    const payload = verifyAccessToken(header.slice(7));
    const user = await User.findById(payload.sub);
    if (user && user.isActive && !user.deletedAt) req.user = user;
  } catch {
    /* anonymous access allowed */
  }
  return next();
});

export default authenticate;
