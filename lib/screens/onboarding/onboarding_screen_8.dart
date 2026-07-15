import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/gestures.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:video_player/video_player.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../providers/theme_provider.dart';
import '../../services/revenuecat_service.dart';
import '../../services/credit_service.dart';
import '../../services/onboarding_service.dart';
import '../../widgets/purchase_success_screen.dart';
import '../../navigation/home_navbar.dart';

class OnboardingScreen8 extends StatefulWidget {
  const OnboardingScreen8({super.key});

  @override
  State<OnboardingScreen8> createState() => _OnboardingScreen8State();
}

class _OnboardingScreen8State extends State<OnboardingScreen8> {
  // Credit packs only. 0 = 40 (Best Value), 1 = 15, 2 = 5 (Starter).
  int _selectedPlan = 1;
  bool _isLoading = true;
  bool _isPurchasing = false;
  bool _isRestoring = false;
  bool _isVideoInitialized = false;
  bool _isSkipping = false;
  Offerings? _offerings;
  String? _error;

  final RevenueCatService _revenueCatService = RevenueCatService();
  final CreditService _creditService = CreditService();
  final OnboardingService _onboardingService = OnboardingService();
  late VideoPlayerController _videoController;

  @override
  void initState() {
    super.initState();
    _initializeVideo();
    _loadOfferings();
  }

  Future<void> _initializeVideo() async {
    _videoController =
        VideoPlayerController.asset('assets/videos/splash_video.mp4');

    try {
      await _videoController.initialize();
      if (mounted) {
        setState(() {
          _isVideoInitialized = true;
        });

        // Play the video once
        _videoController.play();

        // Listen for video completion and pause on final frame
        _videoController.addListener(() {
          if (_videoController.value.position >=
              _videoController.value.duration) {
            if (mounted) {
              _videoController.pause();
            }
          }
        });
      }
    } catch (e) {
      debugPrint('Error initializing video: $e');
    }
  }

  Future<void> _loadOfferings() async {
    try {
      // Get current Firebase user ID
      final firebaseUid = FirebaseAuth.instance.currentUser?.uid;
      if (firebaseUid == null) {
        throw Exception('User not authenticated');
      }

      // Load offerings with Firebase UID to ensure proper user tracking
      final offerings =
          await _revenueCatService.getOfferings(firebaseUid: firebaseUid);
      if (mounted) {
        setState(() {
          _offerings = offerings;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading offerings: $e');
      if (mounted) {
        setState(() {
          _error = 'Could not load credit options';
          _isLoading = false;
        });
      }
    }
  }

  /// RevenueCat package identifier + credit amount for the selected pack.
  (String, int) _packForPlan(int plan) {
    switch (plan) {
      case 0:
        return ('\$rc_stylecredits_40pack', 40);
      case 2:
        return ('\$rc_stylecredits_5pack', 5);
      case 1:
      default:
        return ('\$rc_stylecredits', 15);
    }
  }

  Future<void> _handlePurchase() async {
    if (_offerings?.current == null || _isPurchasing) return;

    setState(() {
      _isPurchasing = true;
      _error = null;
    });

    try {
      // Current credits BEFORE purchase (for the success animation).
      final previousCredits = await _creditService.getCredits();
      final previousCreditCount = previousCredits.credits;

      final (packageIdentifier, creditsAmount) = _packForPlan(_selectedPlan);

      // Find the selected credit-pack package (RevenueCat resolves the right
      // store product per platform — OS-agnostic).
      final package = _offerings!.current!.availablePackages
          .where((p) => p.identifier == packageIdentifier)
          .firstOrNull;
      if (package == null) {
        throw Exception('Credit package not available');
      }

      // 1. Purchase via RevenueCat.
      final customerInfo = await _revenueCatService.purchasePackage(package);

      // 2. Pull the store transaction id for this product (most recent).
      final productId = package.storeProduct.identifier;
      final matching = customerInfo.nonSubscriptionTransactions
          .where((t) => t.productIdentifier == productId)
          .toList();
      if (matching.isEmpty) {
        throw Exception('Transaction not found in purchase response');
      }
      final transaction = matching.reduce((a, b) =>
          DateTime.parse(a.purchaseDate).isAfter(DateTime.parse(b.purchaseDate))
              ? a
              : b);
      if (transaction.transactionIdentifier.isEmpty) {
        throw Exception('Transaction ID not found in purchase response');
      }

      // 3. Grant credits (backend maps product id -> credits).
      final functions = FirebaseFunctions.instance;
      await functions.httpsCallable('grantCreditPack').call({
        'productId': productId,
        'transactionId': transaction.transactionIdentifier,
      });

      // 4. Mark onboarding complete (a purchase counts as signing up).
      await _onboardingService.completeOnboarding(signedUp: true);

      // 5. Success! Show animated counter, then go home.
      if (mounted) {
        await PurchaseSuccessScreen.show(
          context,
          previousCredits: previousCreditCount,
          creditsAdded: creditsAmount,
          planName: '$creditsAmount Style Credits',
        );
        if (mounted) {
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (context) => const HomeNavBar()),
            (route) => false,
          );
        }
      }
    } on PlatformException catch (e) {
      // Ignore user cancellation; surface other failures.
      final errorCode = PurchasesErrorHelper.getErrorCode(e);
      if (errorCode != PurchasesErrorCode.purchaseCancelledError) {
        if (mounted) {
          setState(() => _error = 'Purchase failed. Please try again.');
        }
      }
    } catch (e) {
      debugPrint('Purchase error: $e');
      if (mounted) {
        setState(() => _error = 'Something went wrong. Please try again.');
      }
    } finally {
      if (mounted) {
        setState(() => _isPurchasing = false);
      }
    }
  }

  Future<void> _handleRestore() async {
    if (_isRestoring) return;

    setState(() {
      _isRestoring = true;
      _error = null;
    });

    try {
      final customerInfo = await _revenueCatService.restorePurchases();

      if (_revenueCatService.hasProEntitlement(customerInfo)) {
        // Wait for RevenueCat to sync (important for validation)
        debugPrint('Waiting for RevenueCat to sync restore data...');
        await Future.delayed(const Duration(seconds: 2));

        // Sync with backend using restore-specific function (does NOT grant extra credits)
        final productId = _revenueCatService.getActiveProductId(customerInfo);
        if (productId != null) {
          final functions = FirebaseFunctions.instance;
          await functions.httpsCallable('handleRestorePurchase').call({
            'productId': productId,
          });
        }

        // Mark onboarding as completed with signedUpDuringOnboarding = true
        await _onboardingService.completeOnboarding(signedUp: true);

        if (mounted) {
          // Navigate to home
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (context) => const HomeNavBar()),
            (route) => false,
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('No active subscription found.'),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('Restore error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not restore purchases. Please try again.'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isRestoring = false);
      }
    }
  }

  Future<void> _handleSkip() async {
    if (_isSkipping) return;

    setState(() {
      _isSkipping = true;
    });

    try {
      // Complete onboarding without purchase
      await _onboardingService.completeOnboarding(signedUp: false);

      if (mounted) {
        // Navigate to home
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (context) => const HomeNavBar()),
          (route) => false,
        );
      }
    } catch (e) {
      debugPrint('Skip error: $e');
      if (mounted) {
        setState(() => _isSkipping = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final colorScheme = Theme.of(context).colorScheme;
    final accent = colorScheme.secondary;
    final isDark = themeProvider.isDarkTheme;
    final theme = themeProvider.currentThemeColors;

    return Scaffold(
      body: Stack(
        children: [
          // Full-screen background video
          if (_isVideoInitialized)
            SizedBox.expand(
              child: FittedBox(
                fit: BoxFit.cover,
                child: SizedBox(
                  width: _videoController.value.size.width,
                  height: _videoController.value.size.height,
                  child: Transform.translate(
                    offset: const Offset(-30,
                        0), // Shift left to center subject (adjust as needed)
                    child: Transform.scale(
                      scale: 1.15, // Zoom in slightly (adjust as needed)
                      child: VideoPlayer(_videoController),
                    ),
                  ),
                ),
              ),
            ),

          // Fallback gradient background if video not loaded
          if (!_isVideoInitialized)
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: isDark
                      ? [theme['background']!, theme['primary']!]
                      : [theme['background']!, theme['background']!],
                ),
              ),
            ),

          // Dark gradient overlay for readability
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.3),
                  Colors.black.withValues(alpha: 0.5),
                  Colors.black.withValues(alpha: 0.7),
                ],
              ),
            ),
          ),

          // Content on top
          SafeArea(
            child: Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
              child: Column(
                children: [
                  // Header with close button
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      _buildCloseButton(accent),
                    ],
                  ),

                  const Spacer(flex: 3),

                  // Title
                  _buildTitle(colorScheme, accent, isDark),

                  const SizedBox(height: 6),

                  // Subtitle
                  _buildSubtitle(colorScheme),

                  const SizedBox(height: 10),

                  // Features
                  _buildFeatures(accent, colorScheme),

                  const SizedBox(height: 10),

                  // Credit Info
                  _buildCreditInfo(accent, colorScheme),

                  const SizedBox(height: 10),

                  // Pricing Cards
                  _buildPricingCards(
                      colorScheme, accent, isDark, themeProvider),

                  const SizedBox(height: 6),

                  // Free tier
                  _buildFreeTier(colorScheme),

                  const SizedBox(height: 10),

                  // CTA Button
                  _buildCTAButton(accent, themeProvider),

                  const SizedBox(height: 6),

                  // Terms
                  _buildTerms(colorScheme),

                  const SizedBox(height: 4),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCloseButton(Color accent) {
    return GestureDetector(
      onTap: _isSkipping ? null : _handleSkip,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: _isSkipping
            ? SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: accent.withValues(alpha: 0.8),
                ),
              )
            : Icon(
                Icons.close,
                size: 28,
                color: Colors.white.withValues(alpha: 0.9),
              ),
      ),
    );
  }

  @override
  void dispose() {
    _videoController.dispose();
    super.dispose();
  }

  Widget _buildTitle(ColorScheme colorScheme, Color accent, bool isDark) {
    return Text(
      'Try On Any Outfit Instantly',
      textAlign: TextAlign.center,
      style: GoogleFonts.playfairDisplay(
        fontSize: 22,
        fontWeight: FontWeight.bold,
        color: Colors.white,
        height: 1.2,
        shadows: [
          Shadow(
            color: Colors.black.withValues(alpha: 0.5),
            offset: const Offset(0, 2),
            blurRadius: 8,
          ),
        ],
      ),
    );
  }

  Widget _buildSubtitle(ColorScheme colorScheme) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Text(
        'See how any outfit looks on you before you buy.',
        textAlign: TextAlign.center,
        style: GoogleFonts.plusJakartaSans(
          fontSize: 12,
          color: Colors.white.withValues(alpha: 0.85),
          height: 1.3,
          shadows: [
            Shadow(
              color: Colors.black.withValues(alpha: 0.5),
              offset: const Offset(0, 1),
              blurRadius: 4,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFeatures(Color accent, ColorScheme colorScheme) {
    final features = [
      'AI-powered virtual fitting room',
      'Photorealistic outfit previews',
      'Shop smarter, return less',
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        children: features
            .map((f) => Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      Icon(Icons.check_circle, size: 16, color: accent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          f,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: Colors.white.withValues(alpha: 0.9),
                            shadows: [
                              Shadow(
                                color: Colors.black.withValues(alpha: 0.5),
                                offset: const Offset(0, 1),
                                blurRadius: 4,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ))
            .toList(),
      ),
    );
  }

  Widget _buildCreditInfo(Color accent, ColorScheme colorScheme) {
    return Column(
      children: [
        Text(
          'STYLE CREDITS',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 9,
            fontWeight: FontWeight.w700,
            color: accent,
            letterSpacing: 1.3,
            shadows: [
              Shadow(
                color: Colors.black.withValues(alpha: 0.5),
                offset: const Offset(0, 1),
                blurRadius: 4,
              ),
            ],
          ),
        ),
        const SizedBox(height: 2),
        Text(
          '1 Credit = 1 outfit try-on',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 10,
            color: Colors.white.withValues(alpha: 0.75),
            shadows: [
              Shadow(
                color: Colors.black.withValues(alpha: 0.5),
                offset: const Offset(0, 1),
                blurRadius: 4,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPricingCards(
    ColorScheme colorScheme,
    Color accent,
    bool isDark,
    ThemeProvider themeProvider,
  ) {
    // Live prices from RevenueCat (fallbacks used only if offerings fail to load).
    final pack40 = _offerings?.current?.availablePackages
        .where((p) => p.identifier == '\$rc_stylecredits_40pack')
        .firstOrNull;
    final pack15 = _offerings?.current?.availablePackages
        .where((p) => p.identifier == '\$rc_stylecredits')
        .firstOrNull;
    final pack5 = _offerings?.current?.availablePackages
        .where((p) => p.identifier == '\$rc_stylecredits_5pack')
        .firstOrNull;

    final price40 = pack40?.storeProduct.priceString ?? '\$14.99';
    final price15 = pack15?.storeProduct.priceString ?? '\$6.99';
    final price5 = pack5?.storeProduct.priceString ?? '\$3.99';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          // 40 Style Credits — Best Value
          _buildPlanCard(
            isSelected: _selectedPlan == 0,
            title: '40 Style Credits',
            price: price40,
            period: 'one-time',
            subtitle: 'Best price per credit',
            badge: 'Best Value',
            colorScheme: colorScheme,
            accent: accent,
            isDark: isDark,
            themeProvider: themeProvider,
            onTap: () => setState(() => _selectedPlan = 0),
          ),

          const SizedBox(height: 12),

          // 15 Style Credits
          _buildPlanCard(
            isSelected: _selectedPlan == 1,
            title: '15 Style Credits',
            price: price15,
            period: 'one-time',
            subtitle: 'Our most popular pack',
            badge: null,
            colorScheme: colorScheme,
            accent: accent,
            isDark: isDark,
            themeProvider: themeProvider,
            onTap: () => setState(() => _selectedPlan = 1),
          ),

          const SizedBox(height: 12),

          // 5 Style Credits — Starter
          _buildPlanCard(
            isSelected: _selectedPlan == 2,
            title: '5 Style Credits',
            price: price5,
            period: 'one-time',
            subtitle: 'Try it out',
            badge: null,
            colorScheme: colorScheme,
            accent: accent,
            isDark: isDark,
            themeProvider: themeProvider,
            onTap: () => setState(() => _selectedPlan = 2),
          ),
        ],
      ),
    );
  }

  Widget _buildPlanCard({
    required bool isSelected,
    required String title,
    required String price,
    required String period,
    required String subtitle,
    required String? badge,
    required ColorScheme colorScheme,
    required Color accent,
    required bool isDark,
    required ThemeProvider themeProvider,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isSelected
                  ? Colors.white.withValues(alpha: 0.15)
                  : Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color:
                    isSelected ? accent : Colors.white.withValues(alpha: 0.2),
                width: 2,
              ),
              boxShadow: isSelected
                  ? [
                      BoxShadow(
                        color: accent.withValues(alpha: 0.3),
                        blurRadius: 16,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              children: [
                // Radio indicator
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSelected
                          ? accent
                          : Colors.white.withValues(alpha: 0.4),
                      width: 2,
                    ),
                    color: isSelected ? accent : Colors.transparent,
                  ),
                  child: isSelected
                      ? const Icon(
                          Icons.check,
                          size: 15,
                          color: Colors.white,
                        )
                      : null,
                ),

                const SizedBox(width: 14),

                // Plan details
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              title,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              subtitle,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 11,
                                color: Colors.white.withValues(alpha: 0.65),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            price,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            period,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 11,
                              color: Colors.white.withValues(alpha: 0.7),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Discount badge
          if (badge != null)
            Positioned(
              top: -10,
              right: 12,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [accent, accent.withValues(alpha: 0.8)],
                  ),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.5),
                      blurRadius: 12,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Text(
                  badge,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: ThemeData.estimateBrightnessForColor(accent) ==
                            Brightness.light
                        ? Colors.black
                        : Colors.white,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildFreeTier(ColorScheme colorScheme) {
    return Text(
      'Style Credits are one-time purchases and never expire',
      style: GoogleFonts.plusJakartaSans(
        fontSize: 10,
        color: Colors.white.withValues(alpha: 0.6),
        shadows: [
          Shadow(
            color: Colors.black.withValues(alpha: 0.5),
            offset: const Offset(0, 1),
            blurRadius: 4,
          ),
        ],
      ),
    );
  }

  Widget _buildCTAButton(Color accent, ThemeProvider themeProvider) {
    const buttonText = 'Continue';
    final isDisabled =
        _isLoading || _isPurchasing || _offerings?.current == null;

    final textColor =
        ThemeData.estimateBrightnessForColor(accent) == Brightness.light
            ? Colors.black
            : Colors.white;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 0),
      child: Column(
        children: [
          // Error message
          if (_error != null) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                _error!,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11,
                  color: Colors.red,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ],
          // Purchase button
          GestureDetector(
            onTap: isDisabled ? null : _handlePurchase,
            child: AnimatedOpacity(
              opacity: isDisabled ? 0.6 : 1.0,
              duration: const Duration(milliseconds: 200),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 16),
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.35),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (_isPurchasing) ...[
                      SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'Processing...',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: textColor,
                        ),
                      ),
                    ] else if (_isLoading) ...[
                      SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'Loading...',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: textColor,
                        ),
                      ),
                    ] else ...[
                      Text(
                        buttonText,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        Icons.arrow_forward,
                        size: 18,
                        color: textColor,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTerms(ColorScheme colorScheme) {
    final accent = colorScheme.secondary;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          RichText(
            textAlign: TextAlign.center,
            text: TextSpan(
              style: GoogleFonts.plusJakartaSans(
                fontSize: 9,
                color: Colors.white.withValues(alpha: 0.5),
                height: 1.3,
                shadows: [
                  Shadow(
                    color: Colors.black.withValues(alpha: 0.5),
                    offset: const Offset(0, 1),
                    blurRadius: 4,
                  ),
                ],
              ),
              children: [
                const TextSpan(
                  text:
                      'One-time purchase — no subscription. Credits never expire.\n',
                ),
                TextSpan(
                  text: 'Terms of Use',
                  style: TextStyle(
                    color: accent,
                    decoration: TextDecoration.underline,
                    decorationColor: accent,
                  ),
                  recognizer: TapGestureRecognizer()
                    ..onTap = () async {
                      final uri = Uri.parse(
                          'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/');
                      if (await canLaunchUrl(uri)) {
                        await launchUrl(uri,
                            mode: LaunchMode.externalApplication);
                      }
                    },
                ),
                const TextSpan(text: ' & '),
                TextSpan(
                  text: 'Privacy Policy',
                  style: TextStyle(
                    color: accent,
                    decoration: TextDecoration.underline,
                    decorationColor: accent,
                  ),
                  recognizer: TapGestureRecognizer()
                    ..onTap = () async {
                      final uri = Uri.parse(
                          'https://matk44.github.io/outfiti-support/outfiti_privacy_policy.html');
                      if (await canLaunchUrl(uri)) {
                        await launchUrl(uri,
                            mode: LaunchMode.externalApplication);
                      }
                    },
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Skip for Now button
              GestureDetector(
                onTap: _isSkipping ? null : _handleSkip,
                child: _isSkipping
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: accent.withValues(alpha: 0.8),
                        ),
                      )
                    : Text(
                        'Skip for Now',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: Colors.white.withValues(alpha: 0.7),
                          shadows: [
                            Shadow(
                              color: Colors.black.withValues(alpha: 0.5),
                              offset: const Offset(0, 1),
                              blurRadius: 4,
                            ),
                          ],
                        ),
                      ),
              ),

              const SizedBox(width: 20),

              // Restore button
              GestureDetector(
                onTap: _isRestoring ? null : _handleRestore,
                child: _isRestoring
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: accent.withValues(alpha: 0.8),
                        ),
                      )
                    : Text(
                        'Restore',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: accent,
                          decoration: TextDecoration.underline,
                          decorationColor: accent,
                          shadows: [
                            Shadow(
                              color: Colors.black.withValues(alpha: 0.5),
                              offset: const Offset(0, 1),
                              blurRadius: 4,
                            ),
                          ],
                        ),
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
