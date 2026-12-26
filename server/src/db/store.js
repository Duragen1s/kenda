import fs from 'node:fs';
import path from 'node:path';

export const SCHEMA_VERSION = 1;

export const EMPTY_COLLECTIONS = Object.freeze([
  'users',
  'auth_otps',
  'sessions',
  'friendships',
  'friend_requests',
  'mutes',
  'blocks',
  'reports',
  'feedback',
  'call_logs',
  'activity_events',
]);

export function createEmptyData() {
  return {
    schemaVersion: SCHEMA_VERSION,
    users: [],
    auth_otps: [],
    sessions: [],
    friendships: [],
    friend_requests: [],
    mutes: [],
    blocks: [],
    reports: [],
    feedback: [],
    call_logs: [],
    activity_events: [],
  };
}

function normalizeLoadedData(raw) {
  const base = createEmptyData();
  if (!raw || typeof raw !== 'object') return base;
  base.schemaVersion = typeof raw.schemaVersion === 'number' ? raw.schemaVersion : SCHEMA_VERSION;
  for (const key of EMPTY_COLLECTIONS) {
    base[key] = Array.isArray(raw[key]) ? raw[key] : [];
  }
  return base;
}

/**
 * Atomic JSON file store backed by synchronous in-memory state.
 * Flushes via temp file write + fs.renameSync to guarantee crash-safe updates.
 */
export class JsonStore {
  constructor(filePath) {
    this.filePath = path.resolve(filePath);
    this.data = createEmptyData();
    this.writeCounter = 0;
    this.load();
  }

  load() {
    const dir = path.dirname(this.filePath);
    fs.mkdirSync(dir, { recursive: true });

    if (!fs.existsSync(this.filePath)) {
      this.data = createEmptyData();
      this.flush();
      return this.data;
    }

    const raw = fs.readFileSync(this.filePath, 'utf8');
    if (!raw.trim()) {
      this.data = createEmptyData();
      this.flush();
      return this.data;
    }

    this.data = normalizeLoadedData(JSON.parse(raw));
    return this.data;
  }

  flush() {
    const dir = path.dirname(this.filePath);
    fs.mkdirSync(dir, { recursive: true });

    this.writeCounter += 1;
    const tmpPath = `${this.filePath}.${process.pid}.${Date.now()}.${this.writeCounter}.tmp`;
    const serialized = JSON.stringify(this.data);

    try {
      fs.writeFileSync(tmpPath, serialized, { encoding: 'utf8', mode: 0o600 });
      fs.renameSync(tmpPath, this.filePath);
    } catch (err) {
      try {
        if (fs.existsSync(tmpPath)) fs.unlinkSync(tmpPath);
      } catch {
        // ignore cleanup error
      }
      throw err;
    }
  }

  isEmpty() {
    return this.data.users.length === 0;
  }

  getStats() {
    return {
      users: this.data.users.length,
      friendships: this.data.friendships.length,
      pendingRequests: this.data.friend_requests.filter((r) => r.status === 'pending').length,
      activeSessions: this.data.sessions.filter(
        (s) => !s.revokedAt && new Date(s.expiresAt).getTime() > Date.now(),
      ).length,
    };
  }
}
