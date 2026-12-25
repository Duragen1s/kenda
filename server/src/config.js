import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const SERVER_ROOT = path.resolve(__dirname, '..');

export const SERVICE_NAME = 'kenda-server';
export const SERVICE_VERSION = '1.1.10';
export const SERVICE_BUILD = 596;

export const DEFAULT_STUN_SERVERS = Object.freeze([
  Object.freeze({ urls: 'stun:stun.l.google.com:19302' }),
  Object.freeze({ urls: 'stun:stun1.l.google.com:19302' }),
]);

function parseBool(value, defaultValue) {
  if (value === undefined || value === null || value === '') return defaultValue;
  const normalized = String(value).trim().toLowerCase();
  if (normalized === 'true' || normalized === '1' || normalized === 'yes') return true;
  if (normalized === 'false' || normalized === '0' || normalized === 'no') return false;
  return defaultValue;
}

function parseExplicitTrue(value) {
  return value !== undefined && value !== null && String(value).trim().toLowerCase() === 'true';
}

function parsePort(value, fallback = 4000) {
  if (value === undefined || value === null || value === '') return fallback;
  const parsed = Number(value);
  if (!Number.isInteger(parsed) || parsed < 0 || parsed > 65535) return fallback;
  return parsed;
}

function parseCorsOrigins(raw) {
  if (!raw || String(raw).trim() === '') return ['*'];
  return String(raw)
    .split(',')
    .map((origin) => origin.trim())
    .filter(Boolean);
}

/**
 * Builds an immutable server configuration from an environment object and optional overrides.
 */
export function loadConfig(env = process.env, overrides = {}) {
  const nodeEnv =
    String(overrides.nodeEnv ?? env.NODE_ENV ?? 'production').trim().toLowerCase() || 'production';
  const isProd = nodeEnv === 'production';
  const isDevOrTest = nodeEnv === 'development' || nodeEnv === 'test';

  const rawDataFile = overrides.dataFile ?? env.DATA_FILE ?? path.join(SERVER_ROOT, 'data', 'kenda.db.json');
  const dataFile = path.isAbsolute(rawDataFile) ? rawDataFile : path.resolve(SERVER_ROOT, rawDataFile);

  const corsOrigins = overrides.corsOrigins ?? parseCorsOrigins(env.CORS_ORIGINS);
  const turnUrl = (overrides.turnUrl ?? env.TURN_URL ?? '').trim() || null;
  const turnUsername = (overrides.turnUsername ?? env.TURN_USERNAME ?? '').trim() || null;
  const turnCredential = (overrides.turnCredential ?? env.TURN_CREDENTIAL ?? '').trim() || null;

  const devReturnOtp = isDevOrTest
    ? overrides.devReturnOtp !== undefined
      ? Boolean(overrides.devReturnOtp)
      : parseExplicitTrue(env.DEV_RETURN_OTP)
    : false;

  const enableDemoOauth = isDevOrTest
    ? overrides.enableDemoOauth !== undefined
      ? Boolean(overrides.enableDemoOauth)
      : parseExplicitTrue(env.ENABLE_DEMO_OAUTH)
    : false;

  const seedDemoData = isDevOrTest
    ? overrides.seedDemoData !== undefined
      ? Boolean(overrides.seedDemoData)
      : parseExplicitTrue(env.SEED_DEMO_DATA)
    : false;

  const enablePhoneSignup =
    overrides.enablePhoneSignup !== undefined
      ? Boolean(overrides.enablePhoneSignup)
      : parseBool(env.ENABLE_PHONE_SIGNUP, true);

  const turnConfigured = Boolean(turnUrl);

  return Object.freeze({
    nodeEnv,
    isProd,
    isDevOrTest,
    host: overrides.host ?? env.HOST ?? '0.0.0.0',
    port: overrides.port !== undefined ? parsePort(overrides.port, 4000) : parsePort(env.PORT, 4000),
    dataFile,
    devReturnOtp,
    enableDemoOauth,
    seedDemoData,
    enablePhoneSignup,
    corsOrigins,
    turnConfigured,
    stunServers: DEFAULT_STUN_SERVERS.map((s) => ({ ...s })),
    turnServer: turnConfigured
      ? {
          urls: turnUrl,
          ...(turnUsername ? { username: turnUsername } : {}),
          ...(turnCredential ? { credential: turnCredential } : {}),
        }
      : null,
    getPublicIceServers() {
      return DEFAULT_STUN_SERVERS.map((s) => ({ ...s }));
    },
    getIceServers() {
      const servers = DEFAULT_STUN_SERVERS.map((s) => ({ ...s }));
      if (turnConfigured) {
        servers.push({
          urls: turnUrl,
          ...(turnUsername ? { username: turnUsername } : {}),
          ...(turnCredential ? { credential: turnCredential } : {}),
        });
      }
      return servers;
    },
  });
}
