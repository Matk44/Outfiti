// Publishes a "Just Dropped" featured outfit collection: uploads the drop's
// preview images to Storage and writes /config/featured (kill switch) +
// /featured_collections/<NEW_DOC_ID>. Ported from HairAI.
//
// Workflow each drop:
//   1. Add the new outfits to STYLES below (name, slug, prompt).
//   2. Generate preview tiles with tools/outfit-tile-gen (same slugs) and
//      place the PNGs in IMG_DIR.
//   3. From the functions/ directory:  node seed-featured.js
//
// Uses Admin SDK (bypasses security rules) with local ADC credentials.
const admin = require('firebase-admin');
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');

admin.initializeApp({
  projectId: 'outfiti-444',
  storageBucket: 'outfiti-444.firebasestorage.app',
});

const db = admin.firestore();
const bucket = admin.storage().bucket();

// WebP tiles for this drop, named `${slug}.webp` (generate via
// tools/outfit-tile-gen — it outputs normalized 512x512 webp — then copy
// here or point IMG_DIR at the tool's pending/ folder).
const IMG_DIR = path.join(__dirname, '..', 'tools', 'outfit-tile-gen', 'drops');

// --- The drop: `prompt` is the outfit brief fed to generateFromDescription
// (same shape as the local catalog prompts). Edit per drop. ---------------
const STYLES = [
  {
    slug: 'drop-example-outfit',
    name: 'Example Outfit',
    prompt:
      'an example outfit brief — replace this entry with the real drop before running',
  },
];

// Previous drop docs to retire (set active:false, keep for history).
const RETIRE_DOC_IDS = [];
const NEW_DOC_ID = 'just-dropped-2026-07';

async function uploadAndUrl(slug) {
  const localPath = path.join(IMG_DIR, `${slug}.webp`);
  if (!fs.existsSync(localPath)) throw new Error(`missing image: ${localPath}`);
  const dest = `featured/${slug}.webp`;
  const token = crypto.randomUUID();
  await bucket.upload(localPath, {
    destination: dest,
    metadata: {
      contentType: 'image/webp',
      cacheControl: 'public, max-age=31536000',
      metadata: { firebaseStorageDownloadTokens: token },
    },
  });
  return `https://firebasestorage.googleapis.com/v0/b/${bucket.name}/o/${encodeURIComponent(dest)}?alt=media&token=${token}`;
}

(async () => {
  const styles = [];
  for (const s of STYLES) {
    const url = await uploadAndUrl(s.slug);
    console.log(`uploaded ${s.slug}`);
    styles.push({
      name: s.name,
      prompt: s.prompt,
      previewImageUrl: url, // app reads previewImageUrl (NOT previewImage)
      badge: 'NEW',
    });
  }

  // Retire previous drops.
  for (const id of RETIRE_DOC_IDS) {
    await db.collection('featured_collections').doc(id).set(
      { active: false },
      { merge: true },
    );
    console.log(`retired ${id}`);
  }

  await db.collection('featured_collections').doc(NEW_DOC_ID).set({
    title: 'Just Dropped',
    emoji: '✨',
    sortOrder: 1, // Most Tried (sortOrder 0) stays first when present
    active: true,
    styles,
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
  });

  // Global kill switch — nothing shows in the app unless this is enabled.
  await db.collection('config').doc('featured').set(
    { enabled: true },
    { merge: true },
  );

  console.log(`Seeded ${NEW_DOC_ID} with ${styles.length} outfits. Featured enabled.`);
  process.exit(0);
})().catch((e) => {
  console.error('Seed failed:', e);
  process.exit(1);
});
