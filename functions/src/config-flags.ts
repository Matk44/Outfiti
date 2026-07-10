/**
 * Shared live-config flags backed by Firestore (read by Admin SDK, so no
 * security-rules concern).
 */
import * as admin from 'firebase-admin';

if (!admin.apps.length) {
  admin.initializeApp();
}
const db = admin.firestore();

export interface WebhookConfig {
  /**
   * The single cutover switch for RevenueCat webhook granting.
   *
   * When true, the webhook is the sole granter of purchase credits and the
   * client-side purchase callables (handlePurchaseSuccess / handleCreditTopUp*)
   * DEFER to it (no-op success) so no purchase is ever granted twice —
   * regardless of app version. This is how legacy installed apps are handled:
   * their old callables keep being called but simply do nothing while the
   * webhook grants server-side.
   */
  grantsEnabled: boolean;
  /**
   * SECURITY: whether SANDBOX-environment events may grant real credits.
   * Default false — TestFlight/sandbox purchases cost nothing, so granting on
   * them would be a free-credits exploit. Flip to true ONLY temporarily while
   * sandbox-testing the cutover, then back off.
   */
  allowSandbox: boolean;
}

/**
 * Reads /config/webhook. Defaults to everything OFF when absent, so shipping
 * the webhook is inert. THROWS on read failure so the webhook endpoint can
 * return 500 and let RevenueCat retry (grants are idempotent).
 */
export async function getWebhookConfig(): Promise<WebhookConfig> {
  const snap = await db.collection('config').doc('webhook').get();
  const data = snap.exists ? snap.data() ?? {} : {};
  return {
    grantsEnabled: data.grantsEnabled === true,
    allowSandbox: data.allowSandbox === true,
  };
}

/**
 * Fail-open variant for the CLIENT purchase callables: if the flag can't be
 * read, behave as if the webhook is NOT live and grant client-side as before.
 *
 * Why fail open here: at this point the user has ALREADY PAID. Erroring would
 * mean "charged but no credits" — the worst outcome. If the webhook happens to
 * also be live, the overlap is still safe: top-ups dedupe on the shared
 * processedTransactions/{transactionId} ledger and subscription grants are
 * capped at maxCredits.
 */
export async function webhookGrantsEnabledSafe(): Promise<boolean> {
  try {
    const cfg = await getWebhookConfig();
    return cfg.grantsEnabled;
  } catch (error) {
    console.error('webhookGrantsEnabledSafe: read failed; defaulting to client-side granting:', error);
    return false;
  }
}
