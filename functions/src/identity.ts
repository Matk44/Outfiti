/**
 * Stable sign-in identity derivation for anti-abuse fingerprinting.
 *
 * WHY THIS EXISTS:
 * Deleting a Firebase Auth account changes the UID, but the underlying sign-in
 * identity (Apple ID / Google account / email) is stable across re-signup. We
 * hash that identity into a non-PII key and record, in `identityLedger/{key}`,
 * that this identity already received its one-time free allowance. This closes
 * the delete-account -> recreate -> get-free-credits-again farm WITHOUT changing
 * the user-facing account-deletion flow (which stays store-compliant).
 *
 * PRIVACY:
 * - The ledger stores only a salted SHA-256 hash — never the email/sub itself.
 * - The collection is written ONLY by Cloud Functions (Admin SDK) and is denied
 *   to all clients by the Firestore rules.
 * - Retaining this hash for fraud prevention should be noted in the privacy policy.
 *
 * FAIL-OPEN:
 * - If we cannot derive an identity (unknown provider, malformed token, or any
 *   error), we return null and callers behave exactly as before (grant normally).
 *   Anti-abuse must NEVER wrongly deny a legitimate new user.
 */

import * as crypto from 'crypto';
import type { auth } from 'firebase-admin';

// Server-side-only salt. Raises the bar against reversing email hashes if the
// Firestore data ever leaks (an attacker would also need this code).
// NOTE: rotating this salt invalidates every existing ledger entry, which
// re-opens the one-time farm gap for all users — do not rotate casually.
const IDENTITY_SALT = 'outfiti::identity-ledger::v1::9c4e2f7a1b';

/**
 * Derive a stable, non-reversible identity key from a decoded ID token.
 * Returns null when no stable identity is available (caller then grants as today).
 */
export function deriveIdentityKey(token: auth.DecodedIdToken | undefined | null): string | null {
  try {
    if (!token) return null;

    // firebase-admin types `firebase` loosely; read defensively.
    const fb = (token.firebase ?? {}) as {
      sign_in_provider?: string;
      identities?: Record<string, unknown>;
    };
    const provider = fb.sign_in_provider;
    const identities = fb.identities ?? {};

    const first = (v: unknown): string | null =>
      Array.isArray(v) && typeof v[0] === 'string' ? v[0] : null;

    let raw: string | null = null;

    if (provider === 'apple.com' && first(identities['apple.com'])) {
      raw = `apple:${first(identities['apple.com'])}`;
    } else if (provider === 'google.com' && first(identities['google.com'])) {
      raw = `google:${first(identities['google.com'])}`;
    } else if (typeof token.email === 'string' && token.email.trim() !== '') {
      // Email / password (and any provider that carries an email).
      raw = `email:${token.email.trim().toLowerCase()}`;
    } else if (first(identities['email'])) {
      raw = `email:${first(identities['email'])!.trim().toLowerCase()}`;
    }

    if (!raw) return null;

    return crypto.createHash('sha256').update(`${IDENTITY_SALT}|${raw}`).digest('hex');
  } catch (err) {
    console.error('deriveIdentityKey failed; treating identity as unknown (fail-open):', err);
    return null;
  }
}
