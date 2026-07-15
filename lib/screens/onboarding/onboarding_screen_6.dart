import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../data/outfit_catalog.dart';
import '../../models/outfit_data.dart';
import '../../widgets/outfit_style_island.dart';
import 'onboarding_screen_7.dart';

/// Two selection paths for the outfit picker (mirrors the describe screen).
enum _PickerMode { styles, custom }

/// Onboarding Screen 6 — second style picker.
/// The selfie is passed in and cannot be changed; the user picks another look
/// and generates again. This generation CONSUMES a credit (Tier A users have
/// free credits left; Tier B/C users hit the paywall on Screen 7).
class OnboardingScreen6 extends StatefulWidget {
  final Uint8List userImage;

  const OnboardingScreen6({super.key, required this.userImage});

  @override
  State<OnboardingScreen6> createState() => _OnboardingScreen6State();
}

class _OnboardingScreen6State extends State<OnboardingScreen6> {
  OutfitData? _selectedOutfit;
  _PickerMode _mode = _PickerMode.styles;
  String _description = '';

  final TextEditingController _descriptionController = TextEditingController();
  final FocusNode _descriptionFocusNode = FocusNode();

  bool get _canGenerate => _mode == _PickerMode.styles
      ? _selectedOutfit != null
      : _description.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    // Pre-select the SECOND Trending outfit — the first was the default on
    // the free generation, so this nudges variety while keeping one-tap flow.
    final trending = outfitCatalog['Trending'];
    if (trending != null && trending.length > 1) {
      _selectedOutfit = trending[1];
    } else if (trending != null && trending.isNotEmpty) {
      _selectedOutfit = trending.first;
    }

    _descriptionController.addListener(() {
      setState(() => _description = _descriptionController.text);
    });
    _descriptionFocusNode.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    _descriptionFocusNode.dispose();
    super.dispose();
  }

  void _generateOutfit() {
    if (!_canGenerate) return;
    HapticFeedback.mediumImpact();

    final outfitDescription = _mode == _PickerMode.custom
        ? _description.trim()
        : _selectedOutfit!.prompt;

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => OnboardingScreen7(
          userImage: widget.userImage,
          description: outfitDescription,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: colorScheme.surface,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              children: [
                const SizedBox(height: 16),

                // Headline
                Text(
                  'One more? On us.',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: colorScheme.onSurface,
                    height: 1.2,
                  ),
                  textAlign: TextAlign.center,
                ).animate().fadeIn(duration: 600.ms),
                const SizedBox(height: 8),
                Text(
                  'Pick a different look and see yourself again.',
                  style: TextStyle(
                    fontSize: 14,
                    color: colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                  textAlign: TextAlign.center,
                ).animate().fadeIn(duration: 600.ms, delay: 150.ms),

                const SizedBox(height: 16),

                // Match the first picker and Describe screen photo treatment.
                Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: colorScheme.secondary.withValues(alpha: 0.4),
                      width: 2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: colorScheme.secondary.withValues(alpha: 0.2),
                        blurRadius: 16,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: ClipOval(
                    child: Image.memory(
                      widget.userImage,
                      fit: BoxFit.cover,
                      width: 120,
                      height: 120,
                    ),
                  ),
                ).animate().fadeIn(duration: 400.ms).scale(
                      begin: const Offset(0.9, 0.9),
                      end: const Offset(1.0, 1.0),
                      duration: 400.ms,
                      curve: Curves.easeOut,
                    ),

                const SizedBox(height: 16),

                // Mode selector
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<_PickerMode>(
                    segments: const [
                      ButtonSegment(
                        value: _PickerMode.styles,
                        label: Text('Styles'),
                        icon: Icon(Icons.style_outlined, size: 16),
                      ),
                      ButtonSegment(
                        value: _PickerMode.custom,
                        label: Text('Custom'),
                        icon: Icon(Icons.edit_outlined, size: 16),
                      ),
                    ],
                    selected: {_mode},
                    showSelectedIcon: false,
                    onSelectionChanged: (selection) {
                      HapticFeedback.lightImpact();
                      setState(() {
                        _mode = selection.first;
                        if (_mode == _PickerMode.custom) {
                          _selectedOutfit = null;
                        } else {
                          _descriptionController.clear();
                          _description = '';
                          final trending = outfitCatalog['Trending'];
                          if (trending != null && trending.length > 1) {
                            _selectedOutfit = trending[1];
                          }
                        }
                      });
                    },
                    style: ButtonStyle(
                      visualDensity: VisualDensity.compact,
                      textStyle: WidgetStateProperty.all(
                        const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                      backgroundColor: WidgetStateProperty.resolveWith(
                        (states) => states.contains(WidgetState.selected)
                            ? colorScheme.secondary
                            : colorScheme.surfaceContainerHighest,
                      ),
                      foregroundColor: WidgetStateProperty.resolveWith(
                        (states) => states.contains(WidgetState.selected)
                            ? colorScheme.onSecondary
                            : colorScheme.onSurfaceVariant,
                      ),
                      side: WidgetStateProperty.all(
                        BorderSide(
                          color: colorScheme.outline.withValues(alpha: 0.2),
                        ),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                // Once the selfie is compact, use the remaining height for the
                // same vertical, multi-row gallery shown on Describe and the
                // first onboarding picker.
                Expanded(
                  child: _mode == _PickerMode.styles
                      ? OutfitStyleIsland(
                          expandGrid: true,
                          selectedStyle: _selectedOutfit,
                          onStyleSelected: (style) {
                            setState(() => _selectedOutfit = style);
                          },
                        )
                      : SingleChildScrollView(
                          child: _buildDescriptionInput(theme, colorScheme),
                        ),
                ),

                const SizedBox(height: 12),

                // Generate button
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _canGenerate ? _generateOutfit : null,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(56),
                      backgroundColor: colorScheme.secondary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.auto_awesome, size: 16),
                        SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'SEE IT ON ME',
                            style: TextStyle(
                              fontSize: 12,
                              letterSpacing: 2,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDescriptionInput(ThemeData theme, ColorScheme colorScheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "Tell me what you're dressing for",
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
            color: colorScheme.onSurface,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: _descriptionFocusNode.hasFocus
                  ? colorScheme.secondary
                  : colorScheme.outline.withValues(alpha: 0.2),
              width: _descriptionFocusNode.hasFocus ? 2 : 1,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: TextField(
              controller: _descriptionController,
              focusNode: _descriptionFocusNode,
              maxLines: 3,
              maxLength: 500,
              decoration: InputDecoration(
                hintText: 'Going out tonight, casual but sharp',
                hintStyle: TextStyle(
                  color: colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
                  fontSize: 13,
                ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
                counterStyle: TextStyle(
                  color: colorScheme.onSurfaceVariant,
                  fontSize: 10,
                ),
              ),
              style: TextStyle(color: colorScheme.onSurface, fontSize: 13),
            ),
          ),
        ),
      ],
    );
  }
}
