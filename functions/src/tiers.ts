/**
 * Country-based tier policy for free-credit allowance.
 *
 * WHY THIS EXISTS:
 * Low-converting regions consume free AI generations without buying, so API cost
 * exceeds revenue there. This module decides, per country, how generous the free
 * allowance is. Pricing itself is handled in the store consoles (per-country
 * price overrides) — this module only governs FREE allowance and region blocking.
 *
 * SAFETY MODEL (this app is live — never disrupt existing users):
 * - Missing / null / empty country => Tier A (generous). Older installed app builds
 *   don't send a country, and the backend deploys to all versions at once, so the
 *   legacy-safe default must be the most generous tier. Restrictive tiers only ever
 *   apply on a POSITIVE country signal.
 * - A present-but-unmatched country => Tier C (genuinely unknown region on an
 *   updated app).
 * - Everything fails OPEN: any error reading remote config falls back to Tier A for
 *   everyone, never to a more restrictive tier.
 *
 * KILL SWITCH / LIVE CONFIG:
 * An optional Firestore doc `config/tiers` can disable tiering instantly
 * (`enabled: false` => everyone resolves to Tier A) and override the country lists
 * without a redeploy. If the doc is absent, tiering is active using the hardcoded
 * lists below. If the read throws, we fail open to Tier A.
 */

import * as admin from 'firebase-admin';

if (!admin.apps.length) {
  admin.initializeApp();
}

const db = admin.firestore();

export type Tier = 'A' | 'B' | 'C' | 'blocked';

export interface TierPolicy {
  tier: Tier;
  /** Credits granted once, at first credit initialization. */
  initialCredits: number;
  /** Recurring 30-day free grant (grantMonthlyCredits) for free users. */
  freeMonthlyCredits: number;
  /** Credit cap for the free tier. Matches webhook/setUserPlan free-tier logic. */
  maxCredits: number;
  /** Whether the one-time free onboarding generation is allowed. */
  freeOnboardingAllowed: boolean;
  /** Whether all AI generation is blocked for this region. */
  blocked: boolean;
}

// ============================================================
// HARDCODED COUNTRY LISTS (in-code fallback / default)
// ============================================================
// ISO 3166-1 alpha-2, uppercase.

const DEFAULT_TIER_A = [
  'US', 'CA', 'AU', 'NZ', 'GB', 'IE', 'DE', 'FR', 'NL', 'SE', 'NO', 'DK', 'CH',
];
const DEFAULT_TIER_B = ['IN', 'BR', 'MX', 'PH', 'ID', 'TR', 'ZA'];
const DEFAULT_BLOCKED = ['RU'];

// ============================================================
// TIER POLICIES
// ============================================================

const POLICIES: Record<Tier, Omit<TierPolicy, 'tier'>> = {
  // Tier A: 1 initial credit (onboarding = free wow gen + this 1 credit, ending
  // at 0) + 1 recurring free credit / 30 days, capped at 1. Trimmed to cut
  // free-tier API cost without breaking onboarding.
  A: { initialCredits: 1, freeMonthlyCredits: 1, maxCredits: 1, freeOnboardingAllowed: true, blocked: false },
  B: { initialCredits: 0, freeMonthlyCredits: 0, maxCredits: 1, freeOnboardingAllowed: true, blocked: false },
  C: { initialCredits: 0, freeMonthlyCredits: 0, maxCredits: 1, freeOnboardingAllowed: true, blocked: false },
  blocked: { initialCredits: 0, freeMonthlyCredits: 0, maxCredits: 1, freeOnboardingAllowed: false, blocked: true },
};

export function policyForTier(tier: Tier): TierPolicy {
  return { tier, ...POLICIES[tier] };
}

interface TierSets {
  a: Set<string>;
  b: Set<string>;
  blocked: Set<string>;
}

function defaultSets(): TierSets {
  return {
    a: new Set(DEFAULT_TIER_A),
    b: new Set(DEFAULT_TIER_B),
    blocked: new Set(DEFAULT_BLOCKED),
  };
}

/**
 * Pure resolver. Given a (possibly absent) country and the active country sets,
 * returns the tier policy. Legacy-safe: absent country => Tier A.
 */
export function resolveTier(country?: string | null, sets: TierSets = defaultSets()): TierPolicy {
  const code = (country ?? '').trim().toUpperCase();

  // Legacy-safe default: no positive signal => most generous tier.
  if (!code) {
    return policyForTier('A');
  }

  if (sets.blocked.has(code)) return policyForTier('blocked');
  if (sets.a.has(code)) return policyForTier('A');
  if (sets.b.has(code)) return policyForTier('B');

  // Present but unmatched => genuinely unknown region.
  return policyForTier('C');
}

/**
 * Resolve a tier using the optional `config/tiers` Firestore override and kill
 * switch. Fails OPEN to Tier A on any error or when tiering is disabled.
 */
export async function resolveTierForCountry(country?: string | null): Promise<TierPolicy> {
  try {
    const snap = await db.collection('config').doc('tiers').get();

    if (snap.exists) {
      const cfg = snap.data() ?? {};

      // Kill switch: revert everyone to the generous tier with no redeploy.
      if (cfg.enabled === false) {
        return policyForTier('A');
      }

      const sets: TierSets = {
        a: new Set((cfg.tierA as string[] | undefined)?.map((c) => c.toUpperCase()) ?? DEFAULT_TIER_A),
        b: new Set((cfg.tierB as string[] | undefined)?.map((c) => c.toUpperCase()) ?? DEFAULT_TIER_B),
        blocked: new Set((cfg.blocked as string[] | undefined)?.map((c) => c.toUpperCase()) ?? DEFAULT_BLOCKED),
      };
      return resolveTier(country, sets);
    }

    // No config doc: tiering active using hardcoded lists.
    return resolveTier(country);
  } catch (error) {
    // Fail open — a transient Firestore error must never restrict users.
    console.error('resolveTierForCountry: falling back to Tier A due to error:', error);
    return policyForTier('A');
  }
}
