import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:livekit_client/livekit_client.dart' as sdk;
import 'package:provider/provider.dart';
import '../controllers/app_ctrl.dart';
import '../screens/bacy10_memory_screen.dart';

/// A depth-projected field driven by real LiveKit participant/agent state.
/// No face, photo, camera or stored audio is used by this visualization.
class BacyEnergy extends StatefulWidget {
  const BacyEnergy({super.key, this.inCall = false});
  final bool inCall;
  @override
  State<BacyEnergy> createState() => _BacyEnergyState();
}
class _BacyEnergyState extends State<BacyEnergy> with SingleTickerProviderStateMixin {
  late final AnimationController _motion = AnimationController(
    vsync: this, duration: const Duration(seconds: 12))..repeat();
  late final Future<bool> Function() _open = _openMemory;
  bool _memoryOpen = false;
  double _level = 0;
  @override
  void initState() {
    super.initState();
    if (widget.inCall) bacyOpenMemoryPanel = _open;
  }
  Future<bool> _openMemory() async {
    if (!mounted || _memoryOpen || ModalRoute.of(context)?.isCurrent != true) return false;
    _memoryOpen = true;
    try {
      unawaited(Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => const BacyMemoryScreen())).whenComplete(() => _memoryOpen = false));
      return true;
    } catch (_) { _memoryOpen = false; return false; }
  }
  @override
  void dispose() {
    if (identical(bacyOpenMemoryPanel, _open)) bacyOpenMemoryPanel = null;
    _motion.dispose();
    super.dispose();
  }
  @override
  Widget build(BuildContext context) {
    final room = widget.inCall ? context.read<AppCtrl>().room : null;
    final session = widget.inCall ? context.read<sdk.Session>() : null;
    final reduced = MediaQuery.disableAnimationsOf(context);
    return AnimatedBuilder(animation: _motion, builder: (context, _) {
      final agent = room?.agentParticipant;
      final ready = widget.inCall && session?.connectionState == sdk.ConnectionState.connected && agent != null;
      final user = ready && (room?.localParticipant?.isSpeaking ?? false);
      final speaking = ready && session?.agent.agentState == sdk.AgentState.speaking;
      final thinking = ready && session.agent.agentState == sdk.AgentState.thinking;
      final actual = user ? (room.localParticipant?.audioLevel ?? 0.0) :
        speaking ? (agent?.audioLevel ?? 0.0) : 0.0;
      final target = actual.clamp(0.0, 1.0).toDouble();
      _level += (target - _level) * .18;
      final state = user ? 'Listening to you' : speaking ? 'Speaking' :
        thinking ? 'Thinking' : ready ? 'Ready' : 'Offline';
      return Semantics(label: state, child: ColoredBox(color: const Color(0xff0b1415),
        child: Stack(fit: StackFit.expand, children: [
          RepaintBoundary(child: CustomPaint(painter: _EnergyPainter(
            phase: reduced ? 0 : _motion.value * 2 * math.pi,
            level: _level, user: user, speaking: speaking, thinking: thinking))),
          Align(alignment: Alignment.bottomCenter, child: Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: Text(state, style: const TextStyle(color: Color(0xffe2eee9), fontSize: 14,
              fontWeight: FontWeight.w500, letterSpacing: .7)))),
        ])));
    });
  }
}

class _EnergyPainter extends CustomPainter {
  const _EnergyPainter({required this.phase, required this.level, required this.user,
    required this.speaking, required this.thinking});
  final double phase, level;
  final bool user, speaking, thinking;
  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final center = Offset(size.width * .5, size.height * .46);
    final scale = math.min(size.width * .42, size.height * .36);
    final base = user ? const Color(0xff81ecd2) : speaking ? const Color(0xffffb56e)
      : thinking ? const Color(0xffb3a5ff) : const Color(0xff79a6a3);
    final energy = (user || speaking) ? (.15 + level * .85) : thinking ? .14 : .045;
    final p = Paint()..style = PaintingStyle.stroke..strokeCap = StrokeCap.round;
    // Layered, open ribbons projected from a rotating 3-D field.
    // This is real-time procedural graphics, not a pre-rendered video.
    for (var k = 0; k < 24; k++) {
      final path = Path();
      final latitude = (k / 23 - .5) * 2;
      for (var i = 0; i <= 100; i++) {
        final t = i / 100 * math.pi * 2;
        final r = math.sqrt(math.max(0.0, 1 - latitude * latitude));
        final wave = 1 + energy * math.sin(t * 7 + phase * 2 + k * .8) *
          math.sin(t * 3 - phase + latitude * 5);
        final x = r * math.cos(t) * wave;
        final z = r * math.sin(t) * wave;
        final y = latitude + .15 * math.sin(t * 2 + phase + k * .14) * (1 + energy);
        final angle = phase + .7;
        final xx = x * math.cos(angle) + z * math.sin(angle);
        final zz = -x * math.sin(angle) + z * math.cos(angle);
        final depth = 2.5 / (3.1 - zz * .65);
        final px = center.dx + xx * scale * depth * (1 + energy * .15);
        final py = center.dy + (y * .82 + zz * .20) * scale * depth;
        if (i == 0) { path.moveTo(px, py); } else { path.lineTo(px, py); }
      }
      p.color = base.withValues(alpha: .18 + (k % 5) * .10);
      p.strokeWidth = .7 + energy * 1.4;
      canvas.drawPath(path, p);
    }
  }
  @override
  bool shouldRepaint(covariant _EnergyPainter old) => true;
}
