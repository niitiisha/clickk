import 'dart:math' as math;

// CHANGED: MODELS: Lens is now just WHICH camera. Its zoom number depends on
// the iPhone model, so it lives in CameraProfile instead.
enum Lens { ultraWide, wide, telephoto }

/// NEW: MODELS: one button on the zoom row (e.g. "2" on an 18 Pro).
/// A stop can be a real lens (1×) or a crop of a lens (2× = crop of the 1× lens).
class ZoomStop {
  const ZoomStop(this.factor, this.lens, [this.mm]);

  final double factor; // The number shown, e.g. 0.5, 1, 2, 4, 8
  final Lens lens; // Which physical camera it uses
  final int? mm; // Focal length shown on the dial, e.g. 24
}

/// NEW: MODELS: everything that changes between iPhone models.
class CameraProfile {
  const CameraProfile({
    required this.name,
    required this.stops,
    required this.maxZoom,
  });

  final String name;
  final List<ZoomStop> stops; // Smallest first
  final double maxZoom; // Highest digital zoom

  double get minZoom => stops.first.factor;

  /// The physical cameras this model uses
  Set<Lens> get lenses => {for (final s in stops) s.lens};

  /// A lens's own zoom = its smallest stop (telephoto on 18 Pro = 4, not 8)
  double lensFactor(Lens lens) {
    final factors = [
      for (final s in stops)
        if (s.lens == lens) s.factor,
    ];
    return factors.isEmpty ? 1.0 : factors.reduce(math.min);
  }

  /// mm for a zoom value, only when it sits exactly on a stop
  int? mmFor(double zoom) {
    for (final s in stops) {
      if ((s.factor - zoom).abs() < 0.01) return s.mm;
    }
    return null;
  }

  /// Removes stops whose camera wasn't found on this phone
  CameraProfile onlyWith(Set<Lens> available) {
    final kept = [
      for (final s in stops)
        if (available.contains(s.lens)) s,
    ];
    if (kept.isEmpty) return this;
    final lostTelephoto =
        lenses.contains(Lens.telephoto) && !available.contains(Lens.telephoto);
    return CameraProfile(
      name: name,
      stops: kept,
      maxZoom: lostTelephoto ? math.min(maxZoom, 10.0) : maxZoom,
    );
  }
}

// ======================= NEW: MODELS: the profiles =======================
// Edit these numbers if your phone shows something different.

const kLatestProProfile = CameraProfile(
  name: 'iPhone 17 Pro / 18 Pro',
  stops: [
    ZoomStop(0.5, Lens.ultraWide, 13),
    ZoomStop(1, Lens.wide, 24),
    ZoomStop(2, Lens.wide, 48), // Crop of the main sensor
    ZoomStop(4, Lens.telephoto, 100),
    ZoomStop(8, Lens.telephoto, 200), // Crop of the telephoto sensor
  ],
  maxZoom: 40,
);

const _fiveXPro = CameraProfile(
  name: 'iPhone 15 Pro Max / 16 Pro',
  stops: [
    ZoomStop(0.5, Lens.ultraWide, 13),
    ZoomStop(1, Lens.wide, 24),
    ZoomStop(2, Lens.wide, 48),
    ZoomStop(5, Lens.telephoto, 120),
  ],
  maxZoom: 25,
);

const _threeXProWithCrop = CameraProfile(
  name: 'iPhone 14 Pro / 15 Pro',
  stops: [
    ZoomStop(0.5, Lens.ultraWide, 13),
    ZoomStop(1, Lens.wide, 24),
    ZoomStop(2, Lens.wide, 48),
    ZoomStop(3, Lens.telephoto, 77),
  ],
  maxZoom: 15,
);

const _thirteenPro = CameraProfile(
  name: 'iPhone 13 Pro',
  stops: [
    ZoomStop(0.5, Lens.ultraWide, 13),
    ZoomStop(1, Lens.wide, 26),
    ZoomStop(3, Lens.telephoto, 77),
  ],
  maxZoom: 15,
);

const _twelveProMax = CameraProfile(
  name: 'iPhone 12 Pro Max',
  stops: [
    ZoomStop(0.5, Lens.ultraWide, 13),
    ZoomStop(1, Lens.wide, 26),
    ZoomStop(2.5, Lens.telephoto, 65),
  ],
  maxZoom: 12,
);

const _twoXPro = CameraProfile(
  name: 'iPhone 11 Pro / 12 Pro',
  stops: [
    ZoomStop(0.5, Lens.ultraWide, 13),
    ZoomStop(1, Lens.wide, 26),
    ZoomStop(2, Lens.telephoto, 52),
  ],
  maxZoom: 10,
);

const _dualWithCrop = CameraProfile(
  name: 'iPhone 15 / 16 / 17',
  stops: [
    ZoomStop(0.5, Lens.ultraWide, 13),
    ZoomStop(1, Lens.wide, 26),
    ZoomStop(2, Lens.wide, 52),
  ],
  maxZoom: 10,
);

const _singleWithCrop = CameraProfile(
  name: 'iPhone 16e / Air',
  stops: [ZoomStop(1, Lens.wide, 26), ZoomStop(2, Lens.wide, 52)],
  maxZoom: 10,
);

const _dual = CameraProfile(
  name: 'iPhone 11 / 12 / 13 / 14',
  stops: [ZoomStop(0.5, Lens.ultraWide, 13), ZoomStop(1, Lens.wide, 26)],
  maxZoom: 5,
);

const _single = CameraProfile(
  name: 'iPhone SE',
  stops: [ZoomStop(1, Lens.wide, 28)],
  maxZoom: 5,
);

/// Front camera (all models)
const kFrontProfile = CameraProfile(
  name: 'Front',
  stops: [ZoomStop(1, Lens.wide)],
  maxZoom: 5,
);

/// NEW: MODELS: Apple's model codes → profile
const Map<String, CameraProfile> _profilesById = {
  'iPhone12,1': _dual, // 11
  'iPhone12,3': _twoXPro, 'iPhone12,5': _twoXPro, // 11 Pro, Pro Max
  'iPhone12,8': _single, // SE (2nd gen)
  'iPhone13,1': _dual, 'iPhone13,2': _dual, // 12 mini, 12
  'iPhone13,3': _twoXPro, // 12 Pro
  'iPhone13,4': _twelveProMax, // 12 Pro Max
  'iPhone14,2': _thirteenPro, 'iPhone14,3': _thirteenPro, // 13 Pro, Pro Max
  'iPhone14,4': _dual, 'iPhone14,5': _dual, // 13 mini, 13
  'iPhone14,6': _single, // SE (3rd gen)
  'iPhone14,7': _dual, 'iPhone14,8': _dual, // 14, 14 Plus
  'iPhone15,2': _threeXProWithCrop,
  'iPhone15,3': _threeXProWithCrop, // 14 Pro, Pro Max
  'iPhone15,4': _dualWithCrop, 'iPhone15,5': _dualWithCrop, // 15, 15 Plus
  'iPhone16,1': _threeXProWithCrop, // 15 Pro
  'iPhone16,2': _fiveXPro, // 15 Pro Max
  'iPhone17,1': _fiveXPro, 'iPhone17,2': _fiveXPro, // 16 Pro, Pro Max
  'iPhone17,3': _dualWithCrop, 'iPhone17,4': _dualWithCrop, // 16, 16 Plus
  'iPhone17,5': _singleWithCrop, // 16e
  'iPhone18,1': kLatestProProfile,
  'iPhone18,2': kLatestProProfile, // 17 Pro, Pro Max
  'iPhone18,3': _dualWithCrop, // 17
  'iPhone18,4': _singleWithCrop, // Air
};

/// Model presets are for simulated previews and legacy sessions only.
const kUnknownProfile = CameraProfile(
  name: 'Unidentified camera',
  stops: [ZoomStop(1, Lens.wide)],
  maxZoom: 1,
);

CameraProfile profileForModel(String modelId) =>
    _profilesById[modelId] ?? kUnknownProfile;

// ======================= Zoom helpers =======================

/// Which PHYSICAL lens to use for a zoom level: the biggest lens that is
/// not more zoomed than the target. 18 Pro: 2.4× → wide, 6× → telephoto.
Lens lensForZoom(double zoom, CameraProfile profile) {
  final sorted = profile.lenses.toList()
    ..sort((a, b) => profile.lensFactor(a).compareTo(profile.lensFactor(b)));
  var best = sorted.first;
  for (final lens in sorted) {
    if (zoom >= profile.lensFactor(lens) - 0.001) best = lens;
  }
  return best;
}

/// Button label: 0.5 → ".5", 1.0 → "1", 2.43 → "2.4"
String zoomLabel(double zoom) {
  final rounded = (zoom * 10).round() / 10;
  if (rounded < 1) return '.${(rounded * 10).round()}';
  if (rounded == rounded.roundToDouble()) return rounded.toInt().toString();
  return rounded.toStringAsFixed(1);
}

/// MOVED: MODELS: dial label: "0.5" instead of ".5"
String dialLabel(double zoom) {
  if (zoom < 1) return ((zoom * 10).round() / 10).toStringAsFixed(1);
  return zoomLabel(zoom);
}
