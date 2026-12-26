import { badRequest } from './errors.js';

export const FEEDBACK_TOPICS = Object.freeze([
  'bug report',
  'feature idea',
  'audio quality',
  'just saying hi',
]);

export const ALLOWED_EMOJI_PINGS = Object.freeze(['👋', '⚡', '😂', '❤️', '🔥', '👍']);

export const DEFAULT_QUIET_HOURS = Object.freeze({
  enabled: false,
  startHour: 22,
  startMinute: 0,
  endHour: 7,
  endMinute: 0,
  tzOffsetMinutes: 0,
});

const EMAIL_REGEX = /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/;
const SAFE_AVATAR_PATH_REGEX = /^\/(?!\/)[a-zA-Z0-9._\-/]+$/;
const HEX_COLOR_REGEX = /^#[0-9a-fA-F]{6}$/;
const UUID_OR_ID_REGEX = /^[a-zA-Z0-9_-]{1,100}$/;
const USERNAME_REGEX = /^[a-z0-9_]{3,24}$/;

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

export function normalizeUsername(value) {
  if (typeof value !== 'string') return null;
  const cleaned = value.trim().replace(/^@+/, '').toLowerCase();
  if (!USERNAME_REGEX.test(cleaned)) return null;
  return cleaned;
}

export function validateUsername(value) {
  if (value === null) return null;
  if (typeof value !== 'string') {
    throw badRequest('INVALID_USERNAME', 'username must be a string or null', {
      field: 'username',
    });
  }
  const trimmed = value.trim();
  if (trimmed === '') return null;
  const normalized = normalizeUsername(trimmed);
  if (!normalized) {
    throw badRequest(
      'INVALID_USERNAME',
      'username must be 3 to 24 characters using lowercase letters, numbers, or underscores',
      { field: 'username' },
    );
  }
  return normalized;
}

export function generateUsernameSuggestions(rawUsername, isTakenFn, count = 3) {
  const cleaned = String(rawUsername ?? '')
    .trim()
    .replace(/^@+/, '')
    .toLowerCase()
    .replace(/[^a-z0-9_]/g, '');

  const base = cleaned.length >= 2 ? cleaned.slice(0, 18) : 'kenda';
  const suffixes = ['_1', '_2', '_01', '_02', '_yo', '_hi', '_hq', '1', '2', '3', '_app', '_99'];
  const suggestions = [];
  const seen = new Set([cleaned]);

  for (const suffix of suffixes) {
    if (suggestions.length >= count) break;
    const maxBaseLen = 24 - suffix.length;
    const candidate = `${base.slice(0, maxBaseLen)}${suffix}`;
    if (!USERNAME_REGEX.test(candidate)) continue;
    if (seen.has(candidate)) continue;
    seen.add(candidate);
    if (!isTakenFn(candidate)) {
      suggestions.push(candidate);
    }
  }

  let counter = 10;
  while (suggestions.length < count && counter < 200) {
    const suffix = `_${counter}`;
    const candidate = `${base.slice(0, 24 - suffix.length)}${suffix}`;
    counter += 1;
    if (!USERNAME_REGEX.test(candidate) || seen.has(candidate)) continue;
    seen.add(candidate);
    if (!isTakenFn(candidate)) {
      suggestions.push(candidate);
    }
  }

  return suggestions;
}

export function validateStatusText(value) {
  if (value === null) return null;
  if (typeof value !== 'string') {
    throw badRequest('VALIDATION_ERROR', 'statusText must be a string or null', {
      field: 'statusText',
    });
  }
  const trimmed = value.trim();
  if (trimmed === '') return null;
  if (trimmed.length > 80) {
    throw badRequest('VALIDATION_ERROR', 'statusText must be 80 characters or fewer', {
      field: 'statusText',
    });
  }
  return trimmed;
}

export function validateDiscoverableByUsername(value) {
  if (typeof value !== 'boolean') {
    throw badRequest('VALIDATION_ERROR', 'discoverableByUsername must be a boolean', {
      field: 'discoverableByUsername',
    });
  }
  return value;
}

export function validateFriendNickname(value) {
  if (value === null) return null;
  if (typeof value !== 'string') {
    throw badRequest('VALIDATION_ERROR', 'nickname must be a string or null', {
      field: 'nickname',
    });
  }
  const trimmed = value.trim();
  if (trimmed === '') return null;
  if (trimmed.length > 32) {
    throw badRequest('VALIDATION_ERROR', 'nickname must be 32 characters or fewer', {
      field: 'nickname',
    });
  }
  return trimmed;
}

export function validateQuietHours(value) {
  if (!value || typeof value !== 'object' || Array.isArray(value)) {
    throw badRequest('VALIDATION_ERROR', 'quietHours must be an object', {
      field: 'quietHours',
    });
  }
  if (typeof value.enabled !== 'boolean') {
    throw badRequest('VALIDATION_ERROR', 'quietHours.enabled must be a boolean', {
      field: 'quietHours.enabled',
    });
  }

  const checkInt = (field, raw, min, max, fallback = undefined) => {
    if (raw === undefined && fallback !== undefined) return fallback;
    if (typeof raw !== 'number' || !Number.isInteger(raw) || raw < min || raw > max) {
      throw badRequest(
        'VALIDATION_ERROR',
        `${field} must be an integer between ${min} and ${max}`,
        { field },
      );
    }
    return raw;
  };

  return {
    enabled: value.enabled,
    startHour: checkInt('quietHours.startHour', value.startHour, 0, 23),
    startMinute: checkInt('quietHours.startMinute', value.startMinute, 0, 59),
    endHour: checkInt('quietHours.endHour', value.endHour, 0, 23),
    endMinute: checkInt('quietHours.endMinute', value.endMinute, 0, 59),
    tzOffsetMinutes: checkInt('quietHours.tzOffsetMinutes', value.tzOffsetMinutes, -840, 840, 0),
  };
}

export function isInQuietHours(quietHours, nowMs = Date.now()) {
  if (!quietHours || quietHours.enabled !== true) return false;
  const tzOffset = Number.isInteger(quietHours.tzOffsetMinutes) ? quietHours.tzOffsetMinutes : 0;
  const local = new Date(nowMs + tzOffset * 60_000);
  const currentMinutes = local.getUTCHours() * 60 + local.getUTCMinutes();
  const startMinutes = quietHours.startHour * 60 + quietHours.startMinute;
  const endMinutes = quietHours.endHour * 60 + quietHours.endMinute;

  if (startMinutes === endMinutes) return false;
  if (startMinutes < endMinutes) {
    return currentMinutes >= startMinutes && currentMinutes < endMinutes;
  }
  // Overnight window (e.g., 22:00 -> 07:00)
  return currentMinutes >= startMinutes || currentMinutes < endMinutes;
}

export function validateEmojiPing(value) {
  if (typeof value !== 'string') return null;
  const trimmed = value.trim();
  return ALLOWED_EMOJI_PINGS.includes(trimmed) ? trimmed : null;
}
