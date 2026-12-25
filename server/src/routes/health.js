import { Router } from 'express';
import { SERVICE_BUILD, SERVICE_NAME, SERVICE_VERSION } from '../config.js';
import { createOptionalAuth } from '../middleware/auth.js';

export function createHealthRouter({ config, store, repos }) {
  const router = Router();
  const optionalAuth = createOptionalAuth(repos);

  router.get('/health', (_req, res) => {
    res.status(200).json({
      status: 'ok',
      service: SERVICE_NAME,
      version: SERVICE_VERSION,
      build: SERVICE_BUILD,
      uptimeSeconds: Math.floor(process.uptime()),
      timestamp: new Date().toISOString(),
      ice: {
        stunServers: config.stunServers.length,
        turnConfigured: config.turnConfigured,
      },
      counts: store.getStats(),
    });
  });

  router.get('/config', optionalAuth, (req, res) => {
    // Only expose TURN credentials to authenticated sessions; public callers receive free STUN servers only
    const iceServers = req.auth ? config.getIceServers() : config.getPublicIceServers();
    res.status(200).json({
      service: SERVICE_NAME,
      version: SERVICE_VERSION,
      build: SERVICE_BUILD,
      iceServers,
      features: {
        demoOauthEnabled: config.enableDemoOauth,
        phoneSignupEnabled: config.enablePhoneSignup,
      },
    });
  });

  return router;
}
