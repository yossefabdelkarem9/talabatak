import { initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getDatabase, getDatabaseWithUrl } from 'firebase-admin/database';
import { FieldValue, getFirestore } from 'firebase-admin/firestore';
import { getMessaging } from 'firebase-admin/messaging';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { logger } from 'firebase-functions/v2';
import { DEFAULT_CONFIG } from './domain.js';

export const isEmulator = process.env.FUNCTIONS_EMULATOR === 'true';

initializeApp();

export const db = getFirestore();
export const auth = getAuth();
export const now = () => FieldValue.serverTimestamp();
export const add = (n) => FieldValue.increment(n);

// The emulator suite loads database.rules.json into the "-default-rtdb"
// instance but points functions at another one, so name it explicitly.
const liveDb = () =>
  isEmulator
    ? getDatabaseWithUrl(
        `http://${process.env.FIREBASE_DATABASE_EMULATOR_HOST}/?ns=${process.env.GCLOUD_PROJECT}-default-rtdb`,
      )
    : getDatabase();
export const track = (orderId) => liveDb().ref(`tracks/${orderId}`);

/** Keep in sync with AppEnv.functionsRegion in the app. */
export const REGION = 'europe-west1';

const OPTIONS = {
  region: REGION,
  memory: '256MiB',
  maxInstances: 20,
  concurrency: 40,
  enforceAppCheck: process.env.ENFORCE_APP_CHECK === 'true',
};

export const fail = (message, code = 'failed-precondition', details) => {
  throw new HttpsError(code, message, details);
};

/**
 * A callable restricted to [roles] ('customer' means any signed-in user).
 * Every call re-checks the block flag on the server, so a blocked user cannot
 * act during the remaining lifetime of their token.
 */
export function callable(roles, handler) {
  return onCall(OPTIONS, async (request) => {
    if (!request.auth) fail('سجّل الدخول أولًا.', 'unauthenticated');
    const uid = request.auth.uid;
    const role = request.auth.token.role ?? 'customer';
    if (!roles.includes('customer') && !roles.includes(role)) {
      fail('ليس لديك صلاحية لهذا الإجراء.', 'permission-denied');
    }
    const user = (await db.doc(`users/${uid}`).get()).data();
    if (!user) fail('أكمل بيانات حسابك أولًا.');
    if (user.isBlocked) fail('هذا الحساب موقوف. تواصل مع الدعم.', 'permission-denied');
    try {
      return (await handler({ uid, role, user, data: request.data ?? {} })) ?? { ok: true };
    } catch (error) {
      if (error instanceof HttpsError) throw error;
      logger.error(error);
      throw new HttpsError('internal', 'حدث خطأ غير متوقع. حاول مرة أخرى.');
    }
  });
}

export async function loadConfig(tx) {
  const ref = db.doc('config/app');
  const snap = tx ? await tx.get(ref) : await ref.get();
  return { ...DEFAULT_CONFIG, ...snap.data() };
}

// ─── Input checks ───────────────────────────────────────────────────────────

export function str(value, label, { min = 1, max = 200 } = {}) {
  const text = typeof value === 'string' ? value.trim() : '';
  if (text.length < min || text.length > max) fail(`${label} غير صحيح.`, 'invalid-argument');
  return text;
}

/** An id that is safe to place in a document path. */
export function id(value, label = 'المعرّف') {
  if (typeof value !== 'string' || !/^[A-Za-z0-9_-]{1,128}$/.test(value)) {
    fail(`${label} غير صحيح.`, 'invalid-argument');
  }
  return value;
}

export function num(value, label, { min = 0, max = 1_000_000 } = {}) {
  if (typeof value !== 'number' || !Number.isFinite(value) || value < min || value > max) {
    fail(`${label} غير صحيح.`, 'invalid-argument');
  }
  return value;
}

// ─── Side effects after a committed transaction ─────────────────────────────

/** Push is best-effort: the app also follows every change through Firestore. */
export async function notify(uids, title, body, data = {}) {
  const targets = [...new Set(uids.filter(Boolean))];
  if (isEmulator || targets.length === 0) return;
  try {
    const snaps = await db.getAll(...targets.map((uid) => db.doc(`users/${uid}`)), {
      fieldMask: ['fcmToken'],
    });
    const tokens = snaps.map((s) => s.get('fcmToken')).filter(Boolean);
    if (tokens.length === 0) return;
    await getMessaging().sendEachForMulticast({
      tokens,
      notification: { title, body },
      data,
      android: { priority: 'high' },
      apns: { payload: { aps: { sound: 'default' } } },
    });
  } catch (error) {
    logger.warn('push failed', error);
  }
}

export const audit = (tx, actor, action, target, details = {}) =>
  tx.set(db.collection('audit_logs').doc(), {
    actorId: actor.uid,
    actorName: actor.user.name ?? '',
    action,
    target,
    details,
    createdAt: now(),
  });
