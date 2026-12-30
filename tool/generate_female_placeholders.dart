import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

// Pure-Dart Thủy Mặc Cổ Phong ink-wash silhouette generator for Female Hero slots.
// Produces refined, dignified ink-wash swordswoman silhouettes (zero crude drawn faces!)
// with jade-bronze moonlit rim lighting, high sweeping ponytail, jade hairpin, twin
// fluttering cinnabar-red silk ribbons, flared giao lĩnh sleeves, split skirt hem, and
// mortal steel jian. Designed to be replaced later in 1 command via:
//   dart run tool/normalize_hero_art.dart --gender female --src <dir>

class _Rgba {
  const _Rgba(this.r, this.g, this.b, [this.a = 255]);

  factory _Rgba.hex(int argb) => _Rgba(
        (argb >> 16) & 0xFF,
        (argb >> 8) & 0xFF,
        argb & 0xFF,
        (argb >> 24) & 0xFF,
      );

  final int r;
  final int g;
  final int b;
  final int a;

  _Rgba mix(_Rgba other, double t) {
    final c = t.clamp(0.0, 1.0);
    return _Rgba(
      (r + (other.r - r) * c).round().clamp(0, 255),
      (g + (other.g - g) * c).round().clamp(0, 255),
      (b + (other.b - b) * c).round().clamp(0, 255),
      (a + (other.a - a) * c).round().clamp(0, 255),
    );
  }
}

class _Canvas {
  _Canvas(this.width, this.height) : pixels = Uint8List(width * height * 4);

  final int width;
  final int height;
  final Uint8List pixels;

  void set(int x, int y, _Rgba c) {
    if (x < 0 || y < 0 || x >= width || y >= height || c.a <= 0) return;
    final i = (y * width + x) * 4;
    if (c.a == 255 || pixels[i + 3] == 0) {
      pixels[i] = c.r;
      pixels[i + 1] = c.g;
      pixels[i + 2] = c.b;
      pixels[i + 3] = c.a;
      return;
    }
    final sa = c.a / 255.0;
    final da = pixels[i + 3] / 255.0;
    final outA = sa + da * (1 - sa);
    pixels[i] = ((c.r * sa + pixels[i] * da * (1 - sa)) / outA).round();
    pixels[i + 1] = ((c.g * sa + pixels[i + 1] * da * (1 - sa)) / outA).round();
    pixels[i + 2] = ((c.b * sa + pixels[i + 2] * da * (1 - sa)) / outA).round();
    pixels[i + 3] = (outA * 255).round();
  }

  void blend(int x, int y, _Rgba c, double alpha) {
    if (alpha <= 0) return;
    set(x, y, _Rgba(c.r, c.g, c.b, (alpha.clamp(0.0, 1.0) * 255).round()));
  }

  void fillRect(int x, int y, int w, int h, _Rgba c) {
    for (var py = y; py < y + h; py++) {
      for (var px = x; px < x + w; px++) {
        set(px, py, c);
      }
    }
  }

  void ellipse(double cx, double cy, double rx, double ry, _Rgba c,
      {double alpha = 1.0}) {
    for (var py = (cy - ry - 1).floor(); py <= (cy + ry + 1).ceil(); py++) {
      for (var px = (cx - rx - 1).floor(); px <= (cx + rx + 1).ceil(); px++) {
        final dx = (px + 0.5 - cx) / rx;
        final dy = (py + 0.5 - cy) / ry;
        if (dx * dx + dy * dy <= 1.0) {
          blend(px, py, c, alpha);
        }
      }
    }
  }

  void glow(double cx, double cy, double radius, _Rgba color, double peakAlpha) {
    for (var py = (cy - radius).floor(); py <= (cy + radius).ceil(); py++) {
      for (var px = (cx - radius).floor(); px <= (cx + radius).ceil(); px++) {
        final dx = px + 0.5 - cx;
        final dy = py + 0.5 - cy;
        final d = math.sqrt(dx * dx + dy * dy);
        if (d >= radius) continue;
        final f = 1.0 - d / radius;
        blend(px, py, color, peakAlpha * f * f);
      }
    }
  }

  void fillPolygon(List<(double, double)> pts, _Rgba c, {double alpha = 1.0}) {
    if (pts.length < 3 || alpha <= 0) return;
    var minY = pts.first.$2;
    var maxY = pts.first.$2;
    for (final p in pts) {
      if (p.$2 < minY) minY = p.$2;
      if (p.$2 > maxY) maxY = p.$2;
    }
    final yStart = math.max(0, minY.floor());
    final yEnd = math.min(height - 1, maxY.ceil());
    final nodes = <double>[];
    for (var y = yStart; y <= yEnd; y++) {
      nodes.clear();
      final sy = y + 0.5;
      var j = pts.length - 1;
      for (var i = 0; i < pts.length; i++) {
        final yi = pts[i].$2;
        final yj = pts[j].$2;
        if ((yi < sy && yj >= sy) || (yj < sy && yi >= sy)) {
          nodes.add(pts[i].$1 + (sy - yi) / (yj - yi) * (pts[j].$1 - pts[i].$1));
        }
        j = i;
      }
      nodes.sort();
      for (var i = 0; i + 1 < nodes.length; i += 2) {
        final x0 = math.max(0, nodes[i].round());
        final x1 = math.min(width - 1, (nodes[i + 1] - 0.01).round());
        for (var x = x0; x <= x1; x++) {
          blend(x, y, c, alpha);
        }
      }
    }
  }

  void taperedBand(
    double x0,
    double y0,
    double x1,
    double y1,
    double w0,
    double w1,
    _Rgba c, {
    double alpha = 1.0,
  }) {
    final dx = x1 - x0;
    final dy = y1 - y0;
    final len = math.sqrt(dx * dx + dy * dy);
    if (len < 1e-4) return;
    final nx = -dy / len;
    final ny = dx / len;
    final h0 = w0 * 0.5;
    final h1 = w1 * 0.5;
    fillPolygon(<(double, double)>[
      (x0 + nx * h0, y0 + ny * h0),
      (x1 + nx * h1, y1 + ny * h1),
      (x1 - nx * h1, y1 - ny * h1),
      (x0 - nx * h0, y0 - ny * h0),
    ], c, alpha: alpha);
  }

  void addRimHighlight(_Rgba rimColor, {double alpha = 0.72}) {
    final copy = Uint8List.fromList(pixels);
    for (var y = 1; y < height - 1; y++) {
      for (var x = 1; x < width - 1; x++) {
        final i = (y * width + x) * 4;
        if (copy[i + 3] < 180) continue;
        final edgeLeft = copy[((y * width) + (x - 1)) * 4 + 3] < 80;
        final edgeTop = copy[(((y - 1) * width) + x) * 4 + 3] < 80;
        final edgeRight = copy[((y * width) + (x + 1)) * 4 + 3] < 80;
        if (edgeLeft || edgeTop) {
          blend(x, y, rimColor, alpha);
        } else if (edgeRight) {
          blend(x, y, rimColor, alpha * 0.45);
        }
      }
    }
  }

  void addOutline(_Rgba ink) {
    final copy = Uint8List.fromList(pixels);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final i = (y * width + x) * 4;
        if (copy[i + 3] > 0) continue;
        final touch = (x > 0 && copy[(y * width + x - 1) * 4 + 3] > 180) ||
            (x < width - 1 && copy[(y * width + x + 1) * 4 + 3] > 180) ||
            (y > 0 && copy[((y - 1) * width + x) * 4 + 3] > 180) ||
            (y < height - 1 && copy[((y + 1) * width + x) * 4 + 3] > 180);
        if (touch) {
          set(x, y, ink);
        }
      }
    }
  }

  void blitOver(_Canvas src, int ox, int oy, {int scale = 1}) {
    for (var y = 0; y < src.height; y++) {
      for (var x = 0; x < src.width; x++) {
        final si = (y * src.width + x) * 4;
        final a = src.pixels[si + 3];
        if (a == 0) continue;
        final c = _Rgba(src.pixels[si], src.pixels[si + 1], src.pixels[si + 2], a);
        for (var sy = 0; sy < scale; sy++) {
          for (var sx = 0; sx < scale; sx++) {
            set(ox + x * scale + sx, oy + y * scale + sy, c);
          }
        }
      }
    }
  }
}

final _ink = _Rgba.hex(0xFF101317);
final _inkSlate = _Rgba.hex(0xFF1A2229);
final _inkJade = _Rgba.hex(0xFF22363A);
final _jadeRim = _Rgba.hex(0xFF56B7B1);
final _jadeBright = _Rgba.hex(0xFF7AD6D0);
final _bronze = _Rgba.hex(0xFF9C7F52);
final _gold = _Rgba.hex(0xFFE9C46A);
final _parchment = _Rgba.hex(0xFFEAE0D5);
final _cinnabarDark = _Rgba.hex(0xFF832A1A);
final _cinnabar = _Rgba.hex(0xFFC84B31);
final _cinnabarHi = _Rgba.hex(0xFFE57A61);
final _steelDark = _Rgba.hex(0xFF56606B);
final _steelLight = _Rgba.hex(0xFFC6D2DC);

_Canvas _buildFemalePortrait() {
  const s = 128;
  final c = _Canvas(s, s);
  final bgCenter = _Rgba.hex(0xFF3E342A);
  final bgEdge = _Rgba.hex(0xFF13151A);

  // Warm dark ink-wood radial backdrop matching male portrait mood
  for (var y = 0; y < s; y++) {
    for (var x = 0; x < s; x++) {
      final dx = (x + 0.5 - s / 2) / (s / 2);
      final dy = (y + 0.5 - s * 0.44) / (s * 0.62);
      final d = math.sqrt(dx * dx + dy * dy).clamp(0.0, 1.0);
      c.set(x, y, bgCenter.mix(bgEdge, d));
    }
  }
  c.glow(64, 54, 48, _jadeRim, 0.14);
  c.glow(64, 50, 32, _gold, 0.08);

  // Subtle silhouette layer
  final sil = _Canvas(s, s);

  // Sweeping high ponytail flowing left-back
  sil.fillPolygon(<(double, double)>[
    (56, 28),
    (42, 34),
    (28, 56),
    (22, 84),
    (36, 78),
    (46, 56),
    (58, 42),
  ], _inkSlate);

  // Graceful sloping shoulders & high crossed hanfu collar
  sil.fillPolygon(<(double, double)>[
    (16, 128),
    (22, 102),
    (46, 86),
    (54, 74),
    (74, 74),
    (82, 86),
    (106, 102),
    (112, 128),
  ], _inkSlate);

  // Slender neck + head silhouette (3/4 graceful angle)
  sil.fillPolygon(<(double, double)>[
    (55, 62),
    (73, 62),
    (74, 80),
    (54, 80),
  ], _ink);
  sil.ellipse(65, 50, 20, 23, _ink);
  // Flowing side locks framing cheeks
  sil.taperedBand(48, 44, 43, 86, 8, 2.5, _ink);
  sil.taperedBand(82, 46, 84, 84, 7, 2.5, _ink);
  // High bun topknot
  sil.ellipse(62, 24, 12, 9, _ink);

  sil.addRimHighlight(_jadeRim, alpha: 0.72);
  c.blitOver(sil, 0, 0);

  // Delicate crossed-collar jade & ivory fold lines (pure elegance, no crude face)
  c.taperedBand(46, 86, 67, 118, 4.5, 2.5, _jadeRim, alpha: 0.65);
  c.taperedBand(50, 84, 68, 110, 2.2, 1.4, _parchment, alpha: 0.55);
  c.taperedBand(82, 86, 64, 112, 4.0, 2.0, _inkJade, alpha: 0.85);

  // Twin fluttering cinnabar-red silk ribbons streaming gracefully
  c.taperedBand(56, 26, 36, 40, 5.2, 3.6, _cinnabarDark);
  c.taperedBand(56, 25, 36, 39, 3.6, 2.4, _cinnabar);
  c.taperedBand(36, 40, 18, 62, 3.6, 1.6, _cinnabar);
  c.taperedBand(36, 39, 19, 60, 2.0, 0.9, _cinnabarHi);
  c.taperedBand(54, 29, 30, 58, 3.2, 1.4, _cinnabarDark);
  c.taperedBand(30, 58, 18, 76, 2.0, 0.8, _cinnabar);

  // Ornate jade-gold hairpin (trâm ngọc)
  c.taperedBand(38, 28, 86, 18, 3.2, 2.0, _gold);
  c.ellipse(38, 28, 5.2, 5.2, _jadeRim);
  c.ellipse(37, 27, 2.8, 2.8, _jadeBright);

  return c;
}

_Canvas _buildFemaleShowcase() {
  const w = 256;
  const h = 384;
  final c = _Canvas(w, h);
  final sil = _Canvas(w, h);

  // Subtle ambient ink halo behind swordswoman (strictly restrained, no neon glow)
  c.glow(128, 162, 108, _jadeRim, 0.08);

  // Flowing mortal steel straight sword (jian) angled gracefully down-left behind hand
  sil.taperedBand(92, 212, 36, 336, 8.5, 2.0, _steelDark);
  sil.taperedBand(90, 212, 37, 334, 4.0, 1.0, _steelLight);
  sil.taperedBand(76, 214, 106, 204, 6.5, 6.5, _bronze);
  sil.taperedBand(94, 206, 102, 184, 5.5, 4.5, _bronze);
  sil.ellipse(103, 182, 4.2, 4.2, _gold);

  // Long sweeping ponytail & flowing rear hair
  sil.fillPolygon(<(double, double)>[
    (124, 56),
    (102, 68),
    (82, 114),
    (74, 174),
    (92, 166),
    (108, 118),
    (122, 82),
  ], _inkSlate);

  // Graceful wide flowing giao lĩnh skirt & billowing split hem
  sil.fillPolygon(<(double, double)>[
    (106, 178),
    (150, 178),
    (194, 310),
    (168, 326),
    (150, 272),
    (130, 322),
    (112, 274),
    (86, 326),
    (66, 306),
  ], _inkSlate);
  // Subtle lower ink-jade inner dress folds
  sil.fillPolygon(<(double, double)>[
    (112, 188),
    (144, 188),
    (154, 322),
    (106, 320),
  ], _inkJade);

  // Slender tall martial boots firmly grounded around y = 368..374
  sil.fillPolygon(<(double, double)>[
    (106, 312),
    (122, 312),
    (121, 366),
    (102, 372),
    (92, 368),
    (102, 352),
  ], _ink);
  sil.fillPolygon(<(double, double)>[
    (136, 312),
    (152, 312),
    (156, 356),
    (168, 370),
    (154, 372),
    (138, 366),
  ], _ink);

  // Slender upper torso & wide graceful sleeves
  sil.fillPolygon(<(double, double)>[
    (116, 102),
    (140, 102),
    (162, 118),
    (148, 180),
    (108, 180),
    (94, 118),
  ], _ink);
  // Right (viewer-left) poised sword sleeve
  sil.taperedBand(104, 122, 92, 198, 22, 14, _inkSlate);
  sil.fillPolygon(<(double, double)>[
    (92, 134),
    (112, 144),
    (102, 212),
    (82, 198),
  ], _inkSlate);
  // Left (viewer-right) graceful poised sleeve
  sil.taperedBand(152, 122, 174, 186, 22, 15, _inkSlate);
  sil.fillPolygon(<(double, double)>[
    (144, 136),
    (166, 138),
    (184, 210),
    (160, 198),
  ], _inkSlate);

  // Neck, graceful head & high bun
  sil.fillPolygon(<(double, double)>[
    (121, 86),
    (135, 86),
    (136, 106),
    (120, 106),
  ], _ink);
  sil.ellipse(129, 70, 16, 20, _ink);
  sil.ellipse(126, 46, 10, 8, _ink);

  // Add moonlit jade rim light along left/top contours
  sil.addRimHighlight(_jadeRim, alpha: 0.72);
  c.blitOver(sil, 0, 0);

  // Delicate crossed-collar lines, waist sash, jade pendant, and bronze trim
  c.taperedBand(112, 108, 130, 152, 3.8, 2.2, _jadeRim, alpha: 0.78);
  c.taperedBand(116, 106, 132, 144, 2.0, 1.4, _parchment, alpha: 0.65);
  c.taperedBand(144, 108, 128, 146, 3.2, 2.0, _inkJade, alpha: 0.9);
  // Waist sash
  c.fillPolygon(<(double, double)>[
    (106, 170),
    (150, 170),
    (153, 184),
    (103, 184),
  ], _bronze);
  c.fillRect(121, 171, 14, 11, _gold);
  c.fillRect(124, 173, 8, 7, _inkJade);
  // Hanging jade pendant + red tassel
  c.taperedBand(140, 184, 146, 218, 2.6, 1.8, _cinnabarDark);
  c.ellipse(146, 222, 5.5, 7.5, _jadeRim);
  c.ellipse(145, 220, 2.8, 4.0, _jadeBright);
  c.taperedBand(146, 230, 144, 252, 3.0, 1.4, _cinnabar);

  // Sweeping cinnabar-red waist sash tail & hair ribbons
  c.taperedBand(122, 48, 92, 68, 5.5, 3.8, _cinnabarDark);
  c.taperedBand(122, 47, 92, 66, 3.6, 2.6, _cinnabar);
  c.taperedBand(92, 68, 66, 102, 3.6, 1.5, _cinnabar);
  c.taperedBand(92, 66, 68, 98, 1.8, 0.8, _cinnabarHi);
  c.taperedBand(120, 52, 82, 92, 3.0, 1.3, _cinnabarDark);
  c.taperedBand(82, 92, 68, 118, 1.8, 0.8, _cinnabar);

  // Ornate jade-gold hairpin (trâm ngọc)
  c.taperedBand(104, 52, 152, 41, 3.5, 2.2, _gold);
  c.ellipse(103, 52, 5.0, 5.0, _jadeRim);
  c.ellipse(102, 51, 2.6, 2.6, _jadeBright);

  return c;
}

_Canvas _buildFemaleChibiFrame(int mode) {
  // mode: 0 = idle0, 1 = idle1 (-1px lift), 2 = walk0, 3 = walk1 (pass), 4 = walk2, 5 = walk3
  const w = 48;
  const h = 64;
  final c = _Canvas(w, h);

  final lift = (mode == 1 || mode == 3 || mode == 5) ? -1.0 : 0.0;
  final isStrideA = mode == 2;
  final isStrideB = mode == 4;
  final sway = switch (mode) {
    2 => -2.2,
    4 => 2.2,
    3 => 1.0,
    5 => -1.0,
    1 => -0.8,
    _ => 0.0,
  };

  // Thin mortal steel sword pointing down-left
  c.taperedBand(16.0, 38.0 + lift, 6.0, 54.0 + lift, 2.4, 1.0, _steelLight);
  c.taperedBand(14.0, 39.0 + lift, 19.0, 36.0 + lift, 1.8, 1.8, _gold);

  // Sweeping ponytail behind head
  c.fillPolygon(<(double, double)>[
    (22.0, 14.0 + lift),
    (15.0 + sway * 0.5, 20.0 + lift),
    (11.0 + sway, 32.0 + lift),
    (17.0 + sway * 0.6, 29.0 + lift),
    (21.0, 20.0 + lift),
  ], _inkSlate);

  // Legs / boots striding cleanly (bottom anchored at y = 61)
  final lFootX = isStrideA ? 18.0 : (isStrideB ? 23.0 : 20.5);
  final rFootX = isStrideA ? 30.0 : (isStrideB ? 25.0 : 27.5);
  final lFootY = isStrideA ? 58.0 : (isStrideB ? 61.0 : 61.0);
  final rFootY = isStrideB ? 58.0 : (isStrideA ? 61.0 : 61.0);
  c.taperedBand(22.0, 48.0, lFootX, lFootY, 4.4, 3.6, _ink);
  c.taperedBand(26.5, 48.0, rFootX, rFootY, 4.4, 3.6, _ink);

  // Flared flowing ink-jade dress skirt
  c.fillPolygon(<(double, double)>[
    (19.0, 36.0 + lift),
    (29.0, 36.0 + lift),
    (36.0 + sway * 0.6, 53.0),
    (24.0, 55.0),
    (12.0 + sway * 0.6, 53.0),
  ], _inkSlate);
  c.fillPolygon(<(double, double)>[
    (21.0, 38.0 + lift),
    (27.0, 38.0 + lift),
    (29.0, 54.0),
    (19.0, 54.0),
  ], _inkJade);

  // Upper torso & graceful sleeves
  c.fillPolygon(<(double, double)>[
    (19.0, 27.0 + lift),
    (29.0, 27.0 + lift),
    (32.5, 36.5 + lift),
    (15.5, 36.5 + lift),
  ], _ink);
  // Jade crossed collar highlight
  c.taperedBand(21.0, 27.5 + lift, 25.0, 34.0 + lift, 1.4, 1.2, _jadeRim);
  // Gold waist sash
  c.fillRect(19, (35 + lift).round(), 10, 2, _gold);

  // Cute Chibi head silhouette + high bun (no crude drawn face)
  c.ellipse(24.5, 19.0 + lift, 9.2, 8.8, _ink);
  c.ellipse(23.5, 9.5 + lift, 4.6, 3.6, _ink);
  // Jade-gold hairpin
  c.taperedBand(15.0, 12.0 + lift, 32.0, 9.0 + lift, 1.6, 1.2, _gold);
  c.ellipse(15.0, 12.0 + lift, 2.0, 2.0, _jadeBright);

  // Vivid fluttering cinnabar ribbon
  c.taperedBand(21.0, 11.5 + lift, 12.0 + sway * 0.8, 17.5 + lift, 2.0, 1.4, _cinnabar);
  c.taperedBand(12.0 + sway * 0.8, 17.5 + lift, 7.0 + sway, 24.5 + lift, 1.4, 0.9, _cinnabarHi);

  // Crisp subtle jade rim highlight + #101317 pixel outline matching map sprites
  c.addRimHighlight(_jadeRim, alpha: 0.45);
  c.addOutline(_ink);
  return c;
}

void main(List<String> args) {
  const outDir = 'assets/images/hero';
  Directory(outDir).createSync(recursive: true);

  final portrait = _buildFemalePortrait();
  final showcase = _buildFemaleShowcase();
  final frames = <_Canvas>[
    for (var i = 0; i < 6; i++) _buildFemaleChibiFrame(i),
  ];

  File('$outDir/hero_female_portrait.png').writeAsBytesSync(_encodePng(portrait));
  File('$outDir/hero_female_showcase.png').writeAsBytesSync(_encodePng(showcase));
  File('$outDir/chibi_female_idle_0.png').writeAsBytesSync(_encodePng(frames[0]));
  File('$outDir/chibi_female_idle_1.png').writeAsBytesSync(_encodePng(frames[1]));
  File('$outDir/chibi_female_walk_0.png').writeAsBytesSync(_encodePng(frames[2]));
  File('$outDir/chibi_female_walk_1.png').writeAsBytesSync(_encodePng(frames[3]));
  File('$outDir/chibi_female_walk_2.png').writeAsBytesSync(_encodePng(frames[4]));
  File('$outDir/chibi_female_walk_3.png').writeAsBytesSync(_encodePng(frames[5]));

  final qaIdx = args.indexOf('--qa');
  if (qaIdx >= 0 && qaIdx + 1 < args.length) {
    final sheet = _Canvas(960, 680);
    sheet.fillRect(0, 0, sheet.width, sheet.height, _Rgba.hex(0xFF1A1C20));
    sheet.fillRect(20, 20, 148, 148, _Rgba.hex(0xFF262420));
    sheet.blitOver(portrait, 30, 30);
    sheet.fillRect(190, 20, 276, 404, _Rgba.hex(0xFF121417));
    sheet.blitOver(showcase, 200, 30);
    sheet.fillRect(486, 20, 276, 404, _Rgba.hex(0xFFEAE0D5));
    sheet.blitOver(showcase, 496, 30);

    const scale = 3;
    final fw = frames.first.width * scale;
    final fh = frames.first.height * scale;
    for (var i = 0; i < frames.length; i++) {
      final bx = 20 + i * (fw + 12);
      const by = 450;
      sheet.fillRect(bx, by, fw ~/ 2, fh, _Rgba.hex(0xFF6B8E55));
      sheet.fillRect(bx + fw ~/ 2, by, fw - fw ~/ 2, fh, _Rgba.hex(0xFF121417));
      sheet.blitOver(frames[i], bx, by, scale: scale);
    }
    final qaFile = File(args[qaIdx + 1])..parent.createSync(recursive: true);
    qaFile.writeAsBytesSync(_encodePng(sheet));
    stdout.writeln('Wrote Female placeholder QA sheet: ${args[qaIdx + 1]}');
  }

  stdout.writeln(
    'Generated 8 female ink-wash placeholder PNGs in $outDir '
    '(portrait=${(File('$outDir/hero_female_portrait.png').lengthSync() / 1024).toStringAsFixed(1)} KB, '
    'showcase=${(File('$outDir/hero_female_showcase.png').lengthSync() / 1024).toStringAsFixed(1)} KB).',
  );
}

Uint8List _encodePng(_Canvas canvas) {
  final raw = BytesBuilder(copy: false);
  for (var y = 0; y < canvas.height; y++) {
    raw.addByte(0);
    raw.add(
      Uint8List.sublistView(
        canvas.pixels,
        y * canvas.width * 4,
        (y + 1) * canvas.width * 4,
      ),
    );
  }
  final compressed = zlib.encode(raw.toBytes());
  final ihdr = ByteData(13)
    ..setUint32(0, canvas.width, Endian.big)
    ..setUint32(4, canvas.height, Endian.big)
    ..setUint8(8, 8)
    ..setUint8(9, 6)
    ..setUint8(10, 0)
    ..setUint8(11, 0)
    ..setUint8(12, 0);

  return (BytesBuilder(copy: false)
        ..add(const <int>[137, 80, 78, 71, 13, 10, 26, 10])
        ..add(_chunk('IHDR', ihdr.buffer.asUint8List()))
        ..add(_chunk('IDAT', Uint8List.fromList(compressed)))
        ..add(_chunk('IEND', Uint8List(0))))
      .toBytes();
}

Uint8List _chunk(String type, Uint8List data) {
  final typeBytes = ascii.encode(type);
  final len = ByteData(4)..setUint32(0, data.length, Endian.big);
  final crcInput = BytesBuilder(copy: false)
    ..add(typeBytes)
    ..add(data);
  final crc = ByteData(4)..setUint32(0, _crc32(crcInput.toBytes()), Endian.big);
  return (BytesBuilder(copy: false)
        ..add(len.buffer.asUint8List())
        ..add(typeBytes)
        ..add(data)
        ..add(crc.buffer.asUint8List()))
      .toBytes();
}

int _crc32(Uint8List bytes) {
  var crc = 0xFFFFFFFF;
  for (final b in bytes) {
    crc ^= b;
    for (var i = 0; i < 8; i++) {
      if ((crc & 1) != 0) {
        crc = (crc >> 1) ^ 0xEDB88320;
      } else {
        crc >>= 1;
      }
    }
  }
  return crc ^ 0xFFFFFFFF;
}
