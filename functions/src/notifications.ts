/**
 * Weekly "Most Tried" notification + in-app row refresh.
 *
 * Once a week it: aggregates the top outfits from `style_stats` (populated by
 * the app's per-generation `_trackStyleUsage`), refreshes the in-app
 * "🔥 Most Tried" featured row (ranked #1–#5), sends ONE social-proof push to
 * every collected FCM token, then RESETS the counter so next week starts fresh.
 * Fully hands-off — gives users new "most tried" data every week.
 *
 * SAFE BY DEFAULT: nothing sends unless `config/notification.mostTriedEnabled
 * === true`, so deploying this is inert until you flip it on. Trigger an ad-hoc
 * run anytime via "Force run" on the Cloud Scheduler job.
 */
import { onSchedule } from 'firebase-functions/v2/scheduler';
import * as admin from 'firebase-admin';

if (!admin.apps.length) {
  admin.initializeApp();
}

const db = admin.firestore();

// Token errors that mean the token is permanently dead → safe to delete.
const PRUNE_ERROR_CODES = new Set([
  'messaging/registration-token-not-registered',
  'messaging/invalid-registration-token',
  'messaging/invalid-argument',
]);

/**
 * Sends one notification to every collected FCM token. Batches in 500s (the FCM
 * multicast cap) and prunes permanently-dead tokens.
 */
async function sendToAllTokens(title: string, body: string, type: string): Promise<void> {
  const tokensSnap = await db.collection('fcmTokens').get();
  const entries: { uid: string; token: string }[] = [];
  for (const doc of tokensSnap.docs) {
    const token = doc.data().token;
    if (typeof token === 'string' && token.length > 0) {
      entries.push({ uid: doc.id, token });
    }
  }

  if (entries.length === 0) {
    console.warn('No FCM tokens to send to.');
    return;
  }

  let sent = 0;
  let failed = 0;
  const toPrune: string[] = [];

  for (let i = 0; i < entries.length; i += 500) {
    const chunk = entries.slice(i, i + 500);
    const resp = await admin.messaging().sendEachForMulticast({
      tokens: chunk.map((e) => e.token),
      notification: { title, body },
      data: { type },
      // Custom harp chime on both platforms. Android plays the channel's sound
      // (set at channel creation); iOS needs the sound named explicitly here —
      // the Admin SDK can set it, the Firebase Console cannot. 'harp_strum.wav'
      // must be bundled in the iOS app (Runner target / Copy Bundle Resources).
      android: { notification: { channelId: 'drops', sound: 'harp_strum' } },
      apns: { payload: { aps: { sound: 'harp_strum.wav' } } },
    });
    sent += resp.successCount;
    failed += resp.failureCount;
    resp.responses.forEach((r, idx) => {
      if (!r.success && PRUNE_ERROR_CODES.has(r.error?.code || '')) {
        toPrune.push(chunk[idx].uid);
      }
    });
  }

  // Prune dead tokens (Firestore batch caps at 500 writes).
  let pruned = 0;
  for (let i = 0; i < toPrune.length; i += 400) {
    const batch = db.batch();
    for (const uid of toPrune.slice(i, i + 400)) {
      batch.delete(db.collection('fcmTokens').doc(uid));
    }
    await batch.commit();
    pruned += Math.min(400, toPrune.length - i);
  }

  console.log(`Push "${title}" → ${sent} delivered, ${failed} failed, ${pruned} pruned.`);
}

/**
 * Aggregate the week's top outfits, refresh the in-app "Most Tried" row, send a
 * social-proof push, then reset the weekly counter.
 */
async function aggregateAndSendMostTried(): Promise<void> {
  const cfgSnap = await db.collection('config').doc('notification').get();
  const cfg = cfgSnap.data() || {};
  if (cfg.mostTriedEnabled !== true) {
    console.log('Most Tried skipped (config/notification.mostTriedEnabled is not true).');
    return;
  }

  // Optional one-off pause: skip runs before `skipUntil`, then auto-resume.
  const skipUntil = cfg.skipUntil;
  if (skipUntil && typeof skipUntil.toMillis === 'function' && Date.now() < skipUntil.toMillis()) {
    console.log(`Most Tried paused until ${skipUntil.toDate().toISOString()}.`);
    return;
  }

  // Top 5 by usage this week.
  const snap = await db
    .collection('style_stats')
    .orderBy('total', 'desc')
    .limit(5)
    .get();

  const ranked: FirebaseFirestore.DocumentData[] = [];
  snap.docs.forEach((d) => {
    const x = d.data();
    if (x.name && x.prompt && x.previewImage) ranked.push(x);
  });

  // Don't publish/send a weak "Most Tried" on a low-data week.
  if (ranked.length < 3) {
    console.log(`Most Tried skipped: only ${ranked.length} outfits tracked this week.`);
    return;
  }

  // Refresh the in-app row, ranked #1–#5. `previewImageUrl` is what the app
  // reads; a bundled asset path is rendered via Image.asset (not http).
  const styles = ranked.map((x, i) => ({
    name: x.name,
    prompt: x.prompt,
    previewImageUrl: x.previewImage,
    badge: `#${i + 1}`,
  }));

  await db.collection('featured_collections').doc('most-tried-weekly').set({
    title: 'Most Tried',
    emoji: '🔥',
    sortOrder: 0, // first in the picker row
    active: true,
    styles,
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
  });

  // Make sure the featured kill-switch is on so the row actually shows.
  await db.collection('config').doc('featured').set({ enabled: true }, { merge: true });

  // Social-proof push referencing the actual #1.
  const top = ranked[0].name as string;
  await sendToAllTokens(
    `🔥 Everyone's trying the ${top}`,
    `It's the #1 most-tried outfit this week — tap to see it on you 👗`,
    'most_tried'
  );

  // Reset the counter so next week's ranking is fresh.
  const allStats = await db.collection('style_stats').get();
  for (let i = 0; i < allStats.docs.length; i += 400) {
    const batch = db.batch();
    allStats.docs.slice(i, i + 400).forEach((d) => batch.delete(d.ref));
    await batch.commit();
  }
  console.log(`Most Tried sent (#1 ${top}); reset ${allStats.size} style_stats docs.`);
}

export const sendWeeklyMostTried = onSchedule(
  {
    // Thursday 19:00 US Eastern — pre-weekend intent, strong open/spend window.
    // timeZone handles DST automatically. retryCount 0 so a partial run never
    // double-sends to tokens that already succeeded.
    schedule: '0 19 * * 4',
    timeZone: 'America/New_York',
    retryCount: 0,
    memory: '512MiB',
  },
  async () => {
    await aggregateAndSendMostTried();
  }
);
