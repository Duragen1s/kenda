import { Router } from 'express';
import { badRequest } from '../lib/errors.js';
import { FEEDBACK_TOPICS, ensureObject } from '../lib/validation.js';
import { createRequireAuth } from '../middleware/auth.js';
import { createUserRateLimiter } from '../middleware/rateLimit.js';

function sanitizeDiagnostics(raw, user) {
  if (!raw || typeof raw !== 'object' || Array.isArray(raw)) {
    return { displayName: user.displayName };
  }
  const result = {
    displayName: user.displayName,
  };
  if (typeof raw.appVersion === 'string') result.appVersion = raw.appVersion.trim().slice(0, 32);
  if (typeof raw.buildNumber === 'number' && Number.isFinite(raw.buildNumber)) {
    result.buildNumber = Math.trunc(raw.buildNumber);
  } else if (typeof raw.buildNumber === 'string') {
    result.buildNumber = raw.buildNumber.trim().slice(0, 20);
  }
  if (typeof raw.platform === 'string') result.platform = raw.platform.trim().slice(0, 32);
  if (typeof raw.osVersion === 'string') result.osVersion = raw.osVersion.trim().slice(0, 64);
  return result;
}

export function createFeedbackRouter({ repos, limiters = {} }) {
  const router = Router();
  const requireAuth = createRequireAuth(repos);
  const feedbackUserLimiter =
    limiters.feedbackUser ?? createUserRateLimiter({ windowMs: 60_000, max: 10, code: 'RATE_LIMITED' });

  router.post('/', requireAuth, feedbackUserLimiter, (req, res) => {
    const obj = ensureObject(req.body);
    const topic = typeof obj.topic === 'string' ? obj.topic.trim().toLowerCase() : '';

    if (!FEEDBACK_TOPICS.includes(topic)) {
      throw badRequest(
        'VALIDATION_ERROR',
        `topic must be one of: ${FEEDBACK_TOPICS.join(', ')}`,
        { field: 'topic' },
      );
    }

    if (typeof obj.message !== 'string') {
      throw badRequest('VALIDATION_ERROR', 'message must be a string', { field: 'message' });
    }
    const message = obj.message.trim();
    if (message.length < 1 || message.length > 500) {
      throw badRequest('VALIDATION_ERROR', 'message must be 1 to 500 characters', {
        field: 'message',
      });
    }

    const includeDiagnostics = Boolean(obj.includeDiagnostics);
    const diagnostics = includeDiagnostics
      ? sanitizeDiagnostics(obj.diagnostics, req.auth.user)
      : null;

    const record = repos.feedback.create({
      userId: req.auth.user.id,
      topic,
      message,
      includeDiagnostics,
      diagnostics,
    });

    res.status(201).json({
      received: true,
      feedbackId: record.id,
      message: 'thanks! feedback sent',
    });
  });

  return router;
}
