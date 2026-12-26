import cors from 'cors';
import express from 'express';
import helmet from 'helmet';
import { loadConfig } from './config.js';
import { createRepositories } from './db/repositories.js';
import { seedDemoData } from './db/seed.js';
import { JsonStore } from './db/store.js';
import { createErrorHandler, notFoundHandler } from './middleware/errorHandler.js';
import {
  createIpRateLimiter,
  createOtpRateLimiter,
  createUserRateLimiter,
} from './middleware/rateLimit.js';
import { createActivityRouter } from './routes/activity.js';
import { createAuthRouter } from './routes/auth.js';
import { createFeedbackRouter } from './routes/feedback.js';
import { createFriendsRouter, createRequestsRouter } from './routes/friends.js';
import { createHealthRouter } from './routes/health.js';
import {
  createBlocksRouter,
  createMutesRouter,
  createReportsRouter,
} from './routes/safety.js';
import { createUsersRouter } from './routes/users.js';
import { createNoopSignalingController } from './signaling/index.js';

function buildCorsOptions(config) {
  const isWildcard = config.corsOrigins.includes('*');
  if (isWildcard) {
    // Never combine wildcard origin with credentials
    return {
      origin: config.isProd ? false : '*',
      credentials: false,
    };
  }
  const allowed = new Set(config.corsOrigins);
  return {
    origin(origin, callback) {
      if (!origin || allowed.has(origin)) {
        return callback(null, true);
      }
      return callback(new Error('CORS_ORIGIN_DENIED'));
    },
    credentials: true,
  };
}

/**
 * Factory creating a configured Express application for KENDA.
 * Supports isolated temp data files and custom env/config overrides for testing.
 */
export function createApp(options = {}) {
  const env = options.env ?? process.env;
  const config = options.config ?? loadConfig(env, options);
  const store = options.store ?? new JsonStore(config.dataFile);
  const repos = options.repos ?? createRepositories(store);

  if (config.seedDemoData && store.isEmpty()) {
    seedDemoData(store, repos, { onlyIfEmpty: true });
  }
  repos.prune();

  let activeSignaling = options.signaling ?? createNoopSignalingController(repos);
  const signalingProxy = {
    emitToUser: (...args) => activeSignaling.emitToUser(...args),
    emitToFriends: (...args) => activeSignaling.emitToFriends(...args),
    getLivePresence: (...args) => activeSignaling.getLivePresence(...args),
    setLivePresence: (...args) => activeSignaling.setLivePresence(...args),
    disconnectSession: (...args) => activeSignaling.disconnectSession(...args),
    disconnectUser: (...args) => activeSignaling.disconnectUser(...args),
  };

  const rateLimitEnabled = options.rateLimitEnabled ?? true;
  const otpRateLimiter =
    options.otpRateLimiter ??
    createOtpRateLimiter({
      cooldownMs: options.otpCooldownMs ?? 30_000,
      windowMs: options.otpWindowMs ?? 15 * 60_000,
      maxPerWindow: options.otpMaxPerWindow ?? 5,
      enabled: rateLimitEnabled,
    });

  const limiters = {
    authIp:
      options.authIpLimiter ??
      createIpRateLimiter({
        windowMs: 15 * 60_000,
        max: options.authIpMax ?? 30,
        code: 'RATE_LIMITED',
        enabled: rateLimitEnabled,
      }),
    lookupIp:
      options.lookupIpLimiter ??
      createIpRateLimiter({
        windowMs: 60_000,
        max: options.lookupIpMax ?? 20,
        code: 'RATE_LIMITED',
        enabled: rateLimitEnabled,
      }),
    lookupUser:
      options.lookupUserLimiter ??
      createUserRateLimiter({
        windowMs: 60_000,
        max: options.lookupUserMax ?? 20,
        code: 'RATE_LIMITED',
        enabled: rateLimitEnabled,
      }),
    requestUser:
      options.requestUserLimiter ??
      createUserRateLimiter({
        windowMs: 60_000,
        max: options.requestUserMax ?? 20,
        code: 'RATE_LIMITED',
        enabled: rateLimitEnabled,
      }),
    reportUser:
      options.reportUserLimiter ??
      createUserRateLimiter({
        windowMs: 60_000,
        max: options.reportUserMax ?? 10,
        code: 'RATE_LIMITED',
        enabled: rateLimitEnabled,
      }),
    feedbackUser:
      options.feedbackUserLimiter ??
      createUserRateLimiter({
        windowMs: 60_000,
        max: options.feedbackUserMax ?? 10,
        code: 'RATE_LIMITED',
        enabled: rateLimitEnabled,
      }),
  };

  const app = express();
  app.disable('x-powered-by');
  app.use(
    helmet({
      crossOriginResourcePolicy: { policy: 'cross-origin' },
    }),
  );
  app.use(cors(buildCorsOptions(config)));
  app.use(express.json({ limit: '100kb' }));

  const api = express.Router();
  api.use('/', createHealthRouter({ config, store, repos }));
  api.use('/auth', createAuthRouter({ config, repos, otpRateLimiter, signaling: signalingProxy, limiters }));
  api.use('/users', createUsersRouter({ repos, signaling: signalingProxy, limiters }));
  api.use('/friends', createFriendsRouter({ repos, signaling: signalingProxy, limiters }));
  api.use('/requests', createRequestsRouter({ repos, signaling: signalingProxy, limiters }));
  api.use('/mutes', createMutesRouter({ repos, signaling: signalingProxy }));
  api.use('/blocks', createBlocksRouter({ repos, signaling: signalingProxy }));
  api.use('/reports', createReportsRouter({ repos, limiters }));
  api.use('/feedback', createFeedbackRouter({ repos, limiters }));
  api.use('/activity', createActivityRouter({ repos }));

  app.use('/api', api);
  app.use(notFoundHandler);
  app.use(createErrorHandler({ isProd: config.isProd }));

  return {
    app,
    config,
    store,
    repos,
    otpRateLimiter,
    attachSignaling(signalingController) {
      activeSignaling = signalingController;
    },
  };
}
