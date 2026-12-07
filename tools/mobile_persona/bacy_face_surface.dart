import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

typedef FacePoint = ({double x, double y});

typedef FacePose = ({
  double yaw,
  double pitch,
  double roll,
  double neck,
  double sway,
  double breath,
  double lean,
  double shoulderTurn,
  double jaw,
  double round,
  double stretch,
  double smile,
  double anger,
  double squint,
  double cheek,
  double brow,
  double blinkLeft,
  double blinkRight,
  double gazeX,
  double gazeY,
});

/// One-view portrait geometry. Fitted files store anchors and depth in a PNG
/// metadata chunk and remain images when opened in a conventional image viewer.
final class BacyFaceRig {
  BacyFaceRig._(this.anchors, this.depth, this.mouth);

  static const columns = 32, rows = 42;
  static const count = (columns + 1) * (rows + 1);
  static const chunkId = 0x62614359; // baCY
  final List<FacePoint> anchors;
  final List<double> depth;
  final Uint8List? mouth;

  static final generic = BacyFaceRig._(
    const [
      (x: .37, y: .33),
      (x: .605, y: .332),
      (x: .365, y: .516),
      (x: .60, y: .514),
      (x: .482, y: .511),
      (x: .482, y: .516),
      (x: .482, y: .653),
      (x: .484, y: .415),
    ],
    List<double>.generate(count, (i) {
      final x = (i % (columns + 1)) / columns;
      final y = (i ~/ (columns + 1)) / rows;
      return .205 * _weight(x, y, .485, .415, .32, .34) +
          .055 * _weight(x, y, .485, .747, .24, .18);
    }, growable: false),
    null,
  );

  static BacyFaceRig? fromPng(Uint8List bytes) {
    if (bytes.lengthInBytes < 45) return null;
    final view = ByteData.sublistView(bytes);
    if (view.getUint32(0) != 0x89504e47 ||
        view.getUint32(4) != 0x0d0a1a0a ||
        view.getUint32(8) != 13 ||
        view.getUint32(12) != 0x49484452 ||
        view.getUint32(37) != chunkId)
      return null;
    final length = view.getUint32(33);
    if (length == 0 || length > 32768 || length + 45 > bytes.length)
      return null;
    try {
      final data = jsonDecode(
        utf8.decode(Uint8List.sublistView(bytes, 41, 41 + length)),
      );
      if (data is! Map<String, dynamic> || data['version'] != 1) return null;
      final anchors = data['anchors'], depths = data['depth'];
      if (anchors is! List ||
          anchors.length != 8 ||
          depths is! List ||
          depths.length != count)
        return null;
      final points = <FacePoint>[];
      for (final entry in anchors) {
        if (entry is! List ||
            entry.length != 2 ||
            !_inRange(entry[0], 0, 1) ||
            !_inRange(entry[1], 0, 1))
          return null;
        points.add((
          x: (entry[0] as num).toDouble(),
          y: (entry[1] as num).toDouble(),
        ));
      }
      if (points[1].x - points[0].x < .08 ||
          points[3].x - points[2].x < .06 ||
          points[6].y - points[5].y < .035)
        return null;
      final depth = <double>[];
      for (final value in depths) {
        if (!_inRange(value, -.05, .32)) return null;
        depth.add((value as num).toDouble());
      }
      final encodedMouth = data['mouth'];
      final mouth = encodedMouth is String && encodedMouth.length <= 12000
          ? base64Decode(encodedMouth)
          : null;
      return BacyFaceRig._(
        List.unmodifiable(points),
        List.unmodifiable(depth),
        mouth,
      );
    } on FormatException {
      return null;
    }
  }

  static bool _inRange(Object? value, double low, double high) =>
      value is num && value.isFinite && value >= low && value <= high;
}

/// Projects a facial surface in normalized image coordinates. Pose angles are
/// radians. Front geometry is inferred, and lighting is a subtle normal cue.
final class BacyFaceSurface {
  BacyFaceSurface(this.rig, this.aspect)
    : vertices = Float32List(BacyFaceRig.count * 2),
      colors = Int32List(BacyFaceRig.count),
      _supports = List.generate(BacyFaceRig.count, (i) => _support(rig, i));

  final BacyFaceRig rig;
  final double aspect;
  final Float32List vertices;
  final Int32List colors;
  final List<_Support> _supports;
  static const _width = BacyFaceRig.columns + 1;

  static final Float32List uv = Float32List.fromList([
    for (var i = 0; i < BacyFaceRig.count; i++) ...[
      (i % _width) / BacyFaceRig.columns,
      (i ~/ _width) / BacyFaceRig.rows,
    ],
  ]);

  static final Uint16List triangles = Uint16List.fromList([
    for (var y = 0; y < BacyFaceRig.rows; y++)
      for (var x = 0; x < BacyFaceRig.columns; x++)
        ..._triangles(y * _width + x),
  ]);

  static List<int> _triangles(int i) => [
    i,
    i + 1,
    i + _width,
    i + 1,
    i + _width + 1,
    i + _width,
  ];

  void project(FacePose pose) {
    final rotation = _Rotation(pose);
    for (var i = 0; i < _supports.length; i++) {
      final s = _supports[i];
      final a = rig.anchors;
      final mouthWidth = a[3].x - a[2].x;
      final mouthCenter = (a[2].x + a[3].x) / 2;
      final lipLine = (a[4].y + a[5].y) / 2;
      var x = s.x;
      var y = s.y;
      var z = rig.depth[i];

      final side = (x - mouthCenter) / mouthWidth;
      x +=
          s.mouth *
          side *
          (.048 * pose.stretch - .038 * pose.round + .056 * pose.smile);
      y += math.max(y - lipLine, 0) * s.jaw * pose.jaw * .42;
      y -= s.corners * pose.smile * (.019 + side.abs() * .009);
      y -= s.cheek * (pose.smile * .016 + pose.cheek * .010);
      z += s.cheek * (pose.smile * .014 + pose.cheek * .010);
      z += s.mouth * pose.round * .014 - s.jaw * pose.jaw * .010;
      y -=
          (y - a[0].y) * s.eyeL * (.83 * pose.blinkLeft + .12 * pose.squint) +
          (y - a[1].y) * s.eyeR * (.83 * pose.blinkRight + .12 * pose.squint);
      x += (s.eyeL + s.eyeR) * pose.gazeX * .006;
      y += (s.eyeL + s.eyeR) * pose.gazeY * .005;
      y -= s.brows * pose.brow * .022;
      x += (a[7].x - x) * s.innerBrow * pose.anger * .23;
      y += s.innerBrow * pose.anger * .023 + s.corners * pose.anger * .009;
      z += s.innerBrow * pose.anger * .012;
      z += s.neck * pose.neck * (.010 + s.tendons * .007);
      y -= s.torso * pose.breath;
      x += s.torso * pose.sway + s.torso * (x - a[7].x) * pose.breath * .48;
      y +=
          s.torso *
          (pose.sway * .66 + pose.shoulderTurn * .48) *
          (s.x - a[7].x);
      // The collar follows the body with a different weight from the jaw.
      x += s.torso * pose.shoulderTurn * .046;
      z += s.torso * pose.shoulderTurn * (s.x - a[7].x) * .16;

      final point = _turned(x, y, z, s.head, s.neck, rotation, pose);
      vertices[i * 2] = point.x;
      vertices[i * 2 + 1] = point.y;

      final neighborX = i % _width == BacyFaceRig.columns ? i - 1 : i + 1;
      final normal = (rig.depth[neighborX] - rig.depth[i]) * 20;
      final shading =
          (255 -
                  s.head * (pose.yaw * normal * 29 + pose.pitch * 13).abs() -
                  s.neck * pose.neck * s.tendons * 6)
              .round()
              .clamp(224, 255);
      colors[i] = 0xff000000 | shading << 16 | shading << 8 | shading;
    }
  }

  /// Aperture follows both lip corners and the same head projection as the skin.
  List<FacePoint> aperture(FacePose pose) {
    final a = rig.anchors;
    final r = _Rotation(pose);
    final center = (a[4].x + a[5].x) / 2;
    final seam = (a[4].y + a[5].y) / 2;
    final halfWidth =
        (a[3].x - a[2].x) *
        (.404 + .092 * pose.smile - .12 * pose.round + .062 * pose.stretch);
    final opening = .003 + pose.jaw * .046 + pose.smile * .013;
    final raised = .012 * pose.smile;
    final z =
        rig.depth[(seam * BacyFaceRig.rows).round() * _width +
            (center * BacyFaceRig.columns).round()];
    FacePoint at(double x, double y) => _turned(x, y, z, 1, 0, r, pose);
    return [
      at(center - halfWidth, seam - raised),
      at(center, seam - opening * .20),
      at(center + halfWidth, seam - raised),
      at(center, seam + opening * .80),
    ];
  }

  FacePoint _turned(
    double x,
    double y,
    double z,
    double head,
    double neck,
    _Rotation r,
    FacePose pose,
  ) {
    final pivot = rig.anchors[7];
    final px = (x - pivot.x) * aspect;
    final py = y - (pivot.y + .12);
    final pz = z - .055;
    final x1 = px * r.cy + pz * r.sy;
    final z1 = -px * r.sy + pz * r.cy;
    final y2 = py * r.cp - z1 * r.sp;
    final z2 = py * r.sp + z1 * r.cp;
    final x3 = x1 * r.cr - y2 * r.sr;
    final y3 = x1 * r.sr + y2 * r.cr;
    final coupling = math.max(head, neck * .43);
    final perspective = 1 + (z2 - pz) * .62 + pose.lean * coupling;
    return (
      x:
          x +
          ((x3 * perspective - px) / aspect) * coupling +
          pose.sway * (head * .70 + neck * .22),
      y: y + (y3 * perspective - py) * coupling + pose.lean * neck * .061,
    );
  }
}

final class _Rotation {
  _Rotation(FacePose p)
    : cy = math.cos(p.yaw),
      sy = math.sin(p.yaw),
      cp = math.cos(p.pitch),
      sp = math.sin(p.pitch),
      cr = math.cos(p.roll),
      sr = math.sin(p.roll);
  final double cy, sy, cp, sp, cr, sr;
}

typedef _Support = ({
  double x,
  double y,
  double head,
  double neck,
  double torso,
  double tendons,
  double eyeL,
  double eyeR,
  double brows,
  double innerBrow,
  double jaw,
  double mouth,
  double corners,
  double cheek,
});

_Support _support(BacyFaceRig rig, int index) {
  final x = BacyFaceSurface.uv[index * 2];
  final y = BacyFaceSurface.uv[index * 2 + 1];
  final a = rig.anchors;
  final center = a[7].x;
  final lip = (a[4].y + a[5].y) / 2;
  final chin = a[6].y;
  double at(FacePoint p, double dx, double dy, double w, double h) =>
      _weight(x, y, p.x + dx, p.y + dy, w, h);
  final head =
      _smooth(1 - ((y - chin + .015) / .145).clamp(0.0, 1.0)) *
      _smooth(1 - ((x - center).abs() - .23).clamp(0.0, .25) / .25) *
      _smooth(y / .078);
  return (
    x: x,
    y: y,
    head: head,
    neck: _weight(x, y, center, chin + .108, .27, .19),
    tendons:
        _weight(x, y, center - .106, chin + .10, .075, .16) +
        _weight(x, y, center + .12, chin + .10, .075, .16),
    torso:
        _smooth(((y - chin - .10) / .23).clamp(0.0, 1.0)) *
        _smooth((1 - y) / .085) *
        _smooth(math.min(x, 1 - x) / .07),
    eyeL: at(a[0], 0, 0, .098, .046),
    eyeR: at(a[1], 0, 0, .098, .046),
    brows: at(a[0], 0, -.054, .115, .052) + at(a[1], 0, -.054, .115, .052),
    innerBrow:
        at(a[0], .062, -.045, .082, .075) + at(a[1], -.065, -.045, .082, .075),
    jaw: _weight(x, y, center, lip + .064, .255, .15),
    mouth: _weight(x, y, center, lip + .013, .193, .095),
    corners: at(a[2], .014, 0, .088, .077) + at(a[3], -.014, 0, .088, .077),
    cheek:
        at(a[2], -.022, -.056, .106, .094) + at(a[3], .022, -.056, .106, .094),
  );
}

double _weight(double x, double y, double cx, double cy, double rx, double ry) {
  final dx = (x - cx) / rx, dy = (y - cy) / ry;
  final value = math.max(0.0, 1 - dx * dx - dy * dy);
  return value * value;
}

double _smooth(double input) {
  final t = input.clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}
