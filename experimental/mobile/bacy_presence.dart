import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Decorative identity, not a fabricated connection or activity indicator.
/// The live voice surface supplies real energy from its existing audio state.
class BacyPresence extends StatefulWidget {
  const BacyPresence({super.key, this.animate = true});
  final bool animate;
  @override
  State<BacyPresence> createState() => _BacyPresenceState();
}

class _BacyPresenceState extends State<BacyPresence> with SingleTickerProviderStateMixin {
  late final _motion = AnimationController(vsync: this,
    duration: const Duration(seconds: 14));
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _configure();
  }
  @override
  void didUpdateWidget(covariant BacyPresence oldWidget) {
    super.didUpdateWidget(oldWidget);
    _configure();
  }
  void _configure() {
    if (widget.animate && !MediaQuery.disableAnimationsOf(context)) {
      if (!_motion.isAnimating) _motion.repeat();
    } else {
      _motion.stop();
    }
  }
  @override
  void dispose() { _motion.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(label: 'BACY abstract silver sculpture', image: true,
      child: RepaintBoundary(child: AnimatedBuilder(animation: _motion,
        builder: (_, __) => CustomPaint(painter: BacyPresencePainter(
          phase: _motion.value, energy: 0, accent: scheme.primary,
          dark: scheme.brightness == Brightness.dark),
          child: const SizedBox.expand()))));
  }
}

class BacyPresencePainter extends CustomPainter {
  const BacyPresencePainter({required this.phase, required this.energy,
    required this.accent, required this.dark});
  final double phase, energy;
  final Color accent;
  final bool dark;

  Color _tone(Color silver, [double tint = .08]) => Color.lerp(silver, accent, tint)!;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final scale = math.min(size.width, size.height) / 320;
    final t = phase * math.pi * 2;
    final response = energy.clamp(0.0, 1.8).toDouble();
    final drift = math.sin(t);
    final fold = math.cos(t);
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(scale);
    // Soft ambient contact shadow; no glow or circular border.
    final shadow = Rect.fromCenter(center: const Offset(1, 121), width: 212, height: 28);
    canvas.drawOval(shadow, Paint()..shader = RadialGradient(colors: [
      Colors.black.withValues(alpha: dark ? .34 : .13), Colors.transparent,
    ]).createShader(shadow));
    canvas.translate(0, 4 * drift);
    canvas.rotate(.07 * drift);
    canvas.scale(1 + .026 * response);
    final frame = const Rect.fromLTRB(-132, -139, 132, 126);

    // An asymmetrical folded sheet, with a continuous metallic silhouette.
    final outer = Path()
      ..moveTo(-104, -37)
      ..cubicTo(-139, -86, -83, -137, -14 + 8 * drift, -128)
      ..cubicTo(43, -122, 45, -87, 99, -63)
      ..cubicTo(139, -43, 133, 11, 106, 43)
      ..cubicTo(82, 77, 42, 73, 18, 105)
      ..cubicTo(-16, 145, -81, 112, -86, 72)
      ..cubicTo(-92, 32, -73, 11, -104, -37)
      ..close();
    canvas.drawPath(outer, Paint()..shader = LinearGradient(
      begin: const Alignment(-.9,-.8), end: const Alignment(.85,.95),
      colors: [
        _tone(const Color(0xFFF6F7F7)), _tone(const Color(0xFFC5C9CA)),
        _tone(const Color(0xFF5B6267)), _tone(const Color(0xFFE5E8E8)),
        _tone(const Color(0xFF838B8F)), _tone(const Color(0xFF343A3E)),
      ], stops: const [0,.19,.39,.60,.82,1],
    ).createShader(frame));
    canvas.save();
    canvas.clipPath(outer);

    // Broad reflected light on a flowing, recessed fold.
    final lower = Path()
      ..moveTo(-139, 65)
      ..cubicTo(-68, 14, -60, -28, 11 + 9 * drift, -25)
      ..cubicTo(67, -23, 85, 21, 143, -6)
      ..lineTo(143, 139)
      ..lineTo(-139, 139)
      ..close();
    canvas.drawPath(lower, Paint()..shader = LinearGradient(
      begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [
        _tone(const Color(0xFF4C5358)), _tone(const Color(0xFF929A9D)),
        _tone(const Color(0xFFF5F6F6)), _tone(const Color(0xFFACB4B6)),
        _tone(const Color(0xFF3B4145)),
      ], stops: const [0,.24,.49,.71,1],
    ).createShader(frame));

    final upper = Path()
      ..moveTo(-126, -75)
      ..cubicTo(-59, -116, -23, -88, 1, -49 + 8 * fold)
      ..cubicTo(29, -5, 76, -25, 119, -46)
      ..cubicTo(111, -2, 59, 29, 10, 7)
      ..cubicTo(-38, -15, -47, -48, -126, -24)
      ..close();
    canvas.drawPath(upper, Paint()..shader = LinearGradient(
      begin: const Alignment(-.5,-1), end: const Alignment(.65,1),
      colors: [_tone(const Color(0xFFFDFDFD)), _tone(const Color(0xFFA4ABAE)),
        _tone(const Color(0xFF3C4247)), _tone(const Color(0xFFDDE1E2))],
      stops: const [0,.34,.58,1],
    ).createShader(frame));

    final highlight = Path()
      ..moveTo(-111, -72)
      ..cubicTo(-52, -101, -21, -65, 5, -30 + 5 * drift)
      ..cubicTo(28, 0, 63, -10, 108, -34);
    canvas.drawPath(highlight, Paint()..style = PaintingStyle.stroke
      ..strokeWidth = 1.1..strokeCap = StrokeCap.round
      ..color = Colors.white.withValues(alpha: .56));
    final edge = Path()
      ..moveTo(-79, 77)
      ..cubicTo(-40, 107, -6, 97, 20, 72)
      ..cubicTo(52, 41, 86, 57, 110, 22);
    canvas.drawPath(edge, Paint()..style = PaintingStyle.stroke
      ..strokeWidth = 1.5..strokeCap = StrokeCap.round
      ..color = _tone(const Color(0xFFE4E8E9)).withValues(alpha: .55));
    canvas.restore();
    canvas.drawPath(outer, Paint()..style = PaintingStyle.stroke..strokeWidth = .75
      ..color = _tone(dark ? const Color(0xFFD0D4D5) : const Color(0xFF777E82)).withValues(alpha: .50));
    canvas.restore();
  }
  @override
  bool shouldRepaint(covariant BacyPresencePainter oldDelegate) =>
    oldDelegate.phase != phase || oldDelegate.energy != energy ||
    oldDelegate.accent != accent || oldDelegate.dark != dark;
}
