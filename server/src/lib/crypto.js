import crypto from 'node:crypto';

/**
 * Generates a 256-bit CSPRNG opaque bearer token (base64url).
 */
export function generateBearerToken() {
  return crypto.randomBytes(32).toString('base64url');
}

/**
 * Returns SHA-256 hex digest of a raw string (used for bearer token hashing).
 */
export function sha256Hex(value) {
  return crypto.createHash('sha256').update(String(value), 'utf8').digest('hex');
}

/**
 * Generates a 6-digit numeric OTP using CSPRNG.
 */
export function generateOtpCode() {
  return String(crypto.randomInt(100000, 1000000));
}

/**
 * Generates a random 16-byte hex salt for OTP hashing.
 */
export function generateSalt() {
  return crypto.randomBytes(16).toString('hex');
}

/**
 * Hashes an OTP code with its per-record salt.
 */
export function hashOtp(salt, code) {
  return sha256Hex(`${salt}:${code}`);
}

/**
 * Timing-safe hex string comparison. Returns false if inputs differ in length or format.
 */
export function timingSafeHexEqual(hexA, hexB) {
  if (typeof hexA !== 'string' || typeof hexB !== 'string') return false;
  if (hexA.length !== hexB.length || hexA.length === 0) return false;
  if (!/^[0-9a-f]+$/i.test(hexA) || !/^[0-9a-f]+$/i.test(hexB)) return false;

  const bufA = Buffer.from(hexA, 'hex');
  const bufB = Buffer.from(hexB, 'hex');
  if (bufA.length !== bufB.length) return false;
  return crypto.timingSafeEqual(bufA, bufB);
}

/**
 * Generates a UUID v4 identifier.
 */
export function newId() {
  return crypto.randomUUID();
}
