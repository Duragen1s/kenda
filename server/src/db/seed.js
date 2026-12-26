import path from 'node:path';
import { pathToFileURL } from 'node:url';
import dotenv from 'dotenv';
import { loadConfig } from '../config.js';
import { JsonStore } from './store.js';
import { createRepositories } from './repositories.js';

export const DEMO_USERS = Object.freeze([
  {
    id: '00000000-0000-4000-8000-000000000001',
    pin: 'K9X-4M2',
    username: 'kunjila',
    displayName: 'Kunjila',
    statusText: 'down to talk',
    discoverableByUsername: true,
    email: 'kunjila@kenda.local',
    age: 22,
    ageTier: 'adult',
    isTeenMode: false,
    presence: 'online',
  },
  {
    id: '00000000-0000-4000-8000-000000000002',
    pin: 'D4V-9Q1',
    username: 'devi',
    displayName: 'Devi',
    statusText: null,
    discoverableByUsername: true,
    email: 'devi@kenda.local',
    age: 21,
    ageTier: 'adult',
    isTeenMode: false,
    presence: 'online',
  },
  {
    id: '00000000-0000-4000-8000-000000000003',
    pin: 'D2V-7L3',
    username: 'dev',
    displayName: 'Dev',
    statusText: null,
    discoverableByUsername: true,
    email: 'dev@kenda.local',
    age: 20,
    ageTier: 'adult',
    isTeenMode: false,
    presence: 'offline',
  },
  {
    id: '00000000-0000-4000-8000-000000000004',
    pin: 'M8P-2K4',
    username: 'ponkra',
    displayName: 'Ponkra',
    statusText: null,
    discoverableByUsername: true,
    email: 'ponkra@kenda.local',
    age: 23,
    ageTier: 'adult',
    isTeenMode: false,
    presence: 'online',
  },
  {
    id: '00000000-0000-4000-8000-000000000005',
    pin: 'M5Y-3N8',
    username: 'maya',
    displayName: 'Maya',
    statusText: null,
    discoverableByUsername: true,
    email: 'maya@kenda.local',
    age: 19,
    ageTier: 'adult',
    isTeenMode: false,
    presence: 'offline',
  },
  {
    id: '00000000-0000-4000-8000-000000000006',
    pin: 'L7O-6R5',
    username: 'leo',
    displayName: 'Leo',
    statusText: null,
    discoverableByUsername: false,
    email: 'leo@kenda.local',
    age: 16,
    ageTier: 'teen',
    isTeenMode: true,
    presence: 'offline',
  },
]);

/**
 * Idempotently seeds demo users, friendships (Kunjila <-> Devi, Kunjila <-> Dev),
 * and a pending incoming friend request (Ponkra -> Kunjila).
 * Zero hardcoded passwords or tokens.
 */
export function seedDemoData(store, repos = createRepositories(store), { onlyIfEmpty = true } = {}) {
  if (onlyIfEmpty && !store.isEmpty()) {
    return { seeded: false, reason: 'store_not_empty' };
  }

  const baseTime = '2026-12-20T10:00:00.000Z';
  const usersByPin = new Map();

  for (const def of DEMO_USERS) {
    let existing = repos.users.findByEmail(def.email) ?? repos.users.findByPin(def.pin);
    if (!existing) {
      existing = repos.users.create({
        id: def.id,
        pin: def.pin,
        username: def.username,
        displayName: def.displayName,
        statusText: def.statusText ?? null,
        discoverableByUsername: def.discoverableByUsername,
        avatarUrl: null,
        email: def.email,
        phone: null,
        authProvider: 'email',
        age: def.age,
        ageTier: def.ageTier,
        isTeenMode: def.isTeenMode,
        presence: def.presence,
        isDemo: true,
        createdAt: baseTime,
      });
    } else if (!existing.username && !repos.users.findByUsername(def.username)) {
      repos.users.updateProfile(existing.id, {
        username: def.username,
        ...(existing.discoverableByUsername === undefined
          ? { discoverableByUsername: def.discoverableByUsername }
          : {}),
      });
    }
    usersByPin.set(def.pin, existing);
  }

  const kunjila = usersByPin.get('K9X-4M2');
  const devi = usersByPin.get('D4V-9Q1');
  const dev = usersByPin.get('D2V-7L3');
  const ponkra = usersByPin.get('M8P-2K4');

  if (kunjila && devi && !repos.friendships.areFriends(kunjila.id, devi.id)) {
    repos.friendships.create(kunjila.id, devi.id, '2026-12-20T10:05:00.000Z');
  }
  if (kunjila && dev && !repos.friendships.areFriends(kunjila.id, dev.id)) {
    repos.friendships.create(kunjila.id, dev.id, '2026-12-21T12:00:00.000Z');
  }
  if (
    kunjila &&
    ponkra &&
    !repos.friendships.areFriends(kunjila.id, ponkra.id) &&
    !repos.friendRequests.findPendingBetween(ponkra.id, kunjila.id)
  ) {
    repos.friendRequests.create(ponkra.id, kunjila.id, '2026-12-25T20:00:00.000Z');
  }

  return { seeded: true, users: DEMO_USERS.length };
}

// Allow direct execution via `npm run seed`
const isMain =
  process.argv[1] && pathToFileURL(path.resolve(process.argv[1])).href === import.meta.url;

if (isMain) {
  dotenv.config();
  const config = loadConfig(process.env);
  if (!config.isDevOrTest) {
    console.error(
      `[kenda-seed] refused to seed demo data in NODE_ENV="${config.nodeEnv}" (allowed: development, test)`,
    );
    process.exit(1);
  }
  const store = new JsonStore(config.dataFile);
  const repos = createRepositories(store);
  const result = seedDemoData(store, repos, { onlyIfEmpty: false });
  console.log('[kenda-seed]', JSON.stringify({ file: config.dataFile, ...result }));
}
