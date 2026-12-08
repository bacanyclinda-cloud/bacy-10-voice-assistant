import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

enum BacyTheme { system, softLight, warmWhite, graphite, midnight, lavender }

class BacyDesign {
  static const space = 8.0;
  static const radius = 18.0;
  static const touch = 48.0;
  static const motion = Duration(milliseconds: 320);
  static const curve = Curves.easeOutCubic;
  static const labels = ['System default', 'Soft light', 'Warm white',
    'Graphite', 'Midnight black', 'Lavender'];

  static ThemeData theme(BacyTheme mode, Color accent, Brightness system) {
    final dark = mode == BacyTheme.graphite || mode == BacyTheme.midnight ||
      (mode == BacyTheme.system && system == Brightness.dark);
    final background = switch (mode) {
      BacyTheme.warmWhite => const Color(0xFFF7F3EC),
      BacyTheme.lavender => const Color(0xFFF5F1FC),
      BacyTheme.graphite => const Color(0xFF222427),
      BacyTheme.midnight => const Color(0xFF08090B),
      _ => dark ? const Color(0xFF161719) : const Color(0xFFF5F5F4),
    };
    final surface = dark ? (mode == BacyTheme.midnight ?
      const Color(0xFF151618) : const Color(0xFF303236)) : Colors.white;
    final scheme = ColorScheme.fromSeed(seedColor: accent,
      brightness: dark ? Brightness.dark : Brightness.light)
      .copyWith(surface: background, surfaceContainer: surface,
        onSurface: dark ? const Color(0xFFF4F4F3) : const Color(0xFF222323));
    final base = ThemeData(useMaterial3: true, colorScheme: scheme,
      scaffoldBackgroundColor: background, canvasColor: background,
      fontFamily: 'Roboto', visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded);
    return base.copyWith(
      textTheme: base.textTheme.copyWith(
        headlineSmall: base.textTheme.headlineSmall?.copyWith(fontSize: 26, fontWeight: FontWeight.w500, letterSpacing: -.7),
        headlineMedium: base.textTheme.headlineMedium?.copyWith(fontSize: 30, fontWeight: FontWeight.w500, letterSpacing: -.9),
        titleLarge: base.textTheme.titleLarge?.copyWith(fontSize: 21, fontWeight: FontWeight.w600, letterSpacing: -.4),
        bodyLarge: base.textTheme.bodyLarge?.copyWith(fontSize: 16, height: 1.5),
        bodyMedium: base.textTheme.bodyMedium?.copyWith(fontSize: 14, height: 1.45)),
      appBarTheme: AppBarTheme(backgroundColor: background, foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent, elevation: 0, centerTitle: false),
      iconTheme: IconThemeData(color: scheme.onSurface, size: 22),
      cardTheme: CardThemeData(color: surface, elevation: 0, margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius))),
      inputDecorationTheme: InputDecorationTheme(filled: true, fillColor: surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(radius), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(radius), borderSide: BorderSide(color: scheme.primary))),
      dialogTheme: DialogThemeData(backgroundColor: surface, surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))),
      bottomSheetTheme: BottomSheetThemeData(backgroundColor: surface, surfaceTintColor: Colors.transparent,
        showDragHandle: true, shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28)))),
      filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)))),
      listTileTheme: ListTileThemeData(minTileHeight: 54, iconColor: scheme.onSurfaceVariant,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3)));
  }
}

class BacyAppearance {
  final BacyTheme mode;
  final Color accent;
  final bool modernPresence;
  const BacyAppearance(this.mode, this.accent, {this.modernPresence = true});
}

class BacyAppearanceStore {
  static const _storage = FlutterSecureStorage();
  static final state = ValueNotifier(const BacyAppearance(BacyTheme.system, Color(0xFF676F60)));
  static Future<void> load() async {
    try {
      final name = await _storage.read(key: 'bacy_design_theme_v1');
      final raw = await _storage.read(key: 'bacy_design_accent_v1');
      final mode = BacyTheme.values.where((m) => m.name == name).firstOrNull ?? BacyTheme.system;
      final modern = await _storage.read(key: 'bacy_design_presence_v1');
      state.value = BacyAppearance(mode, Color(int.tryParse(raw ?? '') ?? 0xFF676F60), modernPresence: modern != 'classic');
    } catch (_) { /* keep system defaults */ }
  }
  static Future<void> save(BacyAppearance value) async {
    await _storage.write(key: 'bacy_design_theme_v1', value: value.mode.name);
    await _storage.write(key: 'bacy_design_accent_v1', value: value.accent.toARGB32().toString());
    await _storage.write(key: 'bacy_design_presence_v1', value: value.modernPresence ? 'lines' : 'classic');
    state.value = value;
  }
}
