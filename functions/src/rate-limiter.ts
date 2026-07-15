/**
 * Rate Limiting Utility for AI Image Generation
 *
 * SECURITY: All rate limiting is enforced server-side in Cloud Functions.
 * This module provides atomic operations to:
 * - Enforce minimum time between generation attempts
 * - Limit each user to one paid API request at a time
 * - Enforce hard hourly and daily attempt ceilings
 * - Reserve credits before the paid API call and refund on failure
 *
 * Firestore Schema (users/{uid}):
 * - lastGenerationRequestAt: Timestamp - Last generation attempt time
 * - activeGenerations: number - Count of currently running generations
 * - generationLeaseUntil: Timestamp - Automatic recovery for timed-out calls
 * - generationWindowStartedAt / generationCountInWindow: hourly fixed window
 * - generationDay / generationCountToday: UTC daily fixed window
 * - credits: number - User's available style credits
 */

import * as admin from 'firebase-admin';
import { HttpsError } from 'firebase-functions/v2/https';

// Initialize Firebase Admin if not already initialized
if (!admin.apps.length) {
  admin.initializeApp();
}

const db = admin.firestore();

// ============================================================
// CONFIGURATION
// ============================================================

/** Minimum seconds between generation requests (cooldown period) */
const MIN_GENERATION_INTERVAL_SECONDS = 20;

/** Maximum concurrent generations allowed per user */
const MAX_CONCURRENT_GENERATIONS = 1;

/** Hard caps count attempts, not only successes, because failed upstream calls can still cost money. */
const MAX_GENERATION_ATTEMPTS_PER_HOUR = 50;
const MAX_GENERATION_ATTEMPTS_PER_DAY = 100;

/** Project-wide circuit breaker against abuse spread across many accounts. */
const MAX_GLOBAL_GENERATION_ATTEMPTS_PER_HOUR = 500;
const MAX_GLOBAL_GENERATION_ATTEMPTS_PER_DAY = 5000;

/** Slightly longer than the 5 minute generation function timeout. */
const GENERATION_LEASE_SECONDS = 360;

// ============================================================
// TYPES
// ============================================================

export interface RateLimitResult {
  /** Whether the user passed rate limit checks */
  allowed: boolean;
  /** Error message if not allowed */
  errorMessage?: string;
  /** Error code for client handling */
  errorCode?:
    | 'cooldown'
    | 'concurrent_limit'
    | 'hourly_limit'
    | 'daily_limit'
    | 'global_hourly_limit'
    | 'global_daily_limit'
    | 'insufficient_credits';
  /** Seconds until next allowed generation (for cooldown) */
  retryAfterSeconds?: number;
}

export interface GenerationContext {
  /** User's Firebase Auth UID */
  uid: string;
  /** Number of credits to consume (usually 1) */
  creditsToConsume: number;
  /** Reference to user document */
  userRef: admin.firestore.DocumentReference;
}

// ============================================================
// RATE LIMIT CHECK & ACQUIRE SLOT
// ============================================================

/**
 * Check rate limits and acquire a generation slot atomically.
 *
 * This function performs the following in a Firestore transaction:
 * 1. Check the account/region and request cooldown
 * 2. Enforce one active generation plus hourly/daily ceilings
 * 3. Check and reserve the required credits
 * 4. Acquire a time-limited generation lease
 *
 * IMPORTANT: Caller MUST call releaseGenerationSlot() after generation completes
 * (success or failure) to decrement the counter and prevent stuck state.
 *
 * @param uid - User's Firebase Auth UID
 * @param creditsRequired - Number of credits needed (usually 1)
 * @returns GenerationContext if allowed, throws HttpsError if rate limited
 */
export async function acquireGenerationSlot(
  uid: string,
  creditsRequired: number = 1
): Promise<GenerationContext> {
  const userRef = db.collection('users').doc(uid);
  const globalUsageRef = db.collection('system').doc('generationUsage');

  try {
    await db.runTransaction(async (transaction) => {
      const userDoc = await transaction.get(userRef);
      const globalUsageDoc = await transaction.get(globalUsageRef);

      if (!userDoc.exists) {
        throw new HttpsError(
          'not-found',
          'User profile not found. Please try signing out and back in.'
        );
      }

      const userData = userDoc.data()!;
      const now = admin.firestore.Timestamp.now();
      const currentCredits = userData.credits ?? 0;
      const activeGenerations = userData.activeGenerations ?? 0;
      const lastGenerationRequestAt = (
        userData.lastGenerationRequestAt ?? userData.lastGenerationAt
      ) as admin.firestore.Timestamp | undefined;
      const generationLeaseUntil = userData.generationLeaseUntil as
        | admin.firestore.Timestamp
        | undefined;

      if (userData.blocked === true) {
        throw new HttpsError(
          'permission-denied',
          'Outfit generation is not available for this account.',
          { errorCode: 'region_blocked' }
        );
      }

      // --------------------------------------------------------
      // CHECK 1: Cooldown period (minimum time between generations)
      // --------------------------------------------------------
      if (lastGenerationRequestAt) {
        const elapsedSeconds = (now.toMillis() - lastGenerationRequestAt.toMillis()) / 1000;
        const remainingCooldown = Math.ceil(MIN_GENERATION_INTERVAL_SECONDS - elapsedSeconds);

        if (elapsedSeconds < MIN_GENERATION_INTERVAL_SECONDS) {
          console.log(
            `Rate limit: User ${uid} cooldown not elapsed. ` +
            `Elapsed: ${elapsedSeconds.toFixed(1)}s, Required: ${MIN_GENERATION_INTERVAL_SECONDS}s`
          );
          throw new HttpsError(
            'resource-exhausted',
            `Please wait a moment before generating again`,
            { errorCode: 'cooldown', retryAfterSeconds: remainingCooldown }
          );
        }
      }

      // --------------------------------------------------------
      // CHECK 2: Concurrent generation limit
      // --------------------------------------------------------
      const hasActiveLease = generationLeaseUntil
        ? generationLeaseUntil.toMillis() > now.toMillis()
        : activeGenerations > 0;

      if (activeGenerations >= MAX_CONCURRENT_GENERATIONS && hasActiveLease) {
        console.log(
          `Rate limit: User ${uid} has ${activeGenerations} active generations (max: ${MAX_CONCURRENT_GENERATIONS})`
        );
        throw new HttpsError(
          'resource-exhausted',
          'Too many requests in progress',
          { errorCode: 'concurrent_limit' }
        );
      }

      // --------------------------------------------------------
      // CHECK 3: Hourly and daily hard spend ceilings
      // --------------------------------------------------------
      let hourlyWindowStart = userData.generationWindowStartedAt as
        | admin.firestore.Timestamp
        | undefined;
      let hourlyCount = Number.isInteger(userData.generationCountInWindow)
        ? Math.max(0, userData.generationCountInWindow)
        : 0;

      if (
        !hourlyWindowStart ||
        now.toMillis() - hourlyWindowStart.toMillis() >= 60 * 60 * 1000
      ) {
        hourlyWindowStart = now;
        hourlyCount = 0;
      }

      if (hourlyCount >= MAX_GENERATION_ATTEMPTS_PER_HOUR) {
        const retryAfterSeconds = Math.max(
          1,
          Math.ceil(
            (hourlyWindowStart.toMillis() + 60 * 60 * 1000 - now.toMillis()) / 1000
          )
        );
        throw new HttpsError(
          'resource-exhausted',
          'Hourly generation limit reached. Please try again later.',
          { errorCode: 'hourly_limit', retryAfterSeconds }
        );
      }

      const currentUtcDay = new Date(now.toMillis()).toISOString().slice(0, 10);
      const storedUtcDay = typeof userData.generationDay === 'string'
        ? userData.generationDay
        : '';
      const dailyCount = storedUtcDay === currentUtcDay && Number.isInteger(userData.generationCountToday)
        ? Math.max(0, userData.generationCountToday)
        : 0;

      if (dailyCount >= MAX_GENERATION_ATTEMPTS_PER_DAY) {
        const nextUtcDay = Date.parse(`${currentUtcDay}T00:00:00.000Z`) + 24 * 60 * 60 * 1000;
        const retryAfterSeconds = Math.max(1, Math.ceil((nextUtcDay - now.toMillis()) / 1000));
        throw new HttpsError(
          'resource-exhausted',
          'Daily generation limit reached. Please try again tomorrow.',
          { errorCode: 'daily_limit', retryAfterSeconds }
        );
      }

      // --------------------------------------------------------
      // CHECK 4: Project-wide circuit breaker
      // --------------------------------------------------------
      const globalData = globalUsageDoc.data() ?? {};
      let globalHourlyWindowStart = globalData.hourlyWindowStartedAt as
        | admin.firestore.Timestamp
        | undefined;
      let globalHourlyCount = Number.isInteger(globalData.hourlyCount)
        ? Math.max(0, globalData.hourlyCount)
        : 0;

      if (
        !globalHourlyWindowStart ||
        now.toMillis() - globalHourlyWindowStart.toMillis() >= 60 * 60 * 1000
      ) {
        globalHourlyWindowStart = now;
        globalHourlyCount = 0;
      }

      if (globalHourlyCount >= MAX_GLOBAL_GENERATION_ATTEMPTS_PER_HOUR) {
        const retryAfterSeconds = Math.max(
          1,
          Math.ceil(
            (globalHourlyWindowStart.toMillis() + 60 * 60 * 1000 - now.toMillis()) / 1000
          )
        );
        console.error('Global hourly generation circuit breaker activated');
        throw new HttpsError(
          'resource-exhausted',
          'Generation is temporarily busy. Please try again later.',
          { errorCode: 'global_hourly_limit', retryAfterSeconds }
        );
      }

      const globalDay = typeof globalData.day === 'string' ? globalData.day : '';
      const globalDailyCount = globalDay === currentUtcDay && Number.isInteger(globalData.dailyCount)
        ? Math.max(0, globalData.dailyCount)
        : 0;

      if (globalDailyCount >= MAX_GLOBAL_GENERATION_ATTEMPTS_PER_DAY) {
        const nextUtcDay = Date.parse(`${currentUtcDay}T00:00:00.000Z`) + 24 * 60 * 60 * 1000;
        const retryAfterSeconds = Math.max(1, Math.ceil((nextUtcDay - now.toMillis()) / 1000));
        console.error('Global daily generation circuit breaker activated');
        throw new HttpsError(
          'resource-exhausted',
          'Today’s generation capacity has been reached. Please try again tomorrow.',
          { errorCode: 'global_daily_limit', retryAfterSeconds }
        );
      }

      // --------------------------------------------------------
      // CHECK 5: Credit availability
      // --------------------------------------------------------
      if (currentCredits < creditsRequired) {
        console.log(
          `Rate limit: User ${uid} has ${currentCredits} credits, needs ${creditsRequired}`
        );
        throw new HttpsError(
          'resource-exhausted',
          `Insufficient credits. You have ${currentCredits} credits but need ${creditsRequired}.`,
          { errorCode: 'insufficient_credits', currentCredits }
        );
      }

      // --------------------------------------------------------
      // ALL CHECKS PASSED: Acquire generation slot
      // --------------------------------------------------------
      // Reserve the credit BEFORE calling the paid upstream API. This closes the
      // race where several concurrent calls could all observe the same credit.
      // A failed generation is refunded by releaseGenerationSlot().
      transaction.update(userRef, {
        activeGenerations: 1,
        generationLeaseUntil: admin.firestore.Timestamp.fromMillis(
          now.toMillis() + GENERATION_LEASE_SECONDS * 1000
        ),
        lastGenerationRequestAt: now,
        generationWindowStartedAt: hourlyWindowStart,
        generationCountInWindow: hourlyCount + 1,
        generationDay: currentUtcDay,
        generationCountToday: dailyCount + 1,
        credits: currentCredits - creditsRequired,
      });
      transaction.set(
        globalUsageRef,
        {
          hourlyWindowStartedAt: globalHourlyWindowStart,
          hourlyCount: globalHourlyCount + 1,
          day: currentUtcDay,
          dailyCount: globalDailyCount + 1,
          updatedAt: now,
        },
        { merge: true }
      );

      console.log(
        `Rate limit: User ${uid} acquired generation slot. ` +
        `Active: 1/${MAX_CONCURRENT_GENERATIONS}, ` +
        `hourly: ${hourlyCount + 1}/${MAX_GENERATION_ATTEMPTS_PER_HOUR}, ` +
        `daily: ${dailyCount + 1}/${MAX_GENERATION_ATTEMPTS_PER_DAY}, ` +
        `global hourly: ${globalHourlyCount + 1}/${MAX_GLOBAL_GENERATION_ATTEMPTS_PER_HOUR}, ` +
        `global daily: ${globalDailyCount + 1}/${MAX_GLOBAL_GENERATION_ATTEMPTS_PER_DAY}`
      );
    });

    return {
      uid,
      creditsToConsume: creditsRequired,
      userRef,
    };
  } catch (error) {
    if (error instanceof HttpsError) {
      throw error;
    }
    console.error(`Error acquiring generation slot for user ${uid}:`, error);
    throw new HttpsError('internal', 'Failed to process request. Please try again.');
  }
}

// ============================================================
// RELEASE GENERATION SLOT
// ============================================================

/**
 * Release a generation slot after generation completes.
 *
 * This MUST be called after generation completes (success or failure)
 * to decrement the activeGenerations counter and prevent stuck state.
 *
 * @param context - The GenerationContext returned by acquireGenerationSlot
 * @param success - Whether the generation was successful
 */
export async function releaseGenerationSlot(
  context: GenerationContext,
  success: boolean
): Promise<{ remainingCredits?: number }> {
  const { uid, creditsToConsume, userRef } = context;

  try {
    const result = await db.runTransaction(async (transaction) => {
      const userDoc = await transaction.get(userRef);

      if (!userDoc.exists) {
        // User was deleted? Just log and continue
        console.warn(`User ${uid} document not found when releasing slot`);
        return { remainingCredits: undefined };
      }

      const userData = userDoc.data()!;
      const currentCredits = userData.credits ?? 0;
      const activeGenerations = userData.activeGenerations ?? 0;

      // Credits were reserved before the API request. Refund only on failure.
      const newCredits = success
        ? currentCredits
        : currentCredits + creditsToConsume;

      // Update atomically
      const updateData: Record<string, unknown> = {
        activeGenerations: Math.max(0, activeGenerations - 1),
        generationLeaseUntil: admin.firestore.FieldValue.delete(),
      };

      if (success) {
        // Only update credits and lastGenerationAt on success
        updateData.lastGenerationAt = admin.firestore.Timestamp.now();
        console.log(
          `Generation success: User ${uid} kept ${creditsToConsume} reserved credit(s). ` +
          `Remaining: ${newCredits}`
        );
      } else {
        updateData.credits = newCredits;
        console.log(
          `Generation failed: User ${uid} refunded ${creditsToConsume} credit(s). ` +
          `Balance: ${newCredits}`
        );
      }

      transaction.update(userRef, updateData);

      return { remainingCredits: newCredits };
    });

    return result;
  } catch (error) {
    // Log error but don't throw - we don't want to mask the original error
    console.error(
      `Error releasing generation slot for user ${uid}:`,
      error
    );
    return { remainingCredits: undefined };
  }
}

// ============================================================
// WRAPPER FOR SAFE GENERATION EXECUTION
// ============================================================

/**
 * Execute a generation function with rate limiting and credit protection.
 *
 * This wrapper handles:
 * 1. Acquiring a generation slot (with all rate limit checks)
 * 2. Executing the provided generation function
 * 3. Releasing the slot and consuming credits only on success
 * 4. Ensuring the slot is always released (even on error)
 *
 * @param uid - User's Firebase Auth UID
 * @param creditsRequired - Number of credits to consume on success
 * @param generationFn - The actual generation function to execute
 * @returns The result of the generation function
 *
 * @example
 * ```typescript
 * const result = await executeWithRateLimiting(
 *   request.auth.uid,
 *   1, // 1 credit
 *   async () => {
 *     // Your actual AI generation logic here
 *     const response = await callAIApi(...);
 *     return { imageBase64: response.image };
 *   }
 * );
 * ```
 */
export async function executeWithRateLimiting<T>(
  uid: string,
  creditsRequired: number,
  generationFn: () => Promise<T>
): Promise<T & { remainingCredits?: number }> {
  // Step 1: Acquire generation slot (throws HttpsError if rate limited)
  const context = await acquireGenerationSlot(uid, creditsRequired);

  let success = false;
  let result: T | undefined;
  let caughtError: Error | undefined;

  try {
    // Step 2: Execute the actual generation
    result = await generationFn();
    success = true;
  } catch (error) {
    // Capture the error to rethrow after releasing the slot
    caughtError = error instanceof Error ? error : new Error(String(error));
    success = false;
  }

  // Step 3: Always release the slot (success or failure)
  const releaseResult = await releaseGenerationSlot(context, success);

  // If generation failed, rethrow the original error
  if (caughtError) {
    throw caughtError;
  }

  // If we have a result and success, attach remaining credits
  if (success && result !== undefined) {
    (result as T & { remainingCredits?: number }).remainingCredits =
      releaseResult.remainingCredits;
  }

  return result as T & { remainingCredits?: number };
}

// ============================================================
// UTILITY: RESET STUCK COUNTERS (Admin use only)
// ============================================================

/**
 * Reset activeGenerations counter for a user.
 *
 * This should only be used by admin functions to fix stuck counters
 * (e.g., if a Cloud Function times out without releasing the slot).
 *
 * In production, consider running a scheduled function to detect and
 * reset counters that have been stuck for too long.
 *
 * @param uid - User's Firebase Auth UID
 */
export async function resetActiveGenerations(uid: string): Promise<void> {
  const userRef = db.collection('users').doc(uid);

  await userRef.update({
    activeGenerations: 0,
  });

  console.log(`Admin: Reset activeGenerations for user ${uid}`);
}
