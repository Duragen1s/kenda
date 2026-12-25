import { badRequest } from './errors.js';

export const FEEDBACK_TOPICS = Object.freeze([
  'bug report',
  'feature idea',
  'audio quality',
  'just saying hi',
]);

const EMAIL_REGEX = /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/;
const SAFE_AVATAR_PATH_REGEX = /^\/(?!\/)[a-zA-Z0-9._\-/]+$/;
const HEX_COLOR_REGEX = /^#[0-9a-fA-F]{6}$/;
const UUID_OR_ID_REGEX = /^[a-zA-Z0-9_-]{1,100}$/;

export function ensureObject(body) {
  if (!body || typeof body !== 'object' || Array.isArray(body)) {
    throw badRequest('VALIDATION_ERROR', 'request body must be a json object');
  }
  return body;
}

export function normalizeEmail(value) {
  if (typeof value !== 'string') return null;
  const email = value.trim().toLowerCase();
  if (email.length > 254 || !EMAIL_REGEX.test(email)) return null;
  return email;
}

export function normalizePhone(value) {
  if (typeof value !== 'string') return null;
  const trimmed = value.trim();
  const digits = trimmed.replace(/[^\d]/g, '');
  if (digits.length < 10 || digits.length > 15) return null;
  return `+${digits}`;
}

export function validateChannelAndTarget(body) {
  const obj = ensureObject(body);
  const channel = typeof obj.channel === 'string' ? obj.channel.trim().toLowerCase() : '';
  if (channel !== 'email' && channel !== 'phone') {
    throw badRequest('VALIDATION_ERROR', 'channel must be email or phone', { field: 'channel' });
  }

  const target = channel === 'email' ? normalizeEmail(obj.target) : normalizePhone(obj.target);
  if (!target) {
    throw badRequest(
      'VALIDATION_ERROR',
      channel === 'email' ? 'enter a valid email address' : 'enter a valid phone number',
      { field: 'target' },
    );
  }

  return { channel, target };
}

export function validateOtpCode(value) {
  if (typeof value !== 'string' && typeof value !== 'number') {
    throw badRequest('VALIDATION_ERROR', 'enter a valid 6-digit code', { field: 'code' });
  }
  const code = String(value).trim();
  if (!/^\d{6}$/.test(code)) {
    throw badRequest('VALIDATION_ERROR', 'enter a valid 6-digit code', { field: 'code' });
  }
  return code;
}

export function validateDeviceLabel(value) {
  if (value === undefined || value === null || value === '') return null;
  if (typeof value !== 'string') {
    throw badRequest('VALIDATION_ERROR', 'deviceLabel must be a string', { field: 'deviceLabel' });
  }
  return value.trim().slice(0, 80) || null;
}

export function validateDisplayName(value) {
  if (typeof value !== 'string') {
    throw badRequest('VALIDATION_ERROR', 'displayName must be a string', { field: 'displayName' });
  }
  const trimmed = value.trim();
  if (trimmed.length < 1 || trimmed.length > 28) {
    throw badRequest('VALIDATION_ERROR', 'display name must be 1 to 28 characters', { field: 'displayName' });
  }
  return trimmed;
}

export function validateAvatarUrl(value) {
  if (value === null) return null;
  if (typeof value !== 'string') {
    throw badRequest('VALIDATION_ERROR', 'avatarUrl must be a string or null', { field: 'avatarUrl' });
  }
  const trimmed = value.trim();
  if (trimmed === '') return null;
  if (trimmed.length > 2048) {
    throw badRequest('VALIDATION_ERROR', 'avatarUrl exceeds 2048 character limit', { field: 'avatarUrl' });
  }
  if (trimmed.includes('..')) {
    throw badRequest('VALIDATION_ERROR', 'invalid avatarUrl path', { field: 'avatarUrl' });
  }
  if (SAFE_AVATAR_PATH_REGEX.test(trimmed)) {
    return trimmed;
  }
  try {
    const parsed = new URL(trimmed);
    if (parsed.protocol === 'https:') {
      return trimmed;
    }
  } catch {
    // fall through to error
  }
  throw badRequest('VALIDATION_ERROR', 'avatarUrl must be an https:// URL or relative / path', {
    field: 'avatarUrl',
  });
}

export function validateAvatarColor(value) {
  if (value === null) return null;
  if (typeof value !== 'string' || !HEX_COLOR_REGEX.test(value.trim())) {
    throw badRequest('VALIDATION_ERROR', 'avatarColor must be a hex color like #D80000', { field: 'avatarColor' });
  }
  return value.trim().toUpperCase();
}

export function validateAvatarPreset(value) {
  if (value === null) return null;
  if (typeof value !== 'string') {
    throw badRequest('VALIDATION_ERROR', 'avatarPreset must be a string or null', { field: 'avatarPreset' });
  }
  const trimmed = value.trim();
  if (trimmed.length < 1 || trimmed.length > 40) {
    throw badRequest('VALIDATION_ERROR', 'avatarPreset must be 1 to 40 characters', { field: 'avatarPreset' });
  }
  return trimmed;
}

export function validateAge(value) {
  if (typeof value !== 'number' || !Number.isInteger(value) || value < 0 || value > 120) {
    throw badRequest('VALIDATION_ERROR', 'age must be a whole number between 0 and 120', { field: 'age' });
  }
  return value;
}

export function validateId(value, field = 'id') {
  if (typeof value !== 'string' || !UUID_OR_ID_REGEX.test(value.trim())) {
    throw badRequest('VALIDATION_ERROR', `invalid ${field}`, { field });
  }
  return value.trim();
}

export function validatePresenceStatus(value) {
  if (value !== 'online' && value !== 'dnd' && value !== 'in_call') {
    return null;
  }
  return value;
}
