# Outfiti Revamp Plan — "HairAI Formula" Applied to Outfits

**Goal**: Make Outfiti generate revenue like HairAI ($70/day, #19 US Beauty) by removing
friction, then launch on Google Play. Written 2026-07-09.

---

## 1. Diagnosis — Why HairAI converts and Outfiti doesn't

Outfiti is a fork of HairAI's codebase, but it forked **before** the changes that made
HairAI take off. Side-by-side:

| Dimension | HairAI (winning) | Outfiti (current) |
|---|---|---|
| Default tab | "Create Your Look": photo + **visual style tiles**, first Trending style **pre-selected** | "Style Me": photo + **required typed description** (`_canGenerate` needs non-empty text) |
| Taps to first result | 2 (add photo → Generate) | Photo + think up & type a description + optionally pick an abstract vibe → Generate |
| Style picker | 130 styles, 8 categories, 80dp photo tiles, category pills, shuffle dice | Abstract text "vibes" (Clean, Minimal, Classic…) with small icons — no visual payoff preview |
| Modes | One screen, Styles/Custom segmented toggle | **3 separate tabs** users must understand: Style Me / Style With Any Clothes (upload 1–6 garments!) / Copy an Outfit |
| Onboarding | 3 pages: hook → selfie + free generation (aha moment) → paywall | 6 pages (1,2,3,6,7,8) |
| Remote content | Featured drops from Firestore (`featured_collections` + kill switch) — new styles without app update | None |
| Notifications | 2 scheduled pushes/week (Just Dropped, Most Tried) — retention engine | No FCM at all |
| Cost control | Country tier system (`tiers.ts`, A/B/C/blocked, fails open, kill switch) | None |
| Purchases | RevenueCat webhook (server-side, reliable) | Client-side only (pre-webhook migration) |
| Localization | Full l10n | English only |

**Core insight**: HairAI wins because the user never faces a blank page. The variety
lives in *browsable tiles*, not in the user's imagination. Outfiti asks the user to be
their own stylist ("describe the vibe") — that's the friction and the learning curve.

The generation quality is NOT the problem (results are already fantastic). This is
purely a packaging/UX problem, which is the cheapest kind to fix.

---

## 2. Phase 1 — The Outfit Catalog (the single highest-impact change)

Port the HairAI tile system: `hairstyle_catalog.dart` → `outfit_catalog.dart`,
`HairstyleStyleIsland` → `OutfitStyleIsland` (categories, 80dp preview tiles, shuffle
dice, "Trending" expanded by default, first Trending outfit pre-selected in `initState`).

### Catalog structure (~120–150 outfits, mirror HairAI's 130)

Outfits are **occasion-driven** (unlike hair). Categories should read as answers to
"what am I dressing for?":

- **Trending** (15) — Old Money, Clean Girl, Quiet Luxury, Coastal Grandma, Y2K, Coquette, Dark Academia, Barbiecore, Gorpcore, Mob Wife, Balletcore, Office Siren…
- **Date Night** (15)
- **Office / Work** (15)
- **Casual Everyday** (15)
- **Night Out / Party** (12)
- **Wedding Guest / Events** (12)
- **Vacation / Summer** (12)
- **Cozy / Winter** (10)
- **Streetwear** (12)
- **Athleisure** (10)
- **Men Casual** (12)
- **Men Sharp** (formal/smart, 12)

Each entry = `name`, `previewImage` (tile), `prompt` (detailed outfit description for
`buildDescribePrompt()`), optional `badge` ("NEW", "HOT").

### Tile preview images
Generate once with the same pipeline as HairAI's featured drops (`gen-featured.js`
pattern): one consistent mannequin/model rendering per outfit, flat-lay or on-model,
consistent framing so the row looks like a catalog. Static assets = zero per-user API cost.
Remember the Gemini rule: **never send `imageConfig.aspectRatio`** to
gemini-3.1-flash-image-preview.

### Describe screen changes
- Add Styles/Custom `SegmentedButton` exactly like HairAI's describe screen.
- `_canGenerate` = photo + (selected tile OR non-empty custom text). Typing becomes optional.
- Keep the free-text mode — it's the power-user path, just not the default.
- The rotating placeholder texts stay in Custom mode.

---

## 3. Phase 2 — Navigation collapse (3 confusing modes → 1 primary + 1 advanced)

Current tabs: Style Me / Style With Any Clothes / Copy an Outfit / Gallery / Profile.
Three generation tabs = the learning curve users complain about.

Proposed tabs:
1. **Styles** (revamped describe screen, tile-first) — the default, where 80%+ of
   generations should happen.
2. **Use My Clothes** — merge the two upload modes into one screen:
   - Default: 1 reference photo slot ("Screenshot an outfit you love → see it on you").
   - "+ Add more items" expands to the multi-garment grid (existing `changeOutfitStyle`).
   - Router logic: 1 image → `generateOutfit` (reference copy); 2+ → `changeOutfitStyle`.
   - This preserves ALL existing capability while presenting one mental model:
     "bring your own clothes."
3. **Gallery**
4. **Profile**

Copy changes (plain benefit language):
- "Styles — Pick a look. See it on you."
- "Use My Clothes — Screenshot any outfit or upload your own pieces."

### Result screen loop (engagement multiplier)
After a result, add a horizontal strip of style tiles + "Try another" so users can
chain generations without re-uploading the photo. HairAI users binge this way; each
loop is a credit consumed → paywall exposure.

---

## 4. Phase 3 — Onboarding cut (6 pages → 3)

Copy HairAI's `onboarding_flow.dart` exactly:
1. **Hook** — before/after showcase.
2. **Selfie + free generation** — photo picker with the OutfitStyleIsland, first
   Trending outfit pre-selected; forward swipe gated on photo; uses the existing
   `generateOnboardingOutfit` function (already deployed). The user's aha moment is
   *their own body in a new outfit* before they ever see a price.
3. **Paywall** (screen 8).

Delete screens 2, 6, 7 from the PageView (keep files initially, remove imports).
Also port the "mark onboarding completed immediately on start" fix so swiping out
doesn't strand users without credits.

---

## 5. Phase 4 — Backend parity (cost control + retention + reliability)

Port from HairAI `functions/src/` (same architecture, direct copy + rename):

1. **`tiers.ts`** — country tier system, verbatim policy: absent country → Tier A,
   unmatched → Tier C, fail open, `config/tiers` kill switch. Wire into
   `initializeUserCredits`, monthly grants, and `generateOnboardingOutfit`.
   This is non-negotiable before Google Play launch — Play brings far more Tier B/C
   traffic than iOS, at $0.055/generation.
2. **`revenuecat-webhook.ts`** — server-side purchase handling (HairAI migrated all
   purchases to webhook; Outfiti still on the old client-side flow).
3. **`notifications.ts`** + FCM deps (`firebase_messaging`, `flutter_local_notifications`)
   — Saturday "Just Dropped" + Thursday "Most Tried" pushes.
4. **Featured drops**: `FeaturedStylesService` + `featured_collections` +
   `config/featured` kill switch + the `gen-featured.js` / `seed-featured.js` scripts
   (app must read `previewImageUrl`, not `previewImage`).
5. `cached_network_image` dependency (needed by featured tiles).
6. Later: l10n port (HairAI's translation pack infra) — big Play-store audience is
   non-English.

---

## 6. Phase 5 — Google Play launch

- **Check the Play developer account age**: personal accounts created after
  2023-11-13 must run a closed test with **12 opted-in testers for 14 consecutive
  days** before production access. If that applies, start closed testing the moment
  Phase 1–3 land — friends/family + tester communities — and push at least one
  update during the window (Google checks for active iteration).
- RevenueCat: add the Google Play app + products; webhook already handles both stores.
- Per-country pricing via Play Console price overrides (same playbook as HairAI);
  tiers handle the free-allowance side.
- ASO: "outfit try on", "AI outfit", "dress try on", "virtual try on clothes",
  "AI stylist", "outfit ideas". DLOOK's keyword set is a good reference.
- Also ship the same revamp to iOS — that's where HairAI's proven US audience is.

---

## 7. Competitor notes (DLOOK)

DLOOK ($9.99/week, $39.99–59.99/year, credit packs $1.99–59.99) is feature-heavy:
digital closet, OOTD calendar, color analysis, daily stylist recommendations. Outfiti
should NOT chase that breadth — its edge is HairAI's proven loop: **fastest path from
selfie to wow**. DLOOK's top review complaint is the model's body being transposed
onto the user's photo — Outfiti's realism is the moat; the catalog is the missing piece.

Future differentiators (post-revamp, cheap): color-season chips (port hair-color
selector pattern as "palette" modifier), seasonal lookbook drops via featured
collections.

---

## 8. Phase 6 — Affiliate revenue (future project, groundwork only)

The natural surface: **"Shop this look"** on the result screen — link out to similar
real products. Being in Australia is fine; all major networks accept international
publishers and pay via international deposit (Wise/Payoneer):

- **Amazon Associates (US program)** — easiest approval; note PA-API access requires
  3 qualifying sales/180 days to persist; mobile apps require listing the app in the
  Associates account.
- **ShopStyle Collective / Collective Voice** — fashion-specific, thousands of
  retailers, has an API historically; best fit for outfit matching.
- **Skimlinks / Sovrn Commerce** — auto-affiliates any retailer link; lowest
  integration effort (wrap outbound links).
- **Direct programs via CJ/Rakuten/Impact** — ASOS, Nordstrom, SHEIN, etc.

Do this **after** the revamp proves conversion — affiliate CPCs are pennies vs.
subscription dollars, but it's free margin on users who never pay. Groundwork now:
log which catalog outfits get generated most (HairAI's `_trackStyleUsage` pattern) so
you know which looks to merchandise first.

---

## 9. Sequencing & effort

| Phase | What | Effort | Dependency |
|---|---|---|---|
| 1 | Outfit catalog + tile island + describe-screen revamp | 3–5 days + tile image generation | none |
| 2 | Nav collapse + merged "Use My Clothes" + result-loop | 2–3 days | Phase 1 |
| 3 | Onboarding cut to 3 pages | 1 day | Phase 1 (island reuse) |
| 4 | tiers.ts + webhook + FCM + featured drops | 3–4 days | none (parallel) |
| 5 | Play closed testing (14+ days wall-clock) | starts ASAP | Phases 1–4 |
| 6 | Affiliate | later | traction |

Ship Phases 1–3 to iOS first (existing audience = fastest signal), run Play closed
testing in parallel.

### Success metrics to watch (mirror HairAI)
- Onboarding completion rate & free-generation rate
- Time-to-first-generation (target: under 60s from install)
- Generations per user per session (the tile-loop metric)
- Free→paid conversion, cost per free user by country tier
