export class ApiError extends Error {
  /**
   * @param {number} statusCode HTTP status code
   * @param {string} message Human readable message (safe for clients)
   * @param {object} [options]
   * @param {string} [options.code] Machine readable error code
   * @param {Array|object} [options.details] Validation details
   * @param {boolean} [options.isOperational] Expected/handled error
   */
  constructor(statusCode, message, { code, details, isOperational = true } = {}) {
    super(message);
    this.statusCode = statusCode;
    this.code = code || ApiError.defaultCode(statusCode);
    this.details = details;
    this.isOperational = isOperational;
    Error.captureStackTrace(this, this.constructor);
  }

  static defaultCode(status) {
    const map = {
      400: 'BAD_REQUEST',
      401: 'UNAUTHORIZED',
      403: 'FORBIDDEN',
      404: 'NOT_FOUND',
      409: 'CONFLICT',
      422: 'VALIDATION_ERROR',
      429: 'TOO_MANY_REQUESTS',
      500: 'INTERNAL_ERROR',
      502: 'UPSTREAM_ERROR',
    };
    return map[status] || 'ERROR';
  }

  static badRequest(message, details) { return new ApiError(400, message, { details }); }
  static unauthorized(message = 'Authentication required') { return new ApiError(401, message); }
  static forbidden(message = 'You do not have permission to perform this action') { return new ApiError(403, message); }
  static notFound(message = 'Resource not found') { return new ApiError(404, message); }
  static conflict(message, details) { return new ApiError(409, message, { details }); }
  static validation(message, details) { return new ApiError(422, message, { details }); }
  static internal(message = 'Something went wrong') { return new ApiError(500, message, { isOperational: false }); }
  static upstream(message = 'External service error') { return new ApiError(502, message); }
}

export default ApiError;
