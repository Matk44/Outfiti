// Builds a "🔥 Most Tried" featured collection from the top style_stats and
// places it first in the picker (above Just Dropped). Reuses the bundled
// preview assets stored on each stat doc — no image generation needed.
// Ported from HairAI.
//
// Run from the functions/ directory:  node seed-most-tried.js
const admin = require('firebase-admin');
admin.initializeApp({
  projectId: 'outfiti-444',
  storageBucket: 'outfiti-444.firebasestorage.app',
});
const db = admin.firestore();

(async () => {
  const snap = await db
    .collection('style_stats')
    .orderBy('total', 'desc')
    .limit(5)
    .get();

  const styles = [];
  snap.docs.forEach((d, i) => {
    const x = d.data();
    if (!x.name || !x.prompt || !x.previewImage) return;
    styles.push({
      name: x.name,
      prompt: x.prompt,
      // App reads `previewImageUrl`; value is a bundled asset path here, which
      // _StyleCard renders via Image.asset (it's not an http URL).
      previewImageUrl: x.previewImage,
      badge: i === 0 ? '#1' : '🔥',
    });
  });

  if (styles.length === 0) throw new Error('No usable style_stats data.');

  await db.collection('featured_collections').doc('most-tried-weekly').set({
    title: 'Most Tried',
    emoji: '🔥',
    sortOrder: 0, // first in the row
    active: true,
    styles,
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
  });

  // Make sure the kill switch is on so the row actually shows.
  await db.collection('config').doc('featured').set(
    { enabled: true },
    { merge: true },
  );

  console.log('Most Tried seeded:', styles.map((s) => `${s.badge} ${s.name}`).join(', '));
  process.exit(0);
})().catch((e) => {
  console.error('Seed failed:', e);
  process.exit(1);
});
