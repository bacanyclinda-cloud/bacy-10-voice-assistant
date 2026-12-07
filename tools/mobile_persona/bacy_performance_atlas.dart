import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'bacy_performance.dart';

class _Sample {
  _Sample(this.name, this.xy, this.image)
    : shader = ui.ImageShader(
        image,
        TileMode.clamp,
        TileMode.clamp,
        Float64List.fromList([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]),
        filterQuality: FilterQuality.low,
      );
  final String name;
  final Float32List xy;
  final ui.Image image;
  final ui.ImageShader shader;

  void dispose() {
    shader.dispose();
    image.dispose();
  }
}

/// Each sample represents a pose. The file contains no playback timestamps.
class BacyPerformanceAtlas {
  BacyPerformanceAtlas._(
    this.size,
    this.indices,
    this.lower,
    this.chin,
    this.center,
    this._samples,
  );
  final Size size;
  final Uint16List indices;
  final Float32List lower;
  final double chin, center;
  final List<_Sample> _samples;

  static Future<BacyPerformanceAtlas> decode(ByteData data) async {
    if (data.lengthInBytes < 12 ||
        data.lengthInBytes > 12000000 ||
        data.getUint32(0) != 0x42434131)
      throw const FormatException('Invalid atlas');
    final bytes = Uint8List.sublistView(data);
    final length = data.getUint32(4);
    if (length > 400000 || length + 8 >= bytes.length)
      throw const FormatException('Invalid header');
    final header = jsonDecode(utf8.decode(bytes.sublist(8, 8 + length))) as Map;
    final width = header['width'] as int, height = header['height'] as int;
    final roles = {
      'rest',
      'blink',
      'brow',
      'serious',
      'smile',
      'attend',
      'open',
      'round',
      'wide',
    };
    final entries = header['poses'] as List;
    if (header['version'] != 1 ||
        width < 2 ||
        height < 2 ||
        width > 1280 ||
        height > 1920 ||
        entries.length != roles.length)
      throw const FormatException('Unsupported atlas');
    final lower = Float32List.fromList(
      (header['lower'] as List).cast<num>().map((x) => x.toDouble()).toList(),
    );
    final triangles = (header['triangles'] as List).cast<int>();
    if (lower.length < 4 ||
        lower.length > 1024 ||
        lower.any((x) => !x.isFinite || x < 0 || x > 1) ||
        triangles.isEmpty ||
        triangles.length % 3 != 0 ||
        triangles.any((i) => i < 0 || i >= lower.length))
      throw const FormatException('Invalid mesh');
    final samples = <_Sample>[];
    var offset = 8 + length;
    try {
      for (final entry in entries) {
        final n = entry['size'] as int;
        final name = entry['name'] as String;
        final coords = (entry['xy'] as List).cast<num>();
        if (!roles.remove(name) ||
            n <= 0 ||
            offset + n > bytes.length ||
            coords.length != 2 * lower.length ||
            coords.any((x) => !x.isFinite))
          throw const FormatException('Invalid sample');
        final codec = await ui.instantiateImageCodec(
          Uint8List.sublistView(bytes, offset, offset + n),
        );
        late final ui.Image img;
        try {
          img = (await codec.getNextFrame()).image;
        } finally {
          codec.dispose();
        }
        if (img.width != width || img.height != height) {
          img.dispose();
          throw const FormatException('Invalid texture size');
        }
        samples.add(
          _Sample(
            name,
            Float32List.fromList(coords.map((c) => c.toDouble()).toList()),
            img,
          ),
        );
        offset += n;
      }
      if (offset != bytes.length) throw const FormatException('Trailing data');
      return BacyPerformanceAtlas._(
        Size(width.toDouble(), height.toDouble()),
        Uint16List.fromList(triangles),
        lower,
        (header['chin'] as num).toDouble(),
        (header['center'] as num).toDouble(),
        samples,
      );
    } catch (_) {
      for (final sample in samples) {
        sample.dispose();
      }
      rethrow;
    }
  }

  void dispose() {
    for (final sample in _samples) {
      sample.dispose();
    }
  }
}

class BacyAtlasPainter extends CustomPainter {
  BacyAtlasPainter(this.atlas, this.face, Listenable frames)
    : super(repaint: frames);
  final BacyPerformanceAtlas atlas;
  final BacyPerformance face;

  static double _unit(double v) => v.clamp(0.0, 1.0).toDouble();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final upper = <String, double>{'rest': 1};
    void apply(String name, double amount) {
      final w = _unit(amount);
      upper.updateAll((_, v) => v * (1 - w));
      upper[name] = w;
    }

    apply('attend', face.lean * 13 + face.gazeX.abs() * .32);
    apply('smile', face.smile * 1.25);
    apply('brow', face.brow * 1.55);
    apply('serious', face.anger + face.squint * .25);
    apply('blink', math.max(face.blinkLeft, face.blinkRight));
    final opening = _unit(face.jaw * 1.45);
    final round = opening * _unit(face.round * 1.65);
    final wide = (opening - round) * _unit(face.stretch * 1.8);
    final lower = {
      'rest': 1 - opening,
      'round': round,
      'wide': wide,
      'open': opening - round - wide,
    };
    final count = atlas.lower.length;
    final positions = Float32List(count * 2);
    final active = atlas._samples.where(
      (s) => (upper[s.name] ?? 0) > .0001 || (lower[s.name] ?? 0) > .0001,
    );
    final weights = <Float32List>[];
    for (final sample in active) {
      final u = upper[sample.name] ?? 0.0, l = lower[sample.name] ?? 0.0;
      final influence = Float32List(count);
      for (int i = 0; i < count; i++) {
        final w = u + (l - u) * atlas.lower[i];
        influence[i] = w;
        positions[i * 2] += sample.xy[i * 2] * w;
        positions[i * 2 + 1] += sample.xy[i * 2 + 1] * w;
      }
      weights.add(influence);
    }
    final width = atlas.size.width, height = atlas.size.height;
    for (int i = 0; i < count; i++) {
      final x = positions[i * 2], y = positions[i * 2 + 1];
      // Fix the frame edges. Neck motion falls off towards the shoulders.
      final edge = _unit(
        math.min(math.min(x, width - x), math.min(y, height - y)) /
            (width * .10),
      );
      final head = _unit((atlas.chin + height * .17 - y) / (height * .24));
      final tilt = (face.tilt + face.yaw * .045) * head;
      positions[i * 2] +=
          edge *
          (-(y - atlas.chin) * tilt +
              width * (face.sway * .38 + face.yaw * .06 * head));
      positions[i * 2 + 1] +=
          edge *
          ((x - atlas.center) * tilt +
              height * (face.pitch * .055 * head - face.breath * (1 - head)) +
              (x - atlas.center) * face.shoulderTurn * .14 * (1 - head));
    }
    final dest = Alignment.center.inscribe(
      applyBoxFit(BoxFit.contain, atlas.size, size).destination,
      Offset.zero & size,
    );
    canvas.save();
    canvas.clipRect(dest);
    canvas.translate(dest.left, dest.top);
    canvas.scale(dest.width / width, dest.height / height);
    final accumulated = Float32List(count);
    var index = 0;
    for (final sample in active) {
      final weight = weights[index++];
      final colors = Int32List(count);
      for (int i = 0; i < count; i++) {
        accumulated[i] += weight[i];
        final alpha = accumulated[i] > 0
            ? (255 * weight[i] / accumulated[i]).round().clamp(0, 255)
            : 0;
        colors[i] = (alpha << 24) | 0xffffff;
      }
      final mesh = ui.Vertices.raw(
        ui.VertexMode.triangles,
        positions,
        textureCoordinates: sample.xy,
        colors: colors,
        indices: atlas.indices,
      );
      canvas.drawVertices(
        mesh,
        BlendMode.modulate,
        Paint()..shader = sample.shader,
      );
      mesh.dispose();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(BacyAtlasPainter oldDelegate) =>
      oldDelegate.atlas != atlas || oldDelegate.face != face;
}
