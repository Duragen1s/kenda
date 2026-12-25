import http from 'node:http';
import path from 'node:path';
import { pathToFileURL } from 'node:url';
import dotenv from 'dotenv';
import { createApp } from './app.js';
import { loadConfig } from './config.js';
import { createSignalingServer } from './signaling/index.js';

/**
 * Creates a full HTTP + Socket.IO KENDA server instance without immediately listening.
 */
export function createServer(options = {}) {
  const env = options.env ?? process.env;
  const config = options.config ?? loadConfig(env, options);
  const { app, store, repos, otpRateLimiter, attachSignaling } = createApp({
    ...options,
    env,
    config,
  });

  const httpServer = http.createServer(app);
  const signaling = createSignalingServer({ httpServer, config, repos });
  attachSignaling(signaling);

  const pruneIntervalMs = options.pruneIntervalMs ?? 30 * 60_000;
  const pruneTimer = setInterval(() => {
    try {
      repos.prune();
    } catch {
      // ignore background prune errors to keep server alive
    }
  }, pruneIntervalMs);
  if (typeof pruneTimer.unref === 'function') {
    pruneTimer.unref();
  }

  return {
    app,
    server: httpServer,
    io: signaling.io,
    signaling,
    config,
    store,
    repos,
    otpRateLimiter,
    listen(port = config.port, host = config.host) {
      return new Promise((resolve, reject) => {
        const onError = (err) => {
          httpServer.off('listening', onListening);
          reject(err);
        };
        const onListening = () => {
          httpServer.off('error', onError);
          const addr = httpServer.address();
          resolve({
            port: typeof addr === 'object' && addr ? addr.port : port,
            host,
            address: addr,
          });
        };
        httpServer.once('error', onError);
        httpServer.once('listening', onListening);
        httpServer.listen(port, host);
      });
    },
    async close() {
      clearInterval(pruneTimer);
      await signaling.close();
      if (httpServer.listening) {
        await new Promise((resolve) => httpServer.close(() => resolve()));
      }
    },
  };
}

const isMain =
  process.argv[1] && pathToFileURL(path.resolve(process.argv[1])).href === import.meta.url;

if (isMain) {
  dotenv.config();
  const instance = createServer();
  instance
    .listen()
    .then(({ host, port }) => {
      console.log(
        `[kenda-server] listening on http://${host}:${port} (env=${instance.config.nodeEnv}, seed=${instance.config.seedDemoData})`,
      );
    })
    .catch((err) => {
      console.error('[kenda-server] failed to start:', err?.message ?? err);
      process.exit(1);
    });

  const shutdown = (signal) => {
    console.log(`[kenda-server] received ${signal}, shutting down...`);
    instance
      .close()
      .then(() => process.exit(0))
      .catch(() => process.exit(1));
  };

  process.on('SIGINT', () => shutdown('SIGINT'));
  process.on('SIGTERM', () => shutdown('SIGTERM'));
}
