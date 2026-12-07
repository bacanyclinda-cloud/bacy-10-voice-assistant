// BACY 10 redesign candidate. Integration boundary: callers provide the
// existing live avatar, real connection state, providers, actions and routes.
// No mock data, new permissions, automatic paid sessions or new storage.
// Keep all existing features reachable through the supplied feature catalog.
import 'package:flutter/material.dart';

class BacyFeature {
  const BacyFeature(this.label, this.icon, this.open);
  final String label;
  final IconData icon;
  final VoidCallback open;
}

class BacyStudio extends StatelessWidget {
  const BacyStudio({super.key, required this.avatar, required this.status,
    required this.provider, required this.providers, required this.onProvider,
    required this.onTalk, required this.talking, required this.features,
    required this.onSettings, required this.canChangeProvider});
  final Widget avatar;
  final String status;
  final String provider;
  // Only configured engines, with BACY Original as default. Nuance Live
  // must be selected explicitly; enforce budget/consent in the controller.
  final Map<String, String> providers;
  final ValueChanged<String> onProvider;
  final VoidCallback onTalk, onSettings;
  final bool talking, canChangeProvider;
  final List<BacyFeature> features;
  static const paper = Color(0xfff4efe6);
  static const ink = Color(0xff182a29);
  static const accent = Color(0xff235f58);

  void _library(BuildContext context) {
    showModalBottomSheet<void>(context: context, isScrollControlled: true,
      backgroundColor: paper, showDragHandle: true,
      builder: (ctx) => SafeArea(child: FractionallySizedBox(heightFactor: .76,
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Workspace', style: TextStyle(fontSize: 32,
              fontWeight: FontWeight.w600, color: ink)),
            const SizedBox(height: 12),
            Expanded(child: ListView.separated(itemCount: features.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final f = features[i];
                return ListTile(contentPadding: EdgeInsets.zero,
                  leading: Icon(f.icon, color: accent), title: Text(f.label),
                  trailing: const Icon(Icons.arrow_outward, size: 19),
                  onTap: () { Navigator.of(ctx).pop(); f.open(); });
              })),
            ListTile(contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.tune, color: accent),
              title: const Text('Settings & device access'),
              onTap: () { Navigator.of(ctx).pop(); onSettings(); }),
          ]))))));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(backgroundColor: paper, body: SafeArea(
      child: Padding(padding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const SizedBox(width: 36, height: 36,
              child: CustomPaint(painter: BacyTenMark())),
            const SizedBox(width: 10),
            const Text('BACY / 10', style: TextStyle(color: ink, fontSize: 19,
              fontWeight: FontWeight.w700, letterSpacing: 2)),
            const Spacer(),
            IconButton(tooltip: 'Settings', onPressed: onSettings,
              icon: const Icon(Icons.tune, color: ink)),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            const Text('Engine', style: TextStyle(color: ink)),
            const Spacer(),
            DropdownButton<String>(
              value: providers.containsKey(provider) ? provider : null,
              hint: const Text('Choose engine'), underline: const SizedBox(),
              dropdownColor: paper, isDense: true,
              items: providers.entries.map((e) => DropdownMenuItem(
                value: e.key, child: Text(e.value))).toList(),
              onChanged: canChangeProvider ? (v) {
                if (v != null && v != provider) onProvider(v);
              } : null),
          ]),
          const SizedBox(height: 12),
          Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(4),
            child: ColoredBox(color: ink, child: avatar))),
          const SizedBox(height: 16),
          Text(status, maxLines: 2, overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: ink, fontSize: 15)),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: accent,
                padding: const EdgeInsets.symmetric(vertical: 19),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
              onPressed: onTalk,
              icon: Icon(talking ? Icons.stop : Icons.mic_none),
              label: Text(talking ? 'End conversation' : 'Talk to BACY'))),
            const SizedBox(width: 12),
            OutlinedButton(
              style: OutlinedButton.styleFrom(foregroundColor: ink,
                padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 19),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
              onPressed: () => _library(context),
              child: const Text('Workspace')),
          ]),
        ]))));
  }
}

// Original geometric monogram: two open angular forms and a vertical stroke.
// Reusable in the launcher artwork; no dependence on a third-party logo.
class BacyTenMark extends CustomPainter {
  const BacyTenMark();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 40, size.height / 40);
    final p = Paint()..color = BacyStudio.accent..style = PaintingStyle.stroke
      ..strokeWidth = 3.6..strokeJoin = StrokeJoin.bevel..strokeCap = StrokeCap.square;
    canvas.drawPath(Path()..moveTo(5, 34)..lineTo(5, 6)..lineTo(17, 6)
      ..lineTo(23, 13)..lineTo(17, 20)..lineTo(5, 20), p);
    canvas.drawPath(Path()..moveTo(17, 20)..lineTo(25, 27)..lineTo(18, 34)
      ..lineTo(5, 34), p);
    canvas.drawLine(const Offset(34, 6), const Offset(34, 34), p);
    canvas.restore();
  }
  @override
  bool shouldRepaint(covariant BacyTenMark oldDelegate) => false;
}
