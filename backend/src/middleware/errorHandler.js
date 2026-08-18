import mongoose from 'mongoose';
import ApiError from '../utils/ApiError.js';
import logger, { redact } from '../config/logger.js';
import { env } from '../config/env.js';

export const notFoundHandler = (req, _res, next) => {
  next(ApiError.notFound(`Route not found: ${req.method} ${req.originalUrl}`));
};

/** Central error handler — never leaks stack traces or internals in production. */
// eslint-disable-next-line no-unused-vars
export const errorHandler = (err, req, res, _next) => {
  let error = err;

  if (error instanceof mongoose.Error.ValidationError) {
    const details = Object.values(error.errors).map((e) => ({ field: e.path, message: e.message }));
    error = ApiError.validation('Validation failed', details);
  } else if (error instanceof mongoose.Error.CastError) {
    error = ApiError.badRequest(`Invalid value for ${error.path}`);
  } else if (error.code === 11000) {
    const fields = Object.keys(error.keyValue || {}).join(', ');
    error = ApiError.conflict(`Duplicate value for: ${fields}`);
  } else if (!(error instanceof ApiError)) {
    error = new ApiError(error.statusCode || 500, error.statusCode ? error.message : 'Something went wrong', {
      isOperational: false,
    });
  }

  if (!error.isOperational || error.statusCode >= 500) {
    logger.error('Unhandled error', {
      message: err.message,
      stack: err.stack,
      path: req.originalUrl,
      method: req.method,
      body: redact(req.body),
    });
  }

  const body = {
    success: false,
    error: {
      code: error.code,
      message: error.statusCode >= 500 && env.isProduction ? 'Something went wrong' : error.message,
    },
    message: error.statusCode >= 500 && env.isProduction ? 'Something went wrong' : error.message,
  };
  if (error.details) body.error.details = error.details;
  if (!env.isProduction && !error.isOperational) body.error.stack = err.stack;

  res.status(error.statusCode).json(body);
};

export default errorHandler;
