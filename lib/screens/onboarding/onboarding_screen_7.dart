import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import '../../services/outfit_service.dart';
import '../../services/credit_service.dart';
import '../../widgets/paywall_modal.dart';
import 'onboarding_screen_9.dart';

/// Onboarding Screen 7 — second processing screen.
/// Uses the credit-consuming [FirebaseDescribeOutfitService].
/// Tier B/C users (0 credits) hit the paywall here; Tier A users still have
/// their free credits and proceed to the second reveal on Screen 9.
/// Back navigation is blocked while generation is in flight.
class OnboardingScreen7 extends StatefulWidget {
  final Uint8List userImage;
  final String description;

  const OnboardingScreen7({
    super.key,
    required this.userImage,
    required this.description,
  });

  @override
  State<OnboardingScreen7> createState() => _OnboardingScreen7State();
}

class _OnboardingScreen7State extends State<OnboardingScreen7> {
  final DescribeOutfitService _describeService =
      FirebaseDescribeOutfitService();

  late VideoPlayerController _videoController;
  bool _videoInitialized = false;
  bool _isProcessing = true;

  final List<String> _textLines = [
    'Tailoring your next look',
    'Draping fabric to your frame',
    'Rendering the final fit',
  ];

  final List<bool> _lineVisibility = [false, false, false];
  int _activeLineIndex = -1;

  @override
  void initState() {
    super.initState();
    _initializeVideo();
    _startProcessing();
    _animateTextSequence();
  }

  void _initializeVideo() {
    _videoController = VideoPlayerController.asset('assets/videos/screen4.mp4')
      ..setLooping(true)
      ..setVolume(0.0)
      ..initialize().then((_) {
        if (mounted) {
          setState(() => _videoInitialized = true);
          _videoController.play();
        }
      });
  }

  void _animateTextSequence() {
    Future.delayed(const Duration(milliseconds: 200), () {
      if (mounted) {
        setState(() {
          _lineVisibility[0] = true;
          _activeLineIndex = 0;
        });
      }
    });
    Future.delayed(const Duration(milliseconds: 2500), () {
      if (mounted) {
        setState(() {
          _lineVisibility[1] = true;
          _activeLineIndex = 1;
        });
      }
    });
    Future.delayed(const Duration(milliseconds: 5000), () {
      if (mounted) {
        setState(() {
          _lineVisibility[2] = true;
          _activeLineIndex = 2;
        });
      }
    });
  }

  Future<double> _calculateAspectRatio(Uint8List imageBytes) async {
    try {
      final codec = await ui.instantiateImageCodec(imageBytes);
      final frame = await codec.getNextFrame();
      final image = frame.image;
      final ratio = image.width / image.height;
      image.dispose();
      return ratio;
    } catch (_) {
      return 3 / 4;
    }
  }

  Future<void> _startProcessing() async {
    try {
      final aspectRatio = await _calculateAspectRatio(widget.userImage);
      final result = await _describeService.generateFromDescription(
        selfieImage: widget.userImage,
        userDescription: widget.description,
        targetColor: '',
        aspectRatio: aspectRatio,
      );

      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (context) => OnboardingScreen9(
              userImage: widget.userImage,
              resultImage: result,
            ),
          ),
        );
      }
    } on InsufficientCreditsException catch (_) {
      if (mounted) {
        setState(() => _isProcessing = false);
        // Tier B/C path: no credit for the second try → paywall. When it
        // closes (purchased or not), return to the picker (Screen 6) rather
        // than stranding them on this frozen processing screen — if they
        // bought credits they can generate again immediately.
        await PaywallModal.show(context);
        if (mounted) {
          Navigator.of(context).pop();
        }
      }
    } on RateLimitCooldownException catch (_) {
      if (mounted) {
        setState(() => _isProcessing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please wait a moment before trying again'),
            duration: Duration(seconds: 3),
          ),
        );
        Navigator.of(context).pop();
      }
    } on ConcurrentLimitException catch (_) {
      if (mounted) {
        setState(() => _isProcessing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Processing in progress. Please wait...'),
            duration: Duration(seconds: 3),
          ),
        );
        Navigator.of(context).pop();
      }
    } on DescribeOutfitException catch (e) {
      if (mounted) {
        setState(() => _isProcessing = false);
        _showErrorDialog('Generation failed: ${e.message}');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isProcessing = false);
        _showErrorDialog('An unexpected error occurred: $e');
      }
    }
  }

  void _showErrorDialog(String message) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Error'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              Navigator.of(context).pop();
            },
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _videoController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return PopScope(
      canPop: !_isProcessing,
      onPopInvokedWithResult: (bool didPop, dynamic result) {
        if (!didPop) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content:
                  const Text('Please wait while your look is being created'),
              backgroundColor: colorScheme.secondary,
              duration: const Duration(seconds: 2),
            ),
          );
        }
      },
      child: Scaffold(
        backgroundColor: colorScheme.surface,
        body: Stack(
          fit: StackFit.expand,
          children: [
            if (_videoInitialized)
              Opacity(
                opacity: 0.15,
                child: FittedBox(
                  fit: BoxFit.cover,
                  child: SizedBox(
                    width: _videoController.value.size.width,
                    height: _videoController.value.size.height,
                    child: VideoPlayer(_videoController),
                  ),
                ),
              ),
            SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32.0),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(_textLines.length, (index) {
                      return _AnimatedTextLine(
                        text: _textLines[index],
                        isVisible: _lineVisibility[index],
                        isActive: _activeLineIndex == index,
                      );
                    }),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AnimatedTextLine extends StatefulWidget {
  final String text;
  final bool isVisible;
  final bool isActive;

  const _AnimatedTextLine({
    required this.text,
    required this.isVisible,
    required this.isActive,
  });

  @override
  State<_AnimatedTextLine> createState() => _AnimatedTextLineState();
}

class _AnimatedTextLineState extends State<_AnimatedTextLine>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulsateController;
  late Animation<double> _pulsateAnimation;

  @override
  void initState() {
    super.initState();
    _pulsateController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    _pulsateAnimation = Tween<double>(begin: 1.0, end: 0.5).animate(
      CurvedAnimation(parent: _pulsateController, curve: Curves.easeInOut),
    );
  }

  @override
  void didUpdateWidget(_AnimatedTextLine oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      _pulsateController.repeat(reverse: true);
    } else if (!widget.isActive && oldWidget.isActive) {
      _pulsateController.stop();
      _pulsateController.reset();
    }
  }

  @override
  void dispose() {
    _pulsateController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      opacity: widget.isVisible ? 1.0 : 0.0,
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOut,
      child: AnimatedSlide(
        offset: widget.isVisible ? Offset.zero : const Offset(0, 0.15),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOut,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14.0),
          child: AnimatedBuilder(
            animation: _pulsateAnimation,
            builder: (context, child) {
              return Opacity(
                opacity: widget.isActive ? _pulsateAnimation.value : 1.0,
                child: child,
              );
            },
            child: Text(
              widget.text,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w400,
                color: Color(0xFFC5A059),
                height: 1.5,
                letterSpacing: 0.3,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}
