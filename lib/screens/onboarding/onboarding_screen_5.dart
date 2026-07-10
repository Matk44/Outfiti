import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:gal/gal.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../providers/gallery_refresh_notifier.dart';
import '../../services/credit_service.dart';
import '../ai_try_on_screen.dart'; // Import for BeforeAfterSlider
import 'onboarding_screen_6.dart';

/// Onboarding Screen 5 - Result display with before/after slider
/// Shows the generated outfit with save and continue options
class OnboardingScreen5 extends StatefulWidget {
  final Uint8List userImage;
  final Uint8List resultImage;

  const OnboardingScreen5({
    super.key,
    required this.userImage,
    required this.resultImage,
  });

  @override
  State<OnboardingScreen5> createState() => _OnboardingScreen5State();
}

class _OnboardingScreen5State extends State<OnboardingScreen5>
    with SingleTickerProviderStateMixin {
  double _sliderPosition = 0.75; // Start at 3/4 to tease the reveal
  bool _hasUserInteracted = false; // Track if user has started sliding
  bool _isResultSaved = false; // Track if current result has been saved

  // Animation controller for reveal
  late AnimationController _revealController;
  late Animation<double> _scaleAnimation;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _revealController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _scaleAnimation = Tween<double>(begin: 0.95, end: 1.0).animate(
      CurvedAnimation(parent: _revealController, curve: Curves.easeOutCubic),
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _revealController, curve: Curves.easeOut),
    );

    // Trigger reveal animation
    _revealController.forward();

    // Ask Tier B/C users for a review here, at their first (and only) wow
    // moment. They start with 0 credits, so they hit the paywall on Screen 7
    // and never reach the Screen 9 review prompt. Tier A still has a credit
    // for the second generation, so we defer to Screen 9 for them.
    // Delayed so the result lands before the native prompt appears.
    Future.delayed(const Duration(milliseconds: 1800), () {
      if (mounted) _maybeRequestReviewAtFirstWow();
    });
  }

  /// Requests the native review prompt for users who will NOT reach Screen 9
  /// (Tier B/C, i.e. no credit left for a second onboarding generation).
  /// Shares the once-per-lifetime `review_requested` flag with Screen 9, so a
  /// user is never asked twice.
  Future<void> _maybeRequestReviewAtFirstWow() async {
    try {
      final credits = await CreditService().getCredits();
      if (!mounted) return;
      // Tier A (has a credit for the 2nd generation) is handled on Screen 9.
      if (credits.credits >= 1) return;

      final prefs = await SharedPreferences.getInstance();
      final alreadyRequested = prefs.getBool('review_requested') ?? false;
      if (alreadyRequested) return;

      final inAppReview = InAppReview.instance;
      if (!await inAppReview.isAvailable()) return;

      await inAppReview.requestReview();
      await prefs.setBool('review_requested', true);
    } catch (e) {
      debugPrint('Screen5 review request failed: $e');
    }
  }

  @override
  void dispose() {
    _revealController.dispose();
    super.dispose();
  }

  // Save result image to gallery
  Future<void> _saveToGallery() async {
    try {
      // Save image to Outfiti album for easy gallery retrieval
      await Gal.putImageBytes(widget.resultImage, album: 'Outfiti');

      if (mounted) {
        setState(() {
          _isResultSaved = true;
        });
        // Trigger gallery refresh so new image appears immediately
        context.read<GalleryRefreshNotifier>().triggerRefresh();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Image saved to gallery successfully!'),
            backgroundColor: Theme.of(context).colorScheme.secondary,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to save image: $e'),
            backgroundColor: Theme.of(context).colorScheme.error,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  // Navigate to the second style picker, passing the selfie so no re-upload needed.
  void _continueToNextScreen() {
    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => OnboardingScreen6(userImage: widget.userImage),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      backgroundColor: colorScheme.surface,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    // Headline and subtext
                    Column(
                      children: [
                        Text(
                          "That's really you.",
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                            color: colorScheme.onSurface,
                            height: 1.2,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Same you. New outfit. No filters.',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w400,
                            color: colorScheme.onSurfaceVariant,
                            height: 1.4,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    )
                        .animate()
                        .fadeIn(duration: 600.ms)
                        .scale(
                          begin: const Offset(0.95, 0.95),
                          end: const Offset(1.0, 1.0),
                          duration: 600.ms,
                          curve: Curves.easeOut,
                        ),

                    const SizedBox(height: 32),

                    // Result image with before/after slider
                    Container(
                      constraints: const BoxConstraints(maxHeight: 500),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: colorScheme.secondary.withValues(alpha: 0.15),
                            blurRadius: 40,
                            offset: const Offset(0, 10),
                          ),
                        ],
                        border: Border.all(
                          color: colorScheme.outline.withValues(alpha: 0.2),
                          width: 1,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: AnimatedBuilder(
                          animation: _revealController,
                          builder: (context, child) {
                            return Transform.scale(
                              scale: _scaleAnimation.value,
                              child: Opacity(
                                opacity: _fadeAnimation.value,
                                child: child,
                              ),
                            );
                          },
                          child: BeforeAfterSlider(
                            beforeImage: widget.userImage,
                            afterImage: widget.resultImage,
                            sliderPosition: _sliderPosition,
                            showFingerPrompt: !_hasUserInteracted,
                            onSliderChanged: (value) {
                              HapticFeedback.selectionClick();
                              setState(() {
                                _sliderPosition = value;
                                if (!_hasUserInteracted) {
                                  _hasUserInteracted = true;
                                }
                              });
                            },
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 24),

                    // Slide to compare hint
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.touch_app,
                          size: 14,
                          color: colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'SLIDE TO COMPARE',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 2,
                            color: colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
                          ),
                        ),
                      ],
                    ).animate().fadeIn(duration: 600.ms, delay: 300.ms),
                  ],
                ),
              ),
            ),

            // Bottom action buttons
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: colorScheme.surface,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 10,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _isResultSaved ? null : _saveToGallery,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(56),
                        side: BorderSide(
                          color: colorScheme.outline.withValues(alpha: 0.3),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            _isResultSaved ? Icons.check_circle : Icons.save_alt,
                            size: 18,
                            color: colorScheme.secondary,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _isResultSaved ? 'SAVED' : 'SAVE LOOK',
                            style: TextStyle(
                              fontSize: 12,
                              letterSpacing: 2,
                              color: colorScheme.secondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: FilledButton(
                      onPressed: _continueToNextScreen,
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
                              'TRY ANOTHER STYLE',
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
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
