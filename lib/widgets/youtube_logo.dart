import 'package:flutter/material.dart';

/// Pictogramme YouTube officiel (rectangle rouge #FF0000, triangle blanc),
/// dessiné en vectoriel : net à toutes les tailles. [height] = hauteur.
class YoutubeLogo extends StatelessWidget {
  final double height;

  const YoutubeLogo({super.key, this.height = 20});

  /// Proportions du pictogramme YouTube (≈ 28 × 20).
  static const double aspect = 1.4;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'YouTube',
      child: CustomPaint(
        size: Size(height * aspect, height),
        painter: const _YoutubeLogoPainter(),
      ),
    );
  }
}

class _YoutubeLogoPainter extends CustomPainter {
  const _YoutubeLogoPainter();

  static const _red = Color(0xFFFF0000);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final body = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.elliptical(w * 0.22, h * 0.3),
    );
    canvas.drawRRect(body, Paint()..color = _red..isAntiAlias = true);
    final play = Path()
      ..moveTo(w * 0.4, h * 0.286)
      ..lineTo(w * 0.4, h * 0.714)
      ..lineTo(w * 0.664, h * 0.5)
      ..close();
    canvas.drawPath(play, Paint()..color = Colors.white..isAntiAlias = true);
  }

  @override
  bool shouldRepaint(covariant _YoutubeLogoPainter oldDelegate) => false;
}
