/**
 * Single source of truth: RevenueCat store product identifier -> credits.
 *
 * Credit packs are the only purchase type. Each pack has TWO store product
 * identifiers — App Store (`stylecredits_Npack`) and Google Play
 * (`outfiti_Npack_stylecredits`) — both mapping to the same credit amount, so
 * granting is fully OS-agnostic: whatever product id the store reports, we look
 * up the right number of credits here.
 *
 * Used by BOTH the client top-up callable (grantCreditPack) and the RevenueCat
 * webhook, so the two paths can never disagree on amounts.
 */
export const PACK_CREDITS: Record<string, number> = {
  // 40 Style Credits — Best Value
  'stylecredits_40pack': 40,
  'outfiti_40pack_stylecredits': 40,
  // 15 Style Credits — Most Popular
  'stylecredits_15pack': 15,
  'outfiti_15pack_stylecredits': 15,
  // 5 Style Credits — Starter
  'stylecredits_5pack': 5,
  'outfiti_5pack_stylecredits': 5,
};
