import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../data/outfit_catalog.dart';
import '../models/outfit_data.dart';
import '../services/featured_styles_service.dart';
import 'fading_horizontal_list.dart';

/// A browsable, categorized catalog of outfit templates.
///
/// Renders a single horizontal row of outfit tiles with category pills above.
/// A trailing dice icon at the end of the pills row shuffles to a random
/// outfit within the active category. The "Trending" category is expanded by
/// default to remove an onboarding tap.
///
/// Server-pushed featured collections ("Just Dropped", "Most Tried") are
/// prepended before the local categories — ported from HairAI.
class OutfitStyleIsland extends StatefulWidget {
  final OutfitData? selectedStyle;
  final ValueChanged<OutfitData?> onStyleSelected;

  /// When true, the expanded category renders as a multi-row scrollable grid
  /// that fills the available height (parent must give bounded constraints,
  /// e.g. wrap in Expanded) instead of a single horizontal row. Used on the
  /// describe screen once a photo is uploaded, where the compact photo frees
  /// most of the screen for browsing.
  final bool expandGrid;

  const OutfitStyleIsland({
    super.key,
    required this.selectedStyle,
    required this.onStyleSelected,
    this.expandGrid = false,
  });

  @override
  State<OutfitStyleIsland> createState() => _OutfitStyleIslandState();
}

class _OutfitStyleIslandState extends State<OutfitStyleIsland> {
  static const String _defaultCategory = 'Trending';
  String? _expandedCategory = _defaultCategory;
  final Random _random = Random();

  // Server-pushed collections, prepended before the local categories. Empty
  // until loaded; an empty list reproduces the exact local-only behavior.
  List<FeaturedCollection> _featured = const [];

  @override
  void initState() {
    super.initState();
    _loadFeatured();
  }

  Future<void> _loadFeatured() async {
    final collections = await FeaturedStylesService().load();
    if (!mounted || collections.isEmpty) return;
    setState(() => _featured = collections);
  }

  /// Featured labels first, then the bundled local categories.
  List<String> get _allCategories =>
      [..._featured.map((c) => c.label), ...outfitCategories];

  /// Resolves styles for any category — featured or local.
  List<OutfitData> _stylesFor(String category) {
    for (final c in _featured) {
      if (c.label == category) return c.styles;
    }
    return outfitCatalog[category] ?? const [];
  }

  void _onCategoryTap(String category) {
    HapticFeedback.lightImpact();
    setState(() {
      if (_expandedCategory == category) {
        _expandedCategory = null; // collapse
      } else {
        _expandedCategory = category;
      }
    });
  }

  void _onStyleTap(OutfitData style) {
    HapticFeedback.mediumImpact();
    widget.onStyleSelected(style);
  }

  void _shuffleStyle() {
    HapticFeedback.mediumImpact();
    final category = _expandedCategory ?? _defaultCategory;
    final list = _stylesFor(category);
    if (list.isEmpty) return;

    OutfitData pick = list[_random.nextInt(list.length)];
    // Avoid repeating the same style on back-to-back shuffles.
    if (list.length > 1 && pick == widget.selectedStyle) {
      final currentIndex = list.indexOf(pick);
      pick = list[(currentIndex + 1) % list.length];
    }
    widget.onStyleSelected(pick);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: widget.expandGrid ? MainAxisSize.max : MainAxisSize.min,
      children: [
        Text(
          'Choose a Look',
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
            color: colorScheme.onSurface,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 8),

        // Category chips + trailing shuffle dice (horizontal scroll with right-edge fade)
        FadingHorizontalList(
          height: 34,
          child: Builder(
            builder: (context) {
              final categories = _allCategories;
              return ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: categories.length + 1, // +1 for trailing shuffle
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  if (index == categories.length) {
                    return _ShuffleDice(onTap: _shuffleStyle);
                  }
                  final cat = categories[index];
                  final isActive = _expandedCategory == cat;
                  final count = _stylesFor(cat).length;
                  return _CategoryChip(
                    label: cat,
                    count: count,
                    isActive: isActive,
                    onTap: () => _onCategoryTap(cat),
                  );
                },
              );
            },
          ),
        ),

        // Expandable style area: multi-row grid when the parent gives us the
        // room (photo uploaded), single horizontal row otherwise.
        if (widget.expandGrid)
          Expanded(
            child: _expandedCategory != null
                ? _buildStyleGrid(colorScheme)
                : const SizedBox(width: double.infinity),
          )
        else
          AnimatedSize(
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _expandedCategory != null
                ? _buildStyleRow(colorScheme)
                : const SizedBox(width: double.infinity),
          ),
      ],
    );
  }

  /// Full-height scrollable grid of the expanded category — every look
  /// visible at once. Tiles stagger in when the category changes.
  Widget _buildStyleGrid(ColorScheme colorScheme) {
    final styles = _stylesFor(_expandedCategory ?? _defaultCategory);
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      switchInCurve: Curves.easeOutCubic,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: child,
      ),
      child: GridView.builder(
        key: ValueKey('style-grid-$_expandedCategory'),
        padding: const EdgeInsets.only(top: 10, bottom: 4),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 4,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: 0.65,
        ),
        itemCount: styles.length,
        itemBuilder: (context, index) {
          final style = styles[index];
          final isSelected = widget.selectedStyle == style;
          return LayoutBuilder(
            builder: (context, constraints) => _StyleCard(
              style: style,
              isSelected: isSelected,
              size: constraints.maxWidth,
              onTap: () => _onStyleTap(style),
            ),
          )
              .animate(key: ValueKey('$_expandedCategory-$index'))
              .fadeIn(
                duration: 240.ms,
                delay: (index * 22).ms,
                curve: Curves.easeOut,
              )
              .scale(
                begin: const Offset(0.92, 0.92),
                end: const Offset(1.0, 1.0),
                duration: 240.ms,
                delay: (index * 22).ms,
                curve: Curves.easeOut,
              );
        },
      ),
    );
  }

  Widget _buildStyleRow(ColorScheme colorScheme) {
    final styles = _stylesFor(_expandedCategory ?? _defaultCategory);
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: FadingHorizontalList(
        height: 120,
        child: ListView.separated(
          key: ValueKey('style-row-$_expandedCategory'),
          scrollDirection: Axis.horizontal,
          itemCount: styles.length,
          separatorBuilder: (_, __) => const SizedBox(width: 12),
          itemBuilder: (context, index) {
            final style = styles[index];
            final isSelected = widget.selectedStyle == style;
            return _StyleCard(
              style: style,
              isSelected: isSelected,
              onTap: () => _onStyleTap(style),
            );
          },
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Shuffle dice — trailing icon button in the category row
// ---------------------------------------------------------------------------
class _ShuffleDice extends StatelessWidget {
  final VoidCallback onTap;

  const _ShuffleDice({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: colorScheme.secondary.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: colorScheme.secondary.withValues(alpha: 0.35),
          ),
        ),
        child: Icon(
          Icons.casino_outlined,
          size: 18,
          color: colorScheme.secondary,
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Category Chip
// ---------------------------------------------------------------------------
class _CategoryChip extends StatelessWidget {
  final String label;
  final int? count;
  final bool isActive;
  final VoidCallback onTap;

  const _CategoryChip({
    required this.label,
    required this.count,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    // Only the actively-expanded category highlights. Selection is conveyed by
    // the style card itself (ring + scale), so pills don't double up.
    final highlighted = isActive;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: highlighted
              ? colorScheme.secondary.withValues(alpha: 0.15)
              : colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: highlighted
                ? colorScheme.secondary
                : colorScheme.outline.withValues(alpha: 0.2),
            width: highlighted ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: highlighted ? FontWeight.w600 : FontWeight.w500,
                color: highlighted
                    ? colorScheme.secondary
                    : colorScheme.onSurfaceVariant,
              ),
            ),
            if (isActive && count != null) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: colorScheme.secondary.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    color: colorScheme.secondary,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Style Card — 80dp tile with 11sp label
// ---------------------------------------------------------------------------
class _StyleCard extends StatelessWidget {
  final OutfitData style;
  final bool isSelected;
  final VoidCallback onTap;

  /// Tile edge length; 80 in the horizontal row, cell width in grid mode.
  final double size;

  const _StyleCard({
    required this.style,
    required this.isSelected,
    required this.onTap,
    this.size = 80.0,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    const double borderRadius = 16.0;
    final preview = style.previewImage;
    final isNetwork = preview.startsWith('http');

    // Graceful placeholder while catalog tile images are being generated —
    // a missing asset must never crash the picker.
    Widget placeholder() => Container(
          color: colorScheme.surfaceContainerHighest,
          child: Icon(
            Icons.checkroom,
            size: 26,
            color: isSelected
                ? colorScheme.secondary
                : colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
          ),
        );

    return GestureDetector(
      onTap: onTap,
      child: AnimatedScale(
        scale: isSelected ? 1.0 : 0.95,
        duration: const Duration(milliseconds: 200),
        child: SizedBox(
          width: size,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: size,
                    height: size,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(borderRadius),
                      border: Border.all(
                        color: isSelected
                            ? colorScheme.secondary
                            : colorScheme.outline.withValues(alpha: 0.3),
                        width: isSelected ? 2.5 : 1,
                        strokeAlign: BorderSide.strokeAlignInside,
                      ),
                      boxShadow: isSelected
                          ? [
                              BoxShadow(
                                color: colorScheme.secondary
                                    .withValues(alpha: 0.3),
                                blurRadius: 10,
                                offset: const Offset(0, 2),
                              ),
                            ]
                          : null,
                      color: colorScheme.surfaceContainerHighest,
                    ),
                    child: Padding(
                      padding: EdgeInsets.all(isSelected ? 2 : 0),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(
                          isSelected ? borderRadius - 4 : borderRadius,
                        ),
                        child: isNetwork
                            ? Image.network(
                                preview,
                                fit: BoxFit.cover,
                                width: size,
                                height: size,
                                loadingBuilder:
                                    (context, child, loadingProgress) =>
                                        loadingProgress == null
                                            ? child
                                            : placeholder(),
                                errorBuilder: (context, error, stackTrace) =>
                                    placeholder(),
                              )
                            : Image.asset(
                                preview,
                                fit: BoxFit.cover,
                                width: size,
                                height: size,
                                errorBuilder: (context, error, stackTrace) =>
                                    placeholder(),
                              ),
                      ),
                    ),
                  ),
                  if (style.badge != null)
                    Positioned(
                      top: -5,
                      right: -5,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: colorScheme.secondary,
                          borderRadius: BorderRadius.circular(8),
                          boxShadow: [
                            BoxShadow(
                              color: colorScheme.secondary
                                  .withValues(alpha: 0.4),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Text(
                          style.badge!,
                          style: TextStyle(
                            fontSize: 8,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.3,
                            color: ThemeData.estimateBrightnessForColor(
                                        colorScheme.secondary) ==
                                    Brightness.light
                                ? Colors.black
                                : Colors.white,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              SizedBox(
                height: 28,
                child: Text(
                  style.name,
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.2,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                    color: isSelected
                        ? colorScheme.secondary
                        : colorScheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
