import { Router } from 'express';
import { badRequest } from '../lib/errors.js';
import { createRequireAuth } from '../middleware/auth.js';

const ALLOWED_FILTERS = new Set(['all', 'missed', 'calls']);

export function createActivityRouter({ repos }) {
  const router = Router();
  const requireAuth = createRequireAuth(repos);

  router.get('/', requireAuth, (req, res) => {
    const rawFilter = req.query.filter === undefined ? 'all' : String(req.query.filter).trim().toLowerCase();
    if (!ALLOWED_FILTERS.has(rawFilter)) {
      throw badRequest('VALIDATION_ERROR', 'filter must be all, missed, or calls', {
        field: 'filter',
      });
    }

    let limit = 50;
    if (req.query.limit !== undefined && String(req.query.limit).trim() !== '') {
      const parsed = Number(req.query.limit);
      if (!Number.isInteger(parsed) || parsed < 1) {
        throw badRequest('VALIDATION_ERROR', 'limit must be a positive integer', {
          field: 'limit',
        });
      }
      limit = Math.min(200, parsed);
    }

    const events = repos.activity.listForUser(req.auth.user.id, {
      filter: rawFilter,
      limit,
    });

    res.status(200).json({ events });
  });

  return router;
}
