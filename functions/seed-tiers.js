// Creates the /config/tiers Firestore document so the country tier lists and
// kill switch can be tweaked live from the Firebase console — no redeploy.
//
// The values written here MIRROR the hardcoded defaults in
// functions/src/tiers.ts, so running this changes nothing about behavior; it
// just makes the lists editable. tiers.ts reads this doc and falls back to the
// same hardcoded lists if it's absent.
//
// Run from the functions/ directory:  node seed-tiers.js
//
// To tweak later, edit the doc in the console (or re-run after editing below):
//   enabled:false  => kill switch: everyone resolves to Tier A (generous)
//   tierA/tierB/blocked => ISO 3166-1 alpha-2 country codes (uppercase)
// NOTE: the credit AMOUNTS per tier live in code (tiers.ts POLICIES), not here.
const admin = require('firebase-admin');
admin.initializeApp({
  projectId: 'outfiti-444',
  storageBucket: 'outfiti-444.firebasestorage.app',
});
const db = admin.firestore();

// Keep in sync with DEFAULT_TIER_* in functions/src/tiers.ts.
const DEFAULT_TIER_A = [
  'US', 'CA', 'AU', 'NZ', 'GB', 'IE', 'DE', 'FR', 'NL', 'SE', 'NO', 'DK', 'CH',
];
const DEFAULT_TIER_B = ['IN', 'BR', 'MX', 'PH', 'ID', 'TR', 'ZA'];
const DEFAULT_BLOCKED = ['RU'];

(async () => {
  await db.collection('config').doc('tiers').set(
    {
      enabled: true, // false = disable tiering (everyone → Tier A)
      tierA: DEFAULT_TIER_A,
      tierB: DEFAULT_TIER_B,
      blocked: DEFAULT_BLOCKED,
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    },
    { merge: true }
  );
  console.log('config/tiers seeded (enabled=true, defaults mirrored).');
  process.exit(0);
})().catch((e) => {
  console.error('Seed failed:', e);
  process.exit(1);
});
