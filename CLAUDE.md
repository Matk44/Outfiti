# Outfiti - Project Context for Claude

## App Overview
**Outfiti** is an AI-powered outfit try-on app. Users can upload photos and virtually try on different outfits using AI generation.

## Important: Rebranding History
This app was **refactored and rebranded** from a Hair AI app to Outfiti. The core structure was migrated but the concept changed:

**Before:** Hair AI Salon - virtual hairstyle try-on
**After:** Outfiti - AI outfit try-on and outfit maker

### Key Configuration
- **Firebase Project:** `outfiti-444` (DO NOT touch other Firebase projects)
- **Package Name:** `com.outfiti.app` (Android & iOS)
- **App Name:** Outfiti

### Naming Conventions
The refactoring updated most code to use outfit-related terminology:
- `OutfitTryOnProvider` (state management)
- `OutfitService` (AI generation service)
- `OutfitStyleData` (outfit data models)
- `generateOutfit()` (main generation method)
- File locations: `outfit_samples/`, `outfit_try_on_screen.dart`, etc.

### What Still Needs Updates
When implementing new features or fixing issues, be aware:

1. **AI Prompts** - Some prompts in `outfit_service.dart` may still reference hairstyles instead of outfits
2. **Sample Images** - The `outfit_samples/` folder may contain old hair-related images
3. **UI Text** - Some screens may have legacy hair-specific language
4. **Comments/Documentation** - Code comments might reference the old domain

### Development Guidelines
- Use **outfit** terminology, not hair/hairstyle
- Reference the `outfiti-444` Firebase project only
- Follow existing patterns in refactored files like `outfit_try_on_screen.dart` and `outfit_service.dart`
- When in doubt about naming, check similar existing files for consistency

## Tech Stack
- Flutter/Dart
- Firebase (Auth, Firestore, Storage)
- RevenueCat (subscriptions)
- AI image generation (outfit try-on)

# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Build and Development Commands

```bash
# Flutter commands
flutter pub get              # Install dependencies
flutter analyze              # Run static analysis (ALWAYS run after changes)
flutter build ios            # Build iOS app
flutter build apk            # Build Android APK
flutter run                  # Run app on connected device

# Firebase Cloud Functions (from functions/ directory)
cd functions
npm install                  # Install function dependencies
npm run build                # Compile TypeScript
firebase deploy --only functions  # Deploy functions

# Firebase Secrets (required for API)
firebase functions:secrets:set LAOZHANG_API_KEY  # Set API key in Secret Manager
```

## Architecture Overview

### Flutter App (lib/)

**State Management**: Uses Provider pattern with ChangeNotifier
- `ThemeProvider` - Multi-theme system with 9 color themes, persisted via SharedPreferences
- `AuthProvider` - Firebase Authentication state
- `GalleryRefreshNotifier` - Cross-screen gallery sync

**Service Layer**: Abstract interfaces with Firebase implementations
- `OutfitService` / `FirebaseOutfitService` - Reference outfit copy (2 images: selfie + reference)
- `OutfitStyleService` / `FirebaseOutfitStyleService` - Multi-garment try-on (1 selfie + up to 6 clothing items)
- `DescribeOutfitService` / `FirebaseDescribeOutfitService` - Text-to-outfit generation
- `CreditService` - User credit management for API calls
- `GalleryService` - Firebase Storage image gallery

**Navigation**: Tab-based with `HomeNavBar` containing 5 tabs:
- Describe screen ("Style Me" — tile catalog + custom text, the primary tab)
- AI Try-On screen (multi-garment upload)
- Outfit Try-On screen (reference-based copy)
- Gallery screen (saved results)
- Profile screen (settings, themes) — index 4 (app bar hidden there)

**IMPORTANT (owner decision)**: do NOT merge the AI Try-On and Outfit Try-On
tabs into one wrapper tab — this was tried and explicitly reverted. The owner
wants the two upload modes as separate top-level tabs; a segmented toggle
inside one tab is too easy to miss.

### Screen → Service → Function → Prompt Mapping

**CRITICAL**: This app has THREE distinct outfit generation features. Each uses a different prompt and function.

#### 1. Describe Screen (`lib/screens/describe_screen.dart`)
**Purpose**: Tile-first outfit generation (default: Styles mode) with optional free text (Custom mode)
- **Styles mode (default)**: browsable outfit catalog — 143 outfits in 12 categories
  (`lib/data/outfit_catalog.dart`, rendered by `lib/widgets/outfit_style_island.dart`).
  First Trending outfit is pre-selected; the tile's `prompt` is sent as `userDescription`.
  Tile preview images live in `assets/icons/catalog/` (generated via
  `tools/outfit-tile-gen/gen-catalog-tiles.js`; island shows a placeholder icon for
  missing tiles).
- **Custom mode**: text description + style vibes (original behavior)
- **Service**: `DescribeOutfitService` → `FirebaseDescribeOutfitService`
- **Cloud Function**: `generateFromDescription` (functions/src/index.ts)
- **Prompt Location**: `functions/src/prompts.ts` → `buildDescribePrompt()`
- **Input**: 1 selfie + outfit brief (tile prompt or typed text)
- **Output**: Styled outfit

#### Tile images & featured drops (mirrors HairAI)
- **Tile style**: photoreal editorial lookbook, faceless (cropped at the chin),
  warm-grey studio backdrop — NOT the vector mannequin used for hair.
- **Generation UI**: `tools/outfit-tile-gen/` (`npm start` → localhost:3001).
  Approve copies the PNG into `assets/icons/catalog/`; progress in `progress.json`.
- **Usage stats**: styles-mode generations increment `style_stats/{slug}`
  (describe_screen `_trackStyleUsage`).
- **Dynamic collections**: `FeaturedStylesService` reads `config/featured`
  (kill switch) + `featured_collections` (needs `previewImageUrl` on each style);
  the island prepends them before local categories. Publish with
  `functions/seed-most-tried.js` (top 5 by usage) and `functions/seed-featured.js`
  (Just Dropped; drop PNGs go in `tools/outfit-tile-gen/drops/`).
- Firestore rules for these collections exist in firestore.rules — deploy with
  `firebase deploy --only firestore:rules`.

#### Onboarding flow (tier-aware, mirrors HairAI)
PageView has 3 pages: Screen 1 (hook) → Screen 3 (selfie + style island, free
generation) → Screen 8 (paywall). The generation chain pushed from Screen 3:
Screen 4 (FREE `generateOnboardingOutfit`) → Screen 5 (first reveal; native review
prompt fires here for users with 0 credits, i.e. Tier B/C) → "Try Another Style" →
Screen 6 (second picker, selfie locked) → Screen 7 (credit-consuming generation;
0-credit users hit the paywall here) → Screen 9 (second reveal; review prompt for
Tier A) → paywall. The review prompt is once-per-lifetime via the shared
`review_requested` SharedPreferences flag. Screen 2 (old profile setup) and the old
info screens 6/7 are no longer in the flow.

#### 2. AI Try-On Screen (`lib/screens/ai_try_on_screen.dart`)
**Purpose**: Upload multiple clothing items (1-6) and see them combined on your photo
- **Service**: `OutfitStyleService` → `FirebaseOutfitStyleService`
- **Cloud Function**: `changeOutfitStyle` (functions/src/index.ts)
- **Prompt Location**: `functions/src/prompts.ts` → `buildStyleChangePrompt()`
- **Input**: 1 selfie + 1-6 clothing item images
- **Output**: Subject wearing the combined outfit from uploaded items
- **Key Feature**: AI classifies each image (single garment vs full outfit) and combines intelligently

#### 3. Outfit Try-On Screen (`lib/screens/outfit_try_on_screen.dart`)
**Purpose**: Copy an outfit from a reference image onto your photo
- **Service**: `OutfitService` → `FirebaseOutfitService`
- **Cloud Function**: `generateOutfit` (functions/src/index.ts)
- **Prompt Location**: `functions/src/prompts.ts` → `OUTFIT_PROMPT` (constant)
- **Input**: 1 selfie + 1 reference image (full outfit)
- **Output**: Subject wearing the exact outfit from the reference image

### Country tier system (functions/src/tiers.ts)

Per-country free-credit allowance to curb API cost in low-converting regions
(ported from HairAI). `resolveTierForCountry(country)` → Tier A (generous:
1 initial + 1/30d, cap 1) / B / C (0 free) / blocked. Safety: absent country →
Tier A; fails open to A on any error; live kill switch + list overrides at
Firestore `config/tiers` (`enabled: false` disables tiering). Wired into
`initializeUserCredits` (reads `country` from the client) and
`grantMonthlyCredits`; `generateOnboardingOutfit` enforces `blocked` +
`freeOnboardingAllowed`. Existing users (already have credits+plan) are never
re-tiered. Client sends device country from `credit_service.dart`. Tier fields
are server-only (not in firestore.rules `allowedKeys`). Do NOT lower
`PLAN_CONFIG.free` — `setUserPlan` is client-reachable and caps credits, so a
lower free cap could shave existing balances.

### RevenueCat webhook (functions/src/revenuecat-webhook.ts)

Server-side purchase processing (ported from HairAI). Products: outfiti_premium_monthly
(50cr/monthly_pro), stylecredits_15pack (15), stylecredits_5pack (5). Idempotent via
`processedTransactions/{transactionId}`.
**SHADOW MODE**: granting is gated behind Firestore `config/webhook.grantsEnabled`
(absent/false = log-only, no writes; true = active). Ships OFF so it can be deployed
while the client still grants client-side — no double-grant. Flip to true ONLY in the
same release that removes the client grant calls (onboarding_screen_8.dart,
paywall_modal.dart, credit_topup_modal.dart). Needs secret REVENUECAT_WEBHOOK_SECRET
(same value as the RevenueCat dashboard Authorization header) set before deploy.
Free tier is 1 credit / 1 max (PLAN_CONFIG in both credits.ts and the webhook must match);
credit reductions are never applied on downgrade — purchased credits are preserved.
**Legacy-app cutover**: the client callables (handlePurchaseSuccess, handleCreditTopUp,
handleCreditTopUp5Pack) call `webhookGrantsEnabled()` (config-flags.ts) and no-op with a
success response when the flag is on — so even old installed app versions never
double-grant once the webhook goes live. Flip `config/webhook.grantsEnabled: true` to cut
over (single switch, instantly reversible; no app release required).

### Weekly "Most Tried" push (functions/src/notifications.ts)

`sendWeeklyMostTried` (scheduled Thu 7pm ET) aggregates the week's top outfits from
`style_stats` (written by describe_screen `_trackStyleUsage` on every styles-mode
generation), refreshes the in-app `most-tried-weekly` featured row (#1–#5), sends ONE
FCM push to all `fcmTokens`, then RESETS `style_stats` so each week is fresh. Inert until
`config/notification.mostTriedEnabled: true`. Client: `notification_service.dart`
(permission + token→`fcmTokens/{uid}`, default sound) init'd in main.dart AuthWrapper;
deps firebase_messaging + flutter_local_notifications; Android POST_NOTIFICATIONS +
default_notification_channel_id "drops". iOS needs an APNs auth key uploaded to Firebase
+ Push Notifications capability in Xcode.

### Paywall — credit packs only (no subscription)

Three one-time credit packs, NO monthly sub in the UI: 40 (Best Value, default
fallback $14.99) / 15 (Most Popular, $6.99, pre-selected) / 5 (Starter, $3.99).
Prices are pulled LIVE from RevenueCat (`package.storeProduct.priceString`);
the dollar amounts above are offline fallbacks only. The three paywall surfaces
(widgets/paywall_modal.dart, widgets/credit_topup_modal.dart,
screens/onboarding/onboarding_screen_8.dart) reference RevenueCat PACKAGES
(`$rc_stylecredits_40pack` / `$rc_stylecredits` / `$rc_stylecredits_5pack`) — NOT
product ids — so it's OS-agnostic. All purchases grant via the single
`grantCreditPack` callable, which maps the store product id → credits from
`functions/src/products.ts` PACK_CREDITS (both App Store `stylecredits_Npack`
and Play `outfiti_Npack_stylecredits` ids). The webhook shares PACK_CREDITS.
Monthly (`outfiti_premium_monthly`) is removed from the UI but still handled by
the webhook/renewal path for any legacy subscribers. Old per-pack callables
(handleCreditTopUp / handleCreditTopUp5Pack) are kept for already-installed app
versions.

### Identity ledger (anti-farm) — functions/src/identity.ts

Closes the delete-account -> recreate -> free-credits-again farm WITHOUT a
broken/locked deletion flow. `deriveIdentityKey(token)` salted-SHA-256-hashes
the stable sign-in identity (Apple/Google sub, else email) into a non-PII key.
`initializeUserCredits` reads `identityLedger/{key}`: if present, the (recreated)
account gets 0 initial credits + 0 monthly + `usedFreeOnboardingGeneration:true`
(existing onboarding check then routes to paywall). The ledger is written on
EVERY init (incl. already-initialized logins), so existing users get
fingerprinted on next open. Fails OPEN (null identity / read error -> grant
normally). Ledger is Admin-only (firestore.rules deny). Because the farm is
closed, `users` delete rule is `allow delete: if isOwner` (was `if false`) so
the client account-deletion flow works and is store-compliant — no app release
needed. Email/password farmers with fresh emails each time still slip through
(unavoidable; payoff = 1 credit). PRIVACY: disclose the hashed-identity
retention in the privacy policy. Known edge: client `user.delete()` can throw
requires-recent-login on stale sessions (pre-existing; verify on device).

### Firebase Backend (functions/src/)

TypeScript Cloud Functions proxying to laozhang.ai image generation API:
- `generateOutfit` - Copy outfit from reference image (2 images)
- `changeOutfitStyle` - Multi-garment virtual try-on (1 selfie + up to 6 garments)
- `generateFromDescription` - Text-described outfit generation
- `generateOnboardingOutfit` - Free onboarding generation (no credits)
- Credit system functions (initializeUserCredits, consumeCredit, etc.)

API key stored in Firebase Secret Manager (`LAOZHANG_API_KEY`).

**Prompt Files**:
- `functions/src/prompts.ts` - Contains all AI prompts
  - `OUTFIT_PROMPT` - Reference outfit copy (used by generateOutfit)
  - `buildStyleChangePrompt()` - Multi-garment try-on (used by changeOutfitStyle)
  - `buildDescribePrompt()` - Text-to-outfit (used by generateFromDescription)

### Important Notes on Naming & Refactoring History

**Why the naming might seem confusing**:
This app was refactored from "Hair AI Salon" (hair try-on) to "Outfiti" (outfit try-on). During refactoring:
- Most code was updated to use outfit terminology
- Some legacy names remain in prompts and internal variables
- The core structure (3 generation modes) stayed the same, just changed domain

**Function Name Clarification**:
- `generateOutfit()` - Despite the generic name, this is specifically for **reference image copying** (not multi-garment)
- `changeOutfitStyle()` - Despite sounding like a style change, this is for **multi-garment try-on**
- `generateFromDescription()` - This is for **text-based generation**

**When modifying prompts**:
1. Always check `functions/src/prompts.ts` FIRST - this is the source of truth
2. The Dart service files (`lib/services/outfit_service.dart`) contain deprecated/legacy prompts for reference only
3. Only the TypeScript prompts in `functions/src/prompts.ts` are used in production

## UI/UX Guidelines

### Button Visibility and Contrast
**CRITICAL**: Always ensure button text is clearly visible against its background.

#### Theme Color Reference for HairAI
**CRITICAL**: This project uses a custom theme structure where:
- `colorScheme.primary` = Surface/background color (e.g., dark backgrounds in dark themes)
- `colorScheme.secondary` = **ACCENT color** (e.g., gold, pink, cyan - the bright highlight color)

**ALWAYS use `colorScheme.secondary` for accent colors, NOT `colorScheme.primary`!**

#### Alternate/Outlined Buttons (OutlinedButton, TextButton)
**ALWAYS explicitly set text color to accent from theme provider**

```dart
OutlinedButton(
  style: OutlinedButton.styleFrom(
    minimumSize: const Size.fromHeight(56),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
    ),
  ),
  child: Text(
    'Button Text',
    style: TextStyle(
      color: theme.colorScheme.secondary, // ✅ REQUIRED - Accent color (NOT primary!)
      fontWeight: FontWeight.w600,
    ),
  ),
)
```

#### Filled Buttons (FilledButton)
**FilledButton automatically handles colors correctly**
- Background and text colors are automatically set by Material 3
- Generally no manual color override needed unless specific design requirement

```dart
FilledButton(
  style: FilledButton.styleFrom(
    minimumSize: const Size.fromHeight(56),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
    ),
  ),
  child: const Text('Button Text'),
)
```

**Why**: In this project's theme setup, outlined buttons with default styling will have text in `primary` color which is the same as the surface/background, making text invisible. You must use `secondary` which contains the actual accent color.

### Animation Best Practices

**Avoid Repeating Animations on Final States**
- ❌ **DON'T**: Use `.animate(onPlay: (controller) => controller.repeat(reverse: true))` on result/final screens
- ✅ **DO**: Use one-time entry animations with `fadeIn()` and `scale()` for smooth transitions
- **Why**: Constantly repeating animations (flashing, pulsing) on final results are distracting and reduce user experience

**Example of Good Entry Animation**:
```dart
Widget.animate()
  .fadeIn(duration: 600.ms, curve: Curves.easeOut)
  .scale(
    begin: const Offset(0.95, 0.95),
    end: const Offset(1.0, 1.0),
    duration: 600.ms,
    curve: Curves.easeOut,
  )
```

### Text Overflow Prevention

**Always Wrap Long Text in Flexible/Expanded**
- When using `Row` or `Column` with text that might be long, wrap the `Text` widget in `Flexible` or `Expanded`
- Use shorter, concise text when possible
- Consider `textAlign: TextAlign.center` for centered containers

**Example**:
```dart
Row(
  mainAxisSize: MainAxisSize.min,
  children: [
    Icon(...),
    const SizedBox(width: 8),
    Flexible(  // ✅ Prevents overflow
      child: Text(
        'Your text here',
        style: ...,
      ),
    ),
  ],
)
```

### Color Opacity Updates

**Use `.withValues(alpha: value)` instead of `.withOpacity(value)`**
- The `.withOpacity()` method is deprecated in newer Flutter versions
- Replace with `.withValues(alpha: 0.5)` for alpha transparency
- **Why**: Avoids precision loss and follows Flutter's latest API

**Example**:
```dart
// ❌ Old way (deprecated)
color: colorScheme.outline.withOpacity(0.3)

// ✅ New way
color: colorScheme.outline.withValues(alpha: 0.3)
```

## Code Quality

### Always Run Flutter Analyze
- Run `flutter analyze` after making changes
- Fix all warnings and errors before considering a task complete
- Pay special attention to:
    - Deprecated API usage
    - Unused variables
    - Potential overflow issues
    - BuildContext usage across async gaps

### State Management
- Reset relevant state when user uploads new images
- Use `mounted` check before calling `setState` in async operations
- Properly dispose controllers and clean up resources

## Testing Checklist

Before marking a UI task as complete, verify:
- [ ] All buttons are clearly visible with proper contrast
- [ ] No text overflow errors
- [ ] Animations play smoothly without distracting repetitions
- [ ] No deprecated API warnings in `flutter analyze`
- [ ] UI works on different screen sizes
- [ ] Colors follow Material 3 theme guidelines

## Common Patterns in This Project

### Image Upload Cards
- Use `Material` with `InkWell` for proper ripple effects
- Height: 240px for consistency
- Border radius: 20px for cards, 12px for inner content
- Show placeholder with icon when empty
- Use `Image.memory()` for displaying uploaded images

### Generate/Action Buttons
- Minimum height: 56px
- Border radius: 16px
- Show loading indicator when processing
- Disable button during async operations
- Use `FilledButton` for primary actions
- Use `OutlinedButton` or `FilledButton.tonal` for secondary actions

### Spacing
- Screen padding: 24px
- Card spacing: 20px between cards
- Content spacing: 8-12px for related items, 24-32px for sections
- Button row gap: 12px

---

**Last Updated**: 2025-12-23
**Version**: 1.2
