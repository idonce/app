import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/qr/qr_scanner.dart';

class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen>
    with SingleTickerProviderStateMixin {
  final _controller = MobileScannerController();
  bool _hasScanned = false;
  bool _torchOn = false;
  late final AnimationController _scanLineController;

  @override
  void initState() {
    super.initState();
    _scanLineController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _scanLineController.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_hasScanned) return;
    final barcode = capture.barcodes.firstOrNull;
    if (barcode?.rawValue == null) return;

    log('Barcode detected: format=${barcode!.format}, length=${barcode.rawValue!.length}', name: 'idonce.scan');
    final result = QrParser.parse(barcode.rawValue!);
    log('QR result type: ${result.type}', name: 'idonce.scan');

    switch (result.type) {
      case QrResultType.credentialOffer:
        // Credential Issuance: receive a new credential
        setState(() => _hasScanned = true);
        final offerUri = Uri.encodeComponent(result.offerRequest!.credentialOfferUri);
        log('Routing to /receive-credential', name: 'idonce.scan');
        context.push('/receive-credential?offer_uri=$offerUri').then((_) {
          if (mounted) setState(() => _hasScanned = false);
        });
        break;

      case QrResultType.openid4vp:
        // Credential Presentation: share credentials with a verifier
        setState(() => _hasScanned = true);
        final requestUri = Uri.encodeComponent(result.vpRequest!.requestUri);
        log('Routing to /vp with requestUri', name: 'idonce.scan');
        context.push('/vp?request_uri=$requestUri').then((_) {
          if (mounted) setState(() => _hasScanned = false);
        });
        break;

      case QrResultType.challenge:
        // Legacy flow: JSON challenge
        final challenge = result.challengeData!;
        if (challenge.isExpired) {
          log('Challenge expired', name: 'idonce.scan');
          _showError('This QR code has expired.');
          return;
        }
        setState(() => _hasScanned = true);
        log('Routing to /consent with challenge', name: 'idonce.scan');
        context.push('/consent', extra: challenge.toJson()).then((_) {
          if (mounted) setState(() => _hasScanned = false);
        });
        break;

      case QrResultType.unknown:
        log('Unknown QR format: ${barcode.rawValue!.substring(0, barcode.rawValue!.length.clamp(0, 80))}', name: 'idonce.scan');
        _showError('Unrecognized QR code format.');
        break;
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.warning_amber, color: Colors.white, size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text(message)),
          ],
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text('Scan Challenge'),
        actions: [
          IconButton(
            icon: Icon(_torchOn ? Icons.flash_on : Icons.flash_off),
            onPressed: () {
              _controller.toggleTorch();
              setState(() => _torchOn = !_torchOn);
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          // Camera
          MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
          ),

          // Dark overlay with cutout
          _ScanOverlay(animation: _scanLineController, theme: theme),

          // Instructions
          Positioned(
            bottom: 80,
            left: 24,
            right: 24,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'Point your camera at the verification QR code '
                'shown by the platform.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white, fontSize: 14),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScanOverlay extends StatelessWidget {
  final AnimationController animation;
  final ThemeData theme;

  const _ScanOverlay({required this.animation, required this.theme});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const cutoutSize = 260.0;
        final left = (constraints.maxWidth - cutoutSize) / 2;
        final top = (constraints.maxHeight - cutoutSize) / 2 - 40;

        return Stack(
          children: [
            // Semi-transparent overlay
            ColorFiltered(
              colorFilter: const ColorFilter.mode(
                Colors.black54,
                BlendMode.srcOut,
              ),
              child: Stack(
                children: [
                  Container(
                    decoration: const BoxDecoration(
                      color: Colors.black,
                      backgroundBlendMode: BlendMode.dstOut,
                    ),
                  ),
                  Positioned(
                    left: left,
                    top: top,
                    child: Container(
                      width: cutoutSize,
                      height: cutoutSize,
                      decoration: BoxDecoration(
                        color: Colors.black,
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Corner decorations
            Positioned(
              left: left,
              top: top,
              child: _Corner(color: theme.colorScheme.primary),
            ),
            Positioned(
              right: left,
              top: top,
              child: Transform.flip(
                flipX: true,
                child: _Corner(color: theme.colorScheme.primary),
              ),
            ),
            Positioned(
              left: left,
              bottom: constraints.maxHeight - top - cutoutSize,
              child: Transform.flip(
                flipY: true,
                child: _Corner(color: theme.colorScheme.primary),
              ),
            ),
            Positioned(
              right: left,
              bottom: constraints.maxHeight - top - cutoutSize,
              child: Transform.flip(
                flipX: true,
                flipY: true,
                child: _Corner(color: theme.colorScheme.primary),
              ),
            ),

            // Animated scan line
            AnimatedBuilder(
              animation: animation,
              builder: (context, child) {
                final yOffset = top + animation.value * cutoutSize;
                return Positioned(
                  left: left + 16,
                  top: yOffset,
                  child: Container(
                    width: cutoutSize - 32,
                    height: 2,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.transparent,
                          theme.colorScheme.primary.withValues(alpha: 0.8),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        );
      },
    );
  }
}

class _Corner extends StatelessWidget {
  final Color color;

  const _Corner({required this.color});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 32,
      height: 32,
      child: CustomPaint(
        painter: _CornerPainter(color: color),
      ),
    );
  }
}

class _CornerPainter extends CustomPainter {
  final Color color;

  _CornerPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(Offset(0, 0), Offset(size.width, 0), paint);
    canvas.drawLine(Offset(0, 0), Offset(0, size.height), paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
