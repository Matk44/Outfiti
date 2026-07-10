/// A single outfit template shown as a tile in the outfit style island.
///
/// Mirrors HairAI's `HairstyleData` so the featured-drops system can be
/// ported later without model changes.
class OutfitData {
  final String name;
  final String category;

  /// Either a bundled asset path (e.g. `assets/icons/catalog/x.png`)
  /// or a remote URL (starts with `http`) for server-pushed featured outfits.
  final String previewImage;

  /// The outfit brief fed to `generateFromDescription` as the style brief —
  /// a complete wearable outfit: garments, fabrics, colors, fit, footwear.
  final String prompt;

  /// Optional short tag shown on the tile (e.g. "NEW", "🔥") for featured
  /// drops. Null for the bundled local catalog.
  final String? badge;

  const OutfitData({
    required this.name,
    required this.category,
    required this.previewImage,
    required this.prompt,
    this.badge,
  });
}
