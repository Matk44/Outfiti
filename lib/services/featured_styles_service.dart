import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/outfit_data.dart';

/// A server-pushed collection of outfits (e.g. "Just Dropped", "Most Tried")
/// that appears as an extra category in the existing style picker.
class FeaturedCollection {
  final String label; // display label, e.g. "✨ Just Dropped"
  final List<OutfitData> styles;

  const FeaturedCollection({required this.label, required this.styles});
}

/// Loads weekly "featured" outfit collections from Firestore so new looks
/// can be published without an app update. Ported from HairAI.
///
/// Design guarantees (must never break the existing experience):
/// - Honors a global kill-switch at `/config/featured` (`enabled: true`).
/// - Fails safe: any error, missing config, or disabled flag returns an empty
///   list, so the app falls back to the bundled local catalog.
/// - Loads once per session (in-memory cache) to avoid repeat reads across
///   the screens that use the style picker.
class FeaturedStylesService {
  static List<FeaturedCollection>? _cache;

  /// Clears the session cache (e.g. for a manual refresh). Not required for
  /// normal use — new drops appear on next app launch.
  static void invalidateCache() => _cache = null;

  Future<List<FeaturedCollection>> load() async {
    final cached = _cache;
    if (cached != null) return cached;

    try {
      final db = FirebaseFirestore.instance;

      // Kill-switch: nothing shows unless explicitly enabled.
      final config = await db.collection('config').doc('featured').get();
      if (config.data()?['enabled'] != true) {
        _cache = const [];
        return _cache!;
      }

      // Single-field orderBy only (auto-indexed) — `active` is filtered
      // client-side to avoid needing a composite index.
      final snapshot = await db
          .collection('featured_collections')
          .orderBy('sortOrder')
          .get();

      final now = DateTime.now();
      final collections = <FeaturedCollection>[];

      for (final doc in snapshot.docs) {
        final data = doc.data();
        if (data['active'] != true) continue;

        // Optional scheduling window for seasonal drops.
        final startAt = (data['startAt'] as Timestamp?)?.toDate();
        final endAt = (data['endAt'] as Timestamp?)?.toDate();
        if (startAt != null && now.isBefore(startAt)) continue;
        if (endAt != null && now.isAfter(endAt)) continue;

        final title = (data['title'] as String?)?.trim() ?? '';
        if (title.isEmpty) continue;
        final emoji = (data['emoji'] as String?)?.trim() ?? '';
        final label = emoji.isEmpty ? title : '$emoji $title';

        final rawStyles = (data['styles'] as List?) ?? const [];
        final styles = <OutfitData>[];
        for (final raw in rawStyles) {
          if (raw is! Map) continue;
          final name = raw['name'] as String?;
          final prompt = raw['prompt'] as String?;
          final preview = raw['previewImageUrl'] as String?;
          if (name == null || prompt == null || preview == null) continue;
          styles.add(OutfitData(
            name: name,
            category: label,
            previewImage: preview,
            prompt: prompt,
            badge: raw['badge'] as String?,
          ));
        }

        if (styles.isNotEmpty) {
          collections.add(FeaturedCollection(label: label, styles: styles));
        }
      }

      _cache = collections;
      return collections;
    } catch (e) {
      // Fail safe — fall back to the bundled catalog, never block the picker.
      debugPrint('FeaturedStylesService.load failed: $e');
      _cache = const [];
      return _cache!;
    }
  }
}
