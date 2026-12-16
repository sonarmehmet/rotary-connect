import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Kulüp amblemi. Resmî Rotary logosu bu depoda YOKTUR (marka hakkı sahibine aittir);
/// bunun yerine çarkı çağrıştıran, özgün çizilmiş bir DİŞLİ amblem kullanılır
/// (mavi/altın, 24 diş, 6 kol). Resmî dosya verildiğinde yalnızca [assetPath]
/// vermek yeterlidir (dosyayı `assets/` altına koyup pubspec'e ekleyin).
class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, this.size = 48, this.assetPath});

  final double size;
  final String? assetPath;

  @override
  Widget build(BuildContext context) {
    final path = assetPath;
    if (path != null) {
      return Image.asset(path, width: size, height: size, semanticLabel: 'Kulüp logosu');
    }
    return Semantics(
      label: 'Kulüp amblemi',
      child: CustomPaint(size: Size.square(size), painter: _WheelPainter()),
    );
  }
}

class _WheelPainter extends CustomPainter {
  static const _navy = Color(0xFF00246B);
  static const _gold = Color(0xFFF7A81B);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final gold = Paint()..color = _gold;
    final navy = Paint()..color = _navy;

    // Dişli: 24 diş (altın), gövde halkası (altın), iç halka (mavi).
    const teeth = 24;
    final tooth = Path();
    for (var i = 0; i < teeth; i++) {
      final a = 2 * math.pi * i / teeth;
      final half = math.pi / teeth * 0.55;
      final rIn = r * 0.86;
      final rOut = r;
      tooth
        ..moveTo(c.dx + rIn * math.cos(a - half * 1.3), c.dy + rIn * math.sin(a - half * 1.3))
        ..lineTo(c.dx + rOut * math.cos(a - half), c.dy + rOut * math.sin(a - half))
        ..lineTo(c.dx + rOut * math.cos(a + half), c.dy + rOut * math.sin(a + half))
        ..lineTo(c.dx + rIn * math.cos(a + half * 1.3), c.dy + rIn * math.sin(a + half * 1.3))
        ..close();
    }
    canvas.drawPath(tooth, gold);
    canvas.drawCircle(c, r * 0.9, gold);
    canvas.drawCircle(c, r * 0.72, navy);

    // 6 kol (altın) ve göbek.
    final spoke = Paint()
      ..color = _gold
      ..strokeWidth = r * 0.09
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 6; i++) {
      final a = 2 * math.pi * i / 6 + math.pi / 6;
      canvas.drawLine(
        Offset(c.dx + r * 0.2 * math.cos(a), c.dy + r * 0.2 * math.sin(a)),
        Offset(c.dx + r * 0.68 * math.cos(a), c.dy + r * 0.68 * math.sin(a)),
        spoke,
      );
    }
    canvas.drawCircle(c, r * 0.2, gold);
    canvas.drawCircle(c, r * 0.1, navy);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
