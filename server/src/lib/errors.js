export class AppError extends Error {
  constructor(status, code, message, details = undefined) {
    super(message);
    this.name = 'AppError';
    this.status = status;
    this.code = code;
    this.details = details;
  }
}

export function formatErrorBody(code, message, details = undefined) {
  const body = {
    error: {
      code,
      message,
    },
  };
  if (details !== undefined && details !== null && Object.keys(details).length > 0) {
    body.error.details = details;
  }
  return body;
}

export function badRequest(code, message, details) {
  return new AppError(400, code, message, details);
}

export function unauthorized(code = 'UNAUTHORIZED', message = 'authentication required') {
  return new AppError(401, code, message);
}

export function forbidden(code = 'FORBIDDEN', message = 'you do not have permission to do that') {
  return new AppError(403, code, message);
}

export function notFound(code = 'NOT_FOUND', message = 'resource not found') {
  return new AppError(404, code, message);
}

export function conflict(code, message) {
  return new AppError(409, code, message);
}

export function gone(code, message) {
  return new AppError(410, code, message);
}

export function tooManyRequests(code, message, details) {
  return new AppError(429, code, message, details);
}
