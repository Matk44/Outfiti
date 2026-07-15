/**
 * RevenueCat Webhook Handler (Outfiti)
 *
 * Receives and processes all RevenueCat events for purchases, renewals,
 * expirations, and cancellations. This is the server-side path that will
 * replace the client-side purchase callables (handlePurchaseSuccess /
 * handleCreditTopUp*).
 *
 * Webhook URL: https://us-central1-outfiti-444.cloudfunctions.net/revenuecatWebhook
 * Authorization: Set in RevenueCat dashboard (webhook secret).
 *
 * ──────────────────────────────────────────────────────────────────────────
 * SHADOW MODE / SAFE-DEPLOY SWITCH  (config/webhook.grantsEnabled)
 * ──────────────────────────────────────────────────────────────────────────
 * The app is LIVE and still grants credits client-side. RevenueCat is already
 * pointed at this endpoint (Production + Sandbox), so the moment this function
 * exists it will receive real events. To avoid double-granting, granting is
 * GATED behind a Firestore flag:
 *
 *   /config/webhook  { grantsEnabled: true }
 *
 * - Flag absent / false  => SHADOW MODE: authenticate, parse, and LOG what it
 *   would do, but perform NO Firestore writes. The client remains the sole
 *   granter. Deploying in this state cannot interfere with the live app.
 * - Flag true            => ACTIVE: full granting. Flip this ONLY in the same
 *   release that removes the client-side grant calls, or you will double-grant.
 * - Read error           => return 500 so RevenueCat retries later (grants are
 *   idempotent via processedTransactions, so retries are safe). Never guesses.
 *
 * Supported Events: INITIAL_PURCHASE, RENEWAL, NON_RENEWING_PURCHASE,
 * CANCELLATION, EXPIRATION, UNCANCELLATION, BILLING_ISSUE, PRODUCT_CHANGE.
 */

import {onRequest} from "firebase-functions/v2/https";
import * as admin from "firebase-admin";
import * as logger from "firebase-functions/logger";
import * as crypto from "crypto";
import {getWebhookConfig} from "./config-flags";
import {PACK_CREDITS} from "./products";

if (!admin.apps.length) {
  admin.initializeApp();
}
const db = admin.firestore();

/**
 * Thrown by granting handlers when the failure is TRANSIENT and a RevenueCat
 * retry could recover the grant (e.g. user doc not written yet, or an unknown
 * product ID we can fix with a deploy inside the retry window). The endpoint
 * returns 500 for these so RevenueCat re-delivers with backoff; the
 * processedTransactions ledger makes redelivery idempotent, so a purchase is
 * NEVER silently lost and NEVER granted twice.
 */
class RetryableWebhookError extends Error {}

/**
 * Constant-time secret comparison over SHA-256 digests (equal-length inputs
 * for timingSafeEqual, and no length information leaks either).
 */
function secretsMatch(provided: string, expected: string): boolean {
  const a = crypto.createHash("sha256").update(provided).digest();
  const b = crypto.createHash("sha256").update(expected).digest();
  return crypto.timingSafeEqual(a, b);
}

// RevenueCat webhook event types
type RevenueCatEventType =
  | "INITIAL_PURCHASE"
  | "RENEWAL"
  | "NON_RENEWING_PURCHASE"
  | "CANCELLATION"
  | "EXPIRATION"
  | "UNCANCELLATION"
  | "BILLING_ISSUE"
  | "PRODUCT_CHANGE"
  | "SUBSCRIBER_ALIAS";

// Product ID → credits mapping. Credit packs come from the shared PACK_CREDITS
// map (App Store + Play ids for 40/15/5) so the webhook and the client top-up
// callable can never disagree. The subscription initial grant is added on top
// for any legacy subscribers still renewing (monthly is removed from the UI).
const PRODUCT_CREDITS: Record<string, number> = {
  ...PACK_CREDITS,
  "outfiti_premium_monthly": 50,
};

// Product ID → plan mapping (subscriptions only). No annual product yet.
const PRODUCT_TO_PLAN: Record<string, "monthly_pro" | "annual_pro"> = {
  "outfiti_premium_monthly": "monthly_pro",
};

interface PlanConfig {
  monthlyCredits: number;
  maxCredits: number;
}

// Must stay in sync with credits.ts PLAN_CONFIG.
const PLAN_CONFIG: Record<string, PlanConfig> = {
  free: {monthlyCredits: 1, maxCredits: 1},
  monthly_pro: {monthlyCredits: 50, maxCredits: 100},
  annual_pro: {monthlyCredits: 50, maxCredits: 100},
};

interface RevenueCatWebhookEvent {
  api_version: string;
  event: {
    id: string;
    type: RevenueCatEventType;
    app_user_id: string; // Firebase UID
    product_id: string;
    period_type?: "NORMAL" | "TRIAL" | "INTRO";
    purchased_at_ms: number;
    expiration_at_ms?: number;
    store: "APP_STORE" | "PLAY_STORE" | "STRIPE" | "PROMOTIONAL";
    environment: "PRODUCTION" | "SANDBOX";
    transaction_id: string;
    original_transaction_id: string;
  };
}

/**
 * Main webhook handler. Receives ALL RevenueCat events and routes them.
 */
export const revenuecatWebhook = onRequest(
  {
    cors: false,
    region: "us-central1",
    secrets: ["REVENUECAT_WEBHOOK_SECRET"],
  },
  async (req, res) => {
    if (req.method === "OPTIONS") {
      res.set("Access-Control-Allow-Origin", "*");
      res.set("Access-Control-Allow-Methods", "POST");
      res.set("Access-Control-Allow-Headers", "Content-Type, Authorization");
      res.status(204).send("");
      return;
    }

    if (req.method !== "POST") {
      logger.warn("RevenueCat webhook received non-POST request", {
        method: req.method,
      });
      res.status(405).send("Method Not Allowed");
      return;
    }

    // Verify webhook authenticity
    const authHeader = req.headers.authorization;
    const webhookSecret = process.env.REVENUECAT_WEBHOOK_SECRET;

    if (!authHeader || !webhookSecret) {
      logger.error("RevenueCat webhook missing auth credentials");
      res.status(401).send("Unauthorized");
      return;
    }

    const providedSecret = authHeader.replace("Bearer ", "").trim();
    if (!secretsMatch(providedSecret, webhookSecret)) {
      logger.error("RevenueCat webhook auth failed");
      res.status(401).send("Unauthorized");
      return;
    }

    // Parse payload
    let webhookData: RevenueCatWebhookEvent;
    try {
      webhookData = req.body as RevenueCatWebhookEvent;
      logger.info("RevenueCat webhook received", {
        eventType: webhookData.event.type,
        userId: webhookData.event.app_user_id,
        productId: webhookData.event.product_id,
        eventId: webhookData.event.id,
        environment: webhookData.event.environment,
      });
    } catch (error) {
      logger.error("Failed to parse RevenueCat webhook payload", {error});
      res.status(400).send("Invalid payload");
      return;
    }

    // ── SHADOW-MODE GATE ──────────────────────────────────────────────────
    let cfg;
    try {
      cfg = await getWebhookConfig();
    } catch (error) {
      // Can't determine state — ask RevenueCat to retry rather than risk a
      // missed or duplicated grant. Idempotency makes retries safe.
      logger.error("webhook: failed to read config/webhook; 500 for retry", {error});
      res.status(500).send("config unavailable");
      return;
    }

    // ── SECURITY: SANDBOX GATE ────────────────────────────────────────────
    // Sandbox purchases (TestFlight, dev builds, RC test events) cost the
    // buyer NOTHING. Granting real credits on them would be a free-credits
    // exploit: any TestFlight user could "buy" packs for free all day. Only
    // allowed when temporarily enabled for cutover testing via
    // config/webhook.allowSandbox.
    if (webhookData.event.environment === "SANDBOX" && !cfg.allowSandbox) {
      logger.info("RevenueCat webhook: SANDBOX event ignored (allowSandbox off)", {
        eventType: webhookData.event.type,
        userId: webhookData.event.app_user_id,
        productId: webhookData.event.product_id,
      });
      res.status(200).json({success: true, sandboxIgnored: true});
      return;
    }

    // RevenueCat anonymous IDs can't be mapped to a Firebase user document.
    // The client always calls Purchases.logIn(firebaseUid) before purchasing,
    // so this should never happen — if it does, log LOUDLY for manual
    // reconciliation (retrying won't help; the id will never match a user).
    if (webhookData.event.app_user_id?.startsWith("$RCAnonymousID:")) {
      logger.error("RevenueCat webhook: anonymous app_user_id — cannot grant. MANUAL RECONCILIATION NEEDED", {
        eventType: webhookData.event.type,
        appUserId: webhookData.event.app_user_id,
        productId: webhookData.event.product_id,
        transactionId: webhookData.event.transaction_id,
      });
      res.status(200).json({success: false, anonymousUser: true});
      return;
    }

    if (!cfg.grantsEnabled) {
      // Rich shadow log so sandbox test purchases are fully verifiable before
      // go-live: product mapping, credit amount, and the transaction id the
      // webhook sees (compare with what the client writes if curious).
      logger.info("RevenueCat webhook SHADOW MODE (grants disabled) — no-op", {
        eventType: webhookData.event.type,
        userId: webhookData.event.app_user_id,
        productId: webhookData.event.product_id,
        wouldGrant: PRODUCT_CREDITS[webhookData.event.product_id] ?? null,
        mapsToPlan: PRODUCT_TO_PLAN[webhookData.event.product_id] ?? null,
        transactionId: webhookData.event.transaction_id,
        originalTransactionId: webhookData.event.original_transaction_id,
        store: webhookData.event.store,
        environment: webhookData.event.environment,
      });
      res.status(200).json({success: true, shadow: true, eventType: webhookData.event.type});
      return;
    }
    // ──────────────────────────────────────────────────────────────────────

    // Route to appropriate handler
    try {
      const eventType = webhookData.event.type;

      switch (eventType) {
      case "INITIAL_PURCHASE":
        await handleInitialPurchase(webhookData);
        break;
      case "RENEWAL":
        await handleRenewal(webhookData);
        break;
      case "NON_RENEWING_PURCHASE":
        await handleNonRenewingPurchase(webhookData);
        break;
      case "CANCELLATION":
        await handleCancellation(webhookData);
        break;
      case "EXPIRATION":
        await handleExpiration(webhookData);
        break;
      case "UNCANCELLATION":
        await handleUncancellation(webhookData);
        break;
      case "BILLING_ISSUE":
        await handleBillingIssue(webhookData);
        break;
      case "PRODUCT_CHANGE":
        await handleProductChange(webhookData);
        break;
      case "SUBSCRIBER_ALIAS":
        logger.info("Subscriber alias event received (no action)", {
          userId: webhookData.event.app_user_id,
        });
        break;
      default:
        logger.warn("Unknown RevenueCat event type", {eventType});
      }

      res.status(200).json({success: true, eventType});
    } catch (error) {
      logger.error("Error processing RevenueCat webhook", {
        error,
        eventType: webhookData.event.type,
        userId: webhookData.event.app_user_id,
      });

      // Transient failures on GRANTING events return 500 so RevenueCat
      // re-delivers (idempotent via processedTransactions) — a paid purchase
      // must never be silently lost.
      if (error instanceof RetryableWebhookError) {
        res.status(500).json({success: false, retryable: true, error: error.message});
        return;
      }

      // Everything else returns 200 to prevent a retry storm on a persistent
      // bug (the event is logged above for manual follow-up).
      res.status(200).json({
        success: false,
        error: error instanceof Error ? error.message : "Unknown error",
      });
    }
  }
);

/** INITIAL_PURCHASE — first subscription or one-time purchase. */
async function handleInitialPurchase(data: RevenueCatWebhookEvent): Promise<void> {
  const {app_user_id, product_id, transaction_id, expiration_at_ms, purchased_at_ms, store} = data.event;

  logger.info("Processing INITIAL_PURCHASE", {
    userId: app_user_id, productId: product_id, transactionId: transaction_id,
  });

  const isSubscription = PRODUCT_TO_PLAN[product_id] !== undefined;

  if (isSubscription) {
    await handleSubscriptionPurchase(
      app_user_id, product_id, transaction_id, purchased_at_ms, expiration_at_ms, store, true
    );
  } else {
    // For consumables, RevenueCat can fire BOTH INITIAL_PURCHASE AND
    // NON_RENEWING_PURCHASE on the first buy (notably iOS). Handling both would
    // double-grant. NON_RENEWING_PURCHASE is the single canonical handler.
    logger.info("Skipping INITIAL_PURCHASE for consumable; NON_RENEWING_PURCHASE handles it", {
      userId: app_user_id, productId: product_id, transactionId: transaction_id,
    });
  }
}

/** RENEWAL — subscription renews successfully. */
async function handleRenewal(data: RevenueCatWebhookEvent): Promise<void> {
  const {app_user_id, product_id, transaction_id, expiration_at_ms, purchased_at_ms, store} = data.event;
  logger.info("Processing RENEWAL", {userId: app_user_id, productId: product_id, transactionId: transaction_id});
  await handleSubscriptionPurchase(
    app_user_id, product_id, transaction_id, purchased_at_ms, expiration_at_ms, store, false
  );
}

/** NON_RENEWING_PURCHASE — consumable one-time purchases (credit packs). */
async function handleNonRenewingPurchase(data: RevenueCatWebhookEvent): Promise<void> {
  const {app_user_id, product_id, transaction_id, purchased_at_ms, store} = data.event;
  logger.info("Processing NON_RENEWING_PURCHASE", {
    userId: app_user_id, productId: product_id, transactionId: transaction_id,
  });
  await handleCreditPurchase(app_user_id, product_id, transaction_id, purchased_at_ms, store);
}

/** CANCELLATION — user cancels; still active until expiration. */
async function handleCancellation(data: RevenueCatWebhookEvent): Promise<void> {
  const {app_user_id, product_id, expiration_at_ms} = data.event;
  logger.info("Processing CANCELLATION", {userId: app_user_id, productId: product_id});

  const subscriptionRef = db.collection("subscriptions").doc(app_user_id);
  await db.runTransaction(async (transaction) => {
    const subscriptionDoc = await transaction.get(subscriptionRef);
    if (!subscriptionDoc.exists) {
      logger.warn("Subscription doc not found for cancellation", {userId: app_user_id});
      return;
    }
    transaction.update(subscriptionRef, {
      status: "cancelled",
      cancelledAt: admin.firestore.FieldValue.serverTimestamp(),
    });
    logger.info("Subscription marked cancelled", {
      userId: app_user_id,
      expiresAt: expiration_at_ms ? new Date(expiration_at_ms).toISOString() : "unknown",
    });
  });
}

/** EXPIRATION — subscription expired; downgrade to free (preserve credits). */
async function handleExpiration(data: RevenueCatWebhookEvent): Promise<void> {
  const {app_user_id, product_id, expiration_at_ms} = data.event;
  logger.info("Processing EXPIRATION", {
    userId: app_user_id, productId: product_id,
    expiredAt: expiration_at_ms ? new Date(expiration_at_ms).toISOString() : "unknown",
  });

  const userRef = db.collection("users").doc(app_user_id);
  const subscriptionRef = db.collection("subscriptions").doc(app_user_id);

  await db.runTransaction(async (transaction) => {
    const userDoc = await transaction.get(userRef);
    const subscriptionDoc = await transaction.get(subscriptionRef);
    if (!userDoc.exists) {
      logger.warn("User doc not found for expiration", {userId: app_user_id});
      return;
    }
    const currentCredits = (userDoc.data()?.credits as number) || 0;

    // Downgrade to free. Do NOT reduce credits — purchased credits are preserved;
    // only the cap on future free grants changes.
    transaction.update(userRef, {plan: "free", maxCredits: PLAN_CONFIG.free.maxCredits});

    if (subscriptionDoc.exists) {
      transaction.update(subscriptionRef, {
        status: "expired",
        expiredAt: admin.firestore.FieldValue.serverTimestamp(),
      });
    }
    logger.info("User downgraded to free", {userId: app_user_id, preservedCredits: currentCredits});
  });
}

/** UNCANCELLATION — user re-enabled auto-renew. */
async function handleUncancellation(data: RevenueCatWebhookEvent): Promise<void> {
  const {app_user_id, product_id} = data.event;
  logger.info("Processing UNCANCELLATION", {userId: app_user_id, productId: product_id});

  const subscriptionRef = db.collection("subscriptions").doc(app_user_id);
  await db.runTransaction(async (transaction) => {
    const subscriptionDoc = await transaction.get(subscriptionRef);
    if (!subscriptionDoc.exists) {
      logger.warn("Subscription doc not found for uncancellation", {userId: app_user_id});
      return;
    }
    transaction.update(subscriptionRef, {
      status: "active",
      uncancelledAt: admin.firestore.FieldValue.serverTimestamp(),
    });
    logger.info("Subscription reactivated", {userId: app_user_id});
  });
}

/** BILLING_ISSUE — payment problem. */
async function handleBillingIssue(data: RevenueCatWebhookEvent): Promise<void> {
  const {app_user_id, product_id} = data.event;
  logger.warn("Processing BILLING_ISSUE", {userId: app_user_id, productId: product_id});

  const subscriptionRef = db.collection("subscriptions").doc(app_user_id);
  await db.runTransaction(async (transaction) => {
    const subscriptionDoc = await transaction.get(subscriptionRef);
    if (!subscriptionDoc.exists) {
      logger.warn("Subscription doc not found for billing issue", {userId: app_user_id});
      return;
    }
    transaction.update(subscriptionRef, {
      status: "billing_issue",
      billingIssueAt: admin.firestore.FieldValue.serverTimestamp(),
    });
    logger.info("Subscription marked billing_issue", {userId: app_user_id});
  });
}

/** PRODUCT_CHANGE — user changed subscription plan. */
async function handleProductChange(data: RevenueCatWebhookEvent): Promise<void> {
  const {app_user_id, product_id, expiration_at_ms, purchased_at_ms, store} = data.event;
  logger.info("Processing PRODUCT_CHANGE", {userId: app_user_id, newProductId: product_id});
  await handleSubscriptionPurchase(
    app_user_id, product_id, data.event.transaction_id, purchased_at_ms, expiration_at_ms, store, false
  );
}

/** Subscription purchase (INITIAL_PURCHASE, RENEWAL, PRODUCT_CHANGE). */
async function handleSubscriptionPurchase(
  userId: string,
  productId: string,
  transactionId: string,
  purchasedAtMs: number,
  expirationAtMs: number | undefined,
  store: string,
  isInitial: boolean
): Promise<void> {
  const plan = PRODUCT_TO_PLAN[productId];
  if (!plan) {
    // Unknown product on a PAID event: retryable — a missing mapping can be
    // fixed with a deploy inside RevenueCat's retry window, recovering the grant.
    logger.error("Unknown subscription product ID — returning retryable", {productId});
    throw new RetryableWebhookError(`unknown subscription product: ${productId}`);
  }
  if (!transactionId || typeof transactionId !== "string") {
    logger.error("Subscription event missing transaction_id — cannot process idempotently", {
      userId, productId,
    });
    return; // nothing safe to key idempotency on; logged for manual follow-up
  }

  const planConfig = PLAN_CONFIG[plan];
  const userRef = db.collection("users").doc(userId);
  const subscriptionRef = db.collection("subscriptions").doc(userId);
  const transactionRef = db.collection("processedTransactions").doc(transactionId);

  await db.runTransaction(async (transaction) => {
    const userDoc = await transaction.get(userRef);
    const subscriptionDoc = await transaction.get(subscriptionRef);
    const transactionDoc = await transaction.get(transactionRef);

    // Idempotency: same transaction never processed twice.
    if (transactionDoc.exists) {
      logger.warn("Subscription transaction already processed (duplicate webhook)", {
        userId, transactionId, productId,
      });
      return;
    }
    if (!userDoc.exists) {
      // Retryable: the user doc may simply not be written yet (signup race).
      // RevenueCat redelivery + the processedTransactions ledger recover this
      // without ever double-granting.
      logger.error("User document not found for subscription — returning retryable", {userId});
      throw new RetryableWebhookError(`user doc missing: ${userId}`);
    }

    const currentCredits = (userDoc.data()?.credits as number) || 0;

    let creditsToAdd = 0;
    if (isInitial) {
      creditsToAdd = PRODUCT_CREDITS[productId] || planConfig.monthlyCredits;
    } else {
      const wouldHaveCredits = currentCredits + planConfig.monthlyCredits;
      creditsToAdd = wouldHaveCredits <= planConfig.maxCredits ?
        planConfig.monthlyCredits :
        Math.max(0, planConfig.maxCredits - currentCredits);
    }

    const newCredits = Math.min(currentCredits + creditsToAdd, planConfig.maxCredits);

    transaction.update(userRef, {
      plan,
      credits: newCredits,
      maxCredits: planConfig.maxCredits,
    });

    const subscriptionData = {
      uid: userId,
      productId,
      plan,
      purchaseDate: admin.firestore.Timestamp.fromMillis(purchasedAtMs),
      expiresDate: expirationAtMs ? admin.firestore.Timestamp.fromMillis(expirationAtMs) : null,
      originalTransactionId: transactionId,
      lastCreditGrant: admin.firestore.FieldValue.serverTimestamp(),
      status: "active",
      store,
    };
    if (subscriptionDoc.exists) {
      transaction.update(subscriptionRef, subscriptionData);
    } else {
      transaction.set(subscriptionRef, subscriptionData);
    }

    transaction.set(transactionRef, {
      uid: userId,
      productId,
      transactionId,
      creditsGranted: creditsToAdd,
      processedAt: admin.firestore.FieldValue.serverTimestamp(),
      purchasedAt: admin.firestore.Timestamp.fromMillis(purchasedAtMs),
      store,
      source: "revenuecat_webhook",
      eventType: isInitial ? "INITIAL_PURCHASE" : "RENEWAL",
    });

    logger.info("Subscription processed", {userId, plan, creditsAdded: creditsToAdd, newBalance: newCredits, isInitial});
  });
}

/** One-time credit purchase (consumable). Uncapped — purchased credits stack. */
async function handleCreditPurchase(
  userId: string,
  productId: string,
  transactionId: string,
  purchasedAtMs: number,
  store: string
): Promise<void> {
  const creditsToAdd = PRODUCT_CREDITS[productId];
  if (!creditsToAdd) {
    // Unknown product on a PAID event: retryable — a missing mapping can be
    // fixed with a deploy inside RevenueCat's retry window, recovering the grant.
    logger.error("Unknown credit product ID — returning retryable", {productId});
    throw new RetryableWebhookError(`unknown credit product: ${productId}`);
  }
  if (!transactionId || typeof transactionId !== "string") {
    logger.error("Credit purchase missing transaction_id — cannot process idempotently", {
      userId, productId,
    });
    return; // nothing safe to key idempotency on; logged for manual follow-up
  }

  const userRef = db.collection("users").doc(userId);
  const transactionRef = db.collection("processedTransactions").doc(transactionId);

  await db.runTransaction(async (transaction) => {
    const userDoc = await transaction.get(userRef);
    const transactionDoc = await transaction.get(transactionRef);

    // Idempotency: this is the key that makes it safe to coexist with the
    // client-side top-up path — both write processedTransactions/{transactionId}.
    if (transactionDoc.exists) {
      logger.warn("Transaction already processed (duplicate webhook)", {userId, transactionId});
      return;
    }
    if (!userDoc.exists) {
      // Retryable: the user doc may simply not be written yet (signup race).
      logger.error("User document not found for credit purchase — returning retryable", {userId});
      throw new RetryableWebhookError(`user doc missing: ${userId}`);
    }

    const currentCredits = (userDoc.data()?.credits as number) || 0;
    const newCredits = currentCredits + creditsToAdd;

    // NOT capped — purchased credits can exceed maxCredits.
    transaction.update(userRef, {credits: newCredits});

    transaction.set(transactionRef, {
      uid: userId,
      productId,
      transactionId,
      creditsGranted: creditsToAdd,
      processedAt: admin.firestore.FieldValue.serverTimestamp(),
      purchasedAt: admin.firestore.Timestamp.fromMillis(purchasedAtMs),
      store,
      source: "revenuecat_webhook",
    });

    logger.info("Credit purchase processed", {userId, productId, creditsAdded: creditsToAdd, newBalance: newCredits, transactionId});
  });
}
