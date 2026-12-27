import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Decorative top-left teal corner curve and bottom scalloped wave for Login.
class AuthBackgroundShell extends StatelessWidget {
  const AuthBackgroundShell({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? const Color(0xFF0F4C44) : AppColors.primary;
    final secondaryAccent = isDark
        ? const Color(0xFF19685D)
        : const Color(0xFF159A8B);

    return Scaffold(
      body: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            child: IgnorePointer(
              child: CustomPaint(
                size: const Size(120, 120),
                painter: _TopLeftCornerPainter(
                  primary: accent,
                  secondary: secondaryAccent,
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: IgnorePointer(
              child: CustomPaint(
                size: const Size(double.infinity, 34),
                painter: _BottomScallopWavePainter(color: accent),
              ),
            ),
          ),
          SafeArea(child: child),
        ],
      ),
    );
  }
}

class _TopLeftCornerPainter extends CustomPainter {
  const _TopLeftCornerPainter({required this.primary, required this.secondary});

  final Color primary;
  final Color secondary;

  @override
  void paint(Canvas canvas, Size size) {
    final backPaint = Paint()..color = secondary.withValues(alpha: 0.45);
    final backPath = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width * 0.85, 0)
      ..quadraticBezierTo(
        size.width * 0.55,
        size.height * 0.42,
        0,
        size.height * 0.68,
      )
      ..close();
    canvas.drawPath(backPath, backPaint);

    final frontPaint = Paint()..color = primary;
    final frontPath = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width * 0.56, 0)
      ..quadraticBezierTo(
        size.width * 0.42,
        size.height * 0.36,
        0,
        size.height * 0.5,
      )
      ..close();
    canvas.drawPath(frontPath, frontPaint);
  }

  @override
  bool shouldRepaint(covariant _TopLeftCornerPainter oldDelegate) =>
      oldDelegate.primary != primary || oldDelegate.secondary != secondary;
}

class _BottomScallopWavePainter extends CustomPainter {
  const _BottomScallopWavePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final path = Path()..moveTo(0, size.height);
    const bumps = 7;
    final bumpWidth = size.width / bumps;
    path.lineTo(0, size.height * 0.55);
    for (var i = 0; i < bumps; i++) {
      final startX = i * bumpWidth;
      final midX = startX + bumpWidth / 2;
      final endX = startX + bumpWidth;
      final peakY = i.isEven ? 4.0 : 10.0;
      path.quadraticBezierTo(midX, peakY, endX, size.height * 0.6);
    }
    path.lineTo(size.width, size.height);
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _BottomScallopWavePainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Original vector doctor illustration on a soft teal halo.
class DoctorIllustration extends StatelessWidget {
  const DoctorIllustration({super.key, this.height = 156});

  final double height;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      label: 'Healthcare doctors illustration',
      child: SizedBox(
        height: height,
        width: height * 1.25,
        child: CustomPaint(painter: _DoctorIllustrationPainter(isDark: isDark)),
      ),
    );
  }
}

class _DoctorIllustrationPainter extends CustomPainter {
  const _DoctorIllustrationPainter({required this.isDark});

  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final haloPaint = Paint()
      ..color = isDark
          ? AppColors.primary.withValues(alpha: 0.25)
          : AppColors.primaryTint;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.5, h * 0.54),
        width: w * 0.82,
        height: h * 0.82,
      ),
      haloPaint,
    );

    final skin = Paint()..color = const Color(0xFFF3C6A5);
    final hair = Paint()..color = const Color(0xFF1F2D3D);
    final coat = Paint()
      ..color = isDark ? const Color(0xFFE5ECEB) : Colors.white;
    final coatShadow = Paint()..color = const Color(0xFFDCE7E5);
    final scrubTeal = Paint()..color = AppColors.primary;
    final stethoscope = Paint()
      ..color = AppColors.primaryDark
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;

    // Left doctor (male)
    final d1x = w * 0.36;
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTWH(d1x - 28, h * 0.44, 56, h * 0.46),
        topLeft: const Radius.circular(22),
        topRight: const Radius.circular(22),
      ),
      coat,
    );
    canvas.drawPath(
      Path()
        ..moveTo(d1x - 10, h * 0.44)
        ..lineTo(d1x + 10, h * 0.44)
        ..lineTo(d1x, h * 0.64)
        ..close(),
      scrubTeal,
    );
    canvas.drawCircle(Offset(d1x, h * 0.29), 16, skin);
    canvas.drawArc(
      Rect.fromCircle(center: Offset(d1x, h * 0.26), radius: 16.5),
      3.0,
      3.3,
      true,
      hair,
    );
    canvas.drawArc(
      Rect.fromCenter(center: Offset(d1x, h * 0.48), width: 26, height: 22),
      0.1,
      2.9,
      false,
      stethoscope,
    );

    // Right doctor (female)
    final d2x = w * 0.65;
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTWH(d2x - 24, h * 0.48, 48, h * 0.42),
        topLeft: const Radius.circular(20),
        topRight: const Radius.circular(20),
      ),
      coatShadow,
    );
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTWH(d2x - 22, h * 0.48, 44, h * 0.42),
        topLeft: const Radius.circular(18),
        topRight: const Radius.circular(18),
      ),
      coat,
    );
    canvas.drawPath(
      Path()
        ..moveTo(d2x - 8, h * 0.48)
        ..lineTo(d2x + 8, h * 0.48)
        ..lineTo(d2x, h * 0.65)
        ..close(),
      scrubTeal,
    );
    canvas.drawCircle(Offset(d2x, h * 0.34), 14.5, skin);
    canvas.drawArc(
      Rect.fromCircle(center: Offset(d2x, h * 0.31), radius: 15.5),
      2.8,
      3.7,
      true,
      hair,
    );
    canvas.drawCircle(Offset(d2x + 12, h * 0.25), 6, hair);
  }

  @override
  bool shouldRepaint(covariant _DoctorIllustrationPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}
