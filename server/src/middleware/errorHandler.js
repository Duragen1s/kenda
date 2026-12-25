import { AppError, formatErrorBody } from '../lib/errors.js';

export function notFoundHandler(req, res) {
  res
    .status(404)
    .json(formatErrorBody('NOT_FOUND', `route not found: ${req.method} ${req.path}`));
}

export function createErrorHandler({ isProd = false } = {}) {
  return function errorHandler(err, _req, res, _next) {
    if (err instanceof AppError) {
      return res.status(err.status).json(formatErrorBody(err.code, err.message, err.details));
    }

    // Body-parser malformed JSON
    if (err && err.type === 'entity.parse.failed') {
      return res.status(400).json(formatErrorBody('INVALID_JSON', 'invalid json payload'));
    }

    // Payload too large
    if (err && err.type === 'entity.too.large') {
      return res
        .status(413)
        .json(formatErrorBody('PAYLOAD_TOO_LARGE', 'request payload exceeds size limit'));
    }

    // CORS rejected
    if (err && err.message === 'CORS_ORIGIN_DENIED') {
      return res.status(403).json(formatErrorBody('CORS_DENIED', 'origin is not allowed'));
    }

    if (!isProd) {
      console.error('[kenda-error]', err?.message ?? err);
    }

    // Never leak stack traces or internal details to clients
    return res
      .status(500)
      .json(formatErrorBody('INTERNAL_ERROR', 'something went wrong on the server'));
  };
}
