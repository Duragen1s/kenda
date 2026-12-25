import crypto from 'node:crypto';

// Unambiguous charset for newly generated PINs (no 0/O/1/I)
export const PIN_CHARSET = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

/**
 * Normalizes a user-entered PIN such as "#m8p-2k4", "m8p2k4", or "M8P 2K4" to "M8P-2K4".
 * Returns null if invalid.
 * Note: accepts A-Z and 0-9 so seeded demo PINs like L7O-6R5 remain valid.
 */
export function normalizePin(input) {
  if (typeof input !== 'string') return null;
  const cleaned = input.trim().toUpperCase().replace(/^#/, '').replace(/[\s-]+/g, '');
  if (!/^[A-Z0-9]{6}$/.test(cleaned)) return null;
  return `${cleaned.slice(0, 3)}-${cleaned.slice(3, 6)}`;
}

/**
 * Generates a random XXX-XXX PIN using CSPRNG and unambiguous characters.
 */
export function generatePin() {
  let raw = '';
  for (let i = 0; i < 6; i += 1) {
    raw += PIN_CHARSET[crypto.randomInt(0, PIN_CHARSET.length)];
  }
  return `${raw.slice(0, 3)}-${raw.slice(3, 6)}`;
}

/**
 * Generates a unique PIN not already present in the provided Set or predicate.
 */
export function generateUniquePin(existsFn, maxAttempts = 50) {
  for (let i = 0; i < maxAttempts; i += 1) {
    const candidate = generatePin();
    if (!existsFn(candidate)) return candidate;
  }
  throw new Error('unable to generate unique pin');
}
