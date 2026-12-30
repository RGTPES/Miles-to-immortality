import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

// Pure-Dart procedural pixel-art generator for the Xianxia / Thủy Mặc Cổ Phong
// Character Showcase Stage (`240x320`) and HUD Bust Portrait (`64x64`).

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

  void rect(int x, int y, int w, int h, _Rgba c) {
    for (var py = y; py < y + h; py++) {
      for (var px = x; px < x + w; px++) {
        set(px, py, c);
      }
    }
  }

  void rectBlend(int x, int y, int w, int h, _Rgba c, double alpha) {
    for (var py = y; py < y + h; py++) {
      for (var px = x; px < x + w; px++) {
        blend(px, py, c, alpha);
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
        final dx = (px + 0.5 - cx);
        final dy = (py + 0.5 - cy);
        final d = math.sqrt(dx * dx + dy * dy);
        if (d >= radius) continue;
        final f = 1.0 - d / radius;
        blend(px, py, color, peakAlpha * f * f);
      }
    }
  }

  void line(int x0, int y0, int x1, int y1, _Rgba c, {double alpha = 1.0}) {
    var dx = (x1 - x0).abs();
    var sx = x0 < x1 ? 1 : -1;
    var dy = -(y1 - y0).abs();
    var sy = y0 < y1 ? 1 : -1;
    var err = dx + dy;
    var x = x0;
    var y = y0;
    while (true) {
      blend(x, y, c, alpha);
      if (x == x1 && y == y1) break;
      final e2 = 2 * err;
      if (e2 >= dy) {
        err += dy;
        x += sx;
      }
      if (e2 <= dx) {
        err += dx;
        y += sy;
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
    _Rgba c,
  ) {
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
    ], c);
  }
}

int _hash(int x, int y, int seed) {
  var h = x * 374761393 + y * 668265263 + seed * 1442695041;
  h = (h ^ (h >> 13)) * 1274126177;
  return (h ^ (h >> 16)) & 0x7FFFFFFF;
}

_Canvas _buildXianxiaStageBackdrop() {
  const w = 240;
  const h = 320;
  final c = _Canvas(w, h);

  final skyTop = _Rgba.hex(0xFF0E1319);
  final skyMid = _Rgba.hex(0xFF18252E);
  final skyLow = _Rgba.hex(0xFF284145);
  final jadeMist = _Rgba.hex(0xFF5FA7A2);
  final parchmentMoon = _Rgba.hex(0xFFF0E6D2);
  final ink = _Rgba.hex(0xFF121417);
  final woodDark = _Rgba.hex(0xFF1E1713);
  final woodMid = _Rgba.hex(0xFF33261E);
  final woodHi = _Rgba.hex(0xFF533E2E);
  final bronze = _Rgba.hex(0xFF8C734B);
  final bronzeHi = _Rgba.hex(0xFFC9A66B);
  final gold = _Rgba.hex(0xFFE9C46A);
  final amber = _Rgba.hex(0xFFD9822B);
  final cinnabar = _Rgba.hex(0xFFC84B31);
  final slateDark = _Rgba.hex(0xFF20262B);
  final slateMid = _Rgba.hex(0xFF323B42);
  final slateHi = _Rgba.hex(0xFF4A5660);

  // 1. Twilight ink-to-jade sky gradient
  for (var y = 0; y < 236; y++) {
    final t = y / 236.0;
    final col = t < 0.55
        ? skyTop.mix(skyMid, t / 0.55)
        : skyMid.mix(skyLow, (t - 0.55) / 0.45);
    c.rect(0, y, w, 1, col);
  }

  // Subtle distant stars in upper sky
  for (var i = 0; i < 42; i++) {
    final sx = 12 + (_hash(i, 1, 77) % (w - 24));
    final sy = 10 + (_hash(i, 2, 77) % 92);
    final bright = (_hash(i, 3, 77) % 3 == 0) ? 0.58 : 0.28;
    c.blend(sx, sy, parchmentMoon, bright);
  }

  // 2. Pale parchment full moon with serene mist halo
  const moonX = 120.0;
  const moonY = 68.0;
  c.glow(moonX, moonY, 64, jadeMist, 0.20);
  c.glow(moonX, moonY, 38, parchmentMoon, 0.26);
  c.ellipse(moonX, moonY, 21, 21, parchmentMoon);
  // Subtle lunar ink craters
  c.ellipse(moonX - 6, moonY - 4, 5, 4, _Rgba.hex(0xFFD4C9B3), alpha: 0.42);
  c.ellipse(moonX + 7, moonY + 5, 6, 4, _Rgba.hex(0xFFD4C9B3), alpha: 0.35);
  c.ellipse(moonX + 3, moonY - 9, 3, 3, _Rgba.hex(0xFFD4C9B3), alpha: 0.30);

  // Thin horizontal cloud wisps across the moon
  for (var i = 0; i < 2; i++) {
    final cy = 62 + i * 13;
    final cw = 42 + i * 14;
    final cx = 92 + i * 24;
    c.rectBlend(cx, cy, cw, 2, jadeMist.mix(parchmentMoon, 0.45), 0.22);
    c.rectBlend(cx + 8, cy - 1, cw - 16, 1, parchmentMoon, 0.16);
  }

  // 3. Three layered ink-wash mountain ranges (classic Thủy Mặc depth)
  void drawMountainLayer({
    required double baseH,
    required double amp1,
    required double amp2,
    required double phase,
    required _Rgba ridgeColor,
    required _Rgba mistColor,
    required int mistHeight,
  }) {
    for (var x = 0; x < w; x++) {
      final nx = x / w;
      final ridge = baseH -
          (math.sin(nx * math.pi * 2.2 + phase).abs() * amp1 +
              math.sin(nx * math.pi * 5.7 + phase * 1.9).abs() * amp2 +
              math.cos(nx * math.pi * 1.1 - 0.5).abs() * 14.0);
      final ry = ridge.round().clamp(40, 232);
      for (var y = ry; y < 236; y++) {
        final depth = ((y - ry) / mistHeight).clamp(0.0, 1.0);
        c.set(x, y, ridgeColor.mix(mistColor, depth * 0.65));
      }
      // Faint moonlit rim highlight along mountain peak silhouette
      c.blend(x, ry, parchmentMoon.mix(jadeMist, 0.5), 0.18);
    }
  }

  // Far misty peak
  drawMountainLayer(
    baseH: 152,
    amp1: 42,
    amp2: 14,
    phase: 0.4,
    ridgeColor: _Rgba.hex(0xFF203038),
    mistColor: _Rgba.hex(0xFF3E6163),
    mistHeight: 65,
  );

  // Soft drifting jade-white valley mist band 1
  for (var x = 0; x < w; x++) {
    final wave = (math.sin(x * 0.045) * 6 + math.cos(x * 0.022) * 4).round();
    final my = 156 + wave;
    c.glow(x.toDouble(), my.toDouble(), 16, jadeMist.mix(parchmentMoon, 0.45), 0.06);
  }

  // Mid jagged peak
  drawMountainLayer(
    baseH: 184,
    amp1: 38,
    amp2: 18,
    phase: 2.1,
    ridgeColor: _Rgba.hex(0xFF172227),
    mistColor: _Rgba.hex(0xFF2D4B4B),
    mistHeight: 48,
  );

  // Valley mist band 2
  for (var x = 0; x < w; x++) {
    final wave = (math.sin(x * 0.055 + 1.8) * 5).round();
    final my = 196 + wave;
    c.glow(x.toDouble(), my.toDouble(), 14, jadeMist.mix(parchmentMoon, 0.35), 0.07);
  }

  // Foreground dark ink cliff foothills framing left & right
  drawMountainLayer(
    baseH: 222,
    amp1: 22,
    amp2: 10,
    phase: 3.7,
    ridgeColor: _Rgba.hex(0xFF11161A),
    mistColor: _Rgba.hex(0xFF1E2B2E),
    mistHeight: 28,
  );

  // 4. Gnarled ink-wash pine silhouettes rising from far left & right ledges
  void drawPineSilhouette(int bx, int by, int dir) {
    // Trunk
    for (var i = 0; i < 48; i++) {
      final px = bx + ((math.sin(i * 0.14) * 5) * dir).round() + (i ~/ 8) * dir;
      final py = by - i;
      c.rect(px, py, 3, 2, ink);
    }
    // Tiered needle clouds
    const tufts = <(int, int, int, int)>[
      (12, -26, 15, 5),
      (22, -38, 17, 5),
      (8, -46, 14, 5),
      (28, -22, 11, 4),
    ];
    for (final t in tufts) {
      final cx = bx + t.$1 * dir;
      final cy = by + t.$2;
      c.ellipse(cx.toDouble(), cy.toDouble(), t.$3.toDouble(), t.$4.toDouble(), ink);
      c.ellipse(
        cx.toDouble(),
        (cy - 1).toDouble(),
        (t.$3 - 3).toDouble(),
        (t.$4 - 2).toDouble(),
        _Rgba.hex(0xFF1B2B2C),
        alpha: 0.72,
      );
    }
  }

  drawPineSilhouette(20, 228, 1);
  drawPineSilhouette(220, 228, -1);

  // 5. Elevated carved dark-stone courtyard terrace (y=224..320)
  for (var y = 224; y < h; y++) {
    final t = (y - 224) / (h - 224);
    c.rect(0, y, w, 1, slateMid.mix(ink, t * 0.72));
  }
  // Balustrade rear stone edge with subtle bronze trim
  c.rect(0, 222, w, 3, slateHi);
  c.rect(0, 225, w, 1, bronze);
  c.rect(0, 226, w, 2, ink);
  // Subtle perspective stone floor tiles
  for (var i = 0; i <= 10; i++) {
    final topX = 20 + i * 20;
    final botX = -20 + i * 28;
    c.line(topX, 228, botX, h - 1, ink, alpha: 0.45);
  }
  for (final ry in const <int>[236, 248, 263, 282, 304]) {
    c.rectBlend(0, ry, w, 1, ink, 0.42);
    c.rectBlend(0, ry + 1, w, 1, slateHi, 0.14);
  }
  // Subtle low carved stone railing posts in background
  for (var px = 38; px <= 202; px += 41) {
    c.rect(px - 3, 210, 6, 13, slateDark);
    c.rect(px - 4, 208, 8, 3, slateHi);
    c.rect(px - 2, 211, 1, 11, slateHi);
  }
  c.rect(24, 216, 192, 2, slateMid);
  c.rect(24, 216, 192, 1, bronze);

  // Centered carved stone & bronze courtyard medallion directly beneath the hero's boots
  const pedX = 120.0;
  const pedY = 264.0;
  c.glow(pedX, pedY, 54, gold, 0.14);
  c.ellipse(pedX, pedY, 50, 17, ink, alpha: 0.52);
  c.ellipse(pedX, pedY, 46, 15, slateDark.mix(bronze, 0.25));
  c.ellipse(pedX, pedY, 43, 13.5, slateMid.mix(bronze, 0.12));
  c.ellipse(pedX, pedY, 34, 10.5, bronze, alpha: 0.55);
  c.ellipse(pedX, pedY, 32, 9.5, slateMid.mix(slateHi, 0.25));
  c.ellipse(pedX, pedY, 18, 5.5, jadeMist, alpha: 0.14);
  // 4 tiny cardinal bronze inlay marks on terrace ring
  c.rect(119, 250, 2, 3, gold);
  c.rect(119, 275, 2, 3, gold);
  c.rect(78, 263, 4, 2, gold);
  c.rect(158, 263, 4, 2, gold);

  // 6. Dark timber pavilion pillars framing left & right edges + curved slate eaves overhead
  void drawPillar(int x0) {
    c.rect(x0, 0, 18, 232, woodDark);
    c.rect(x0 + 3, 0, 8, 232, woodMid);
    c.rect(x0 + 5, 0, 2, 232, woodHi);
    // Cinnabar upper collar accent band
    c.rect(x0, 28, 18, 4, cinnabar);
    c.rect(x0, 32, 18, 1, bronzeHi);
    // Stone plinth base
    c.rect(x0 - 2, 222, 22, 12, slateDark);
    c.rect(x0 - 2, 222, 22, 2, slateHi);
    c.rect(x0 - 2, 233, 22, 2, ink);
  }

  drawPillar(4);
  drawPillar(w - 22);

  // Curved slate pavilion roof eaves across top corners
  for (var x = 0; x < 72; x++) {
    final droop = ((72 - x) * (72 - x) / 360).round();
    final eaveY = 8 + droop;
    c.rect(x, 0, 1, eaveY, slateDark);
    c.set(x, eaveY, bronze);
    c.set(x, eaveY + 1, ink);
    if (x % 6 == 0) {
      c.rectBlend(x, 0, 1, eaveY, ink, 0.4);
    }
  }
  for (var x = w - 72; x < w; x++) {
    final dx = x - (w - 72);
    final droop = (dx * dx / 360).round();
    final eaveY = 8 + droop;
    c.rect(x, 0, 1, eaveY, slateDark);
    c.set(x, eaveY, bronze);
    c.set(x, eaveY + 1, ink);
    if (x % 6 == 0) {
      c.rectBlend(x, 0, 1, eaveY, ink, 0.4);
    }
  }
  // Top timber lintel beam spanning cleanly between pillars
  c.rect(0, 0, w, 12, woodDark);
  c.rect(0, 12, w, 3, woodMid);
  c.rect(0, 15, w, 1, bronze);
  c.rect(0, 16, w, 1, ink);

  // 7. Two warm glowing bronze oil lanterns hanging inside left & right pillars
  void drawLantern(int lx, int ly) {
    // Bracket & chain
    c.rect(lx < w ~/ 2 ? 22 : lx + 2, ly - 18, lx < w ~/ 2 ? lx - 20 : w - 22 - (lx + 2), 2, woodMid);
    c.rect(lx, ly - 18, 2, 10, bronze);
    // Warm radial lantern glow pool
    c.glow(lx + 1, ly + 5, 42, amber, 0.24);
    c.glow(lx + 1, ly + 5, 22, gold, 0.34);
    // Lantern cap & base
    c.rect(lx - 5, ly - 8, 12, 3, bronzeHi);
    c.rect(lx - 6, ly - 5, 14, 1, ink);
    // Glowing amber parchment lantern body
    c.rect(lx - 5, ly - 4, 12, 13, amber);
    c.rect(lx - 3, ly - 3, 8, 11, gold);
    c.rect(lx - 1, ly - 1, 4, 7, parchmentMoon);
    // Lattice ribs
    c.rect(lx - 5, ly + 2, 12, 1, bronze);
    c.rect(lx - 5, ly + 9, 12, 3, woodDark);
    c.rect(lx - 4, ly + 10, 10, 1, bronzeHi);
    // Tiny cinnabar tassel
    c.rect(lx, ly + 12, 2, 6, cinnabar);
  }

  drawLantern(34, 88);
  drawLantern(w - 36, 88);

  // Gentle soft vignette framing corners cleanly
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final nx = (x - w / 2) / (w / 2);
      final ny = (y - h / 2) / (h / 2);
      final d = math.sqrt(nx * nx + ny * ny);
      if (d > 0.78) {
        c.blend(x, y, ink, ((d - 0.78) / 0.65).clamp(0.0, 0.38));
      }
    }
  }

  return c;
}

_Canvas _buildHeroPortrait() {
  const s = 64;
  final c = _Canvas(s, s);

  final bgCenter = _Rgba.hex(0xFF3E342A);
  final bgEdge = _Rgba.hex(0xFF14161B);
  final ink = _Rgba.hex(0xFF121417);
  final hairDeep = _Rgba.hex(0xFF15141B);
  final hairDark = _Rgba.hex(0xFF1D1C26);
  final hairMid = _Rgba.hex(0xFF2E2C3B);
  final hairHi = _Rgba.hex(0xFF4F4C63);
  final hairSheen = _Rgba.hex(0xFF6A6980);
  final skinDark = _Rgba.hex(0xFFA0704E);
  final skinMid = _Rgba.hex(0xFFD4A782);
  final skinLight = _Rgba.hex(0xFFEBCAAA);
  final skinHi = _Rgba.hex(0xFFF5E1C8);
  final bronzeDark = _Rgba.hex(0xFF564228);
  final bronzeMid = _Rgba.hex(0xFF8C734B);
  final bronzeHi = _Rgba.hex(0xFFD3B474);
  final gold = _Rgba.hex(0xFFE9C46A);
  final cinnabarDark = _Rgba.hex(0xFF7D2818);
  final cinnabar = _Rgba.hex(0xFFC84B31);
  final cinnabarHi = _Rgba.hex(0xFFE47258);
  final robeDark = _Rgba.hex(0xFF1B242B);
  final robeMid = _Rgba.hex(0xFF2A3A46);
  final robeHi = _Rgba.hex(0xFF435968);
  final jadeDark = _Rgba.hex(0xFF206763);
  final jade = _Rgba.hex(0xFF3AAFA9);
  final jadeHi = _Rgba.hex(0xFF74D6D0);
  final parchment = _Rgba.hex(0xFFEAE0D5);
  final parchmentShade = _Rgba.hex(0xFFCBBBA4);
  final eyeIris = _Rgba.hex(0xFF1C2733);

  // Warm dark-ink radial backdrop with subtle moonlit rim glow
  for (var y = 0; y < s; y++) {
    for (var x = 0; x < s; x++) {
      final dx = (x + 0.5 - s / 2) / (s / 2);
      final dy = (y + 0.5 - (s * 0.44)) / (s * 0.62);
      final d = math.sqrt(dx * dx + dy * dy).clamp(0.0, 1.0);
      c.set(x, y, bgCenter.mix(bgEdge, d));
    }
  }
  c.glow(32, 30, 27, _Rgba.hex(0xFF736148), 0.18);

  // Sleek male rear martial hair tucked cleanly behind neck & shoulders
  c.fillPolygon(<(double, double)>[
    (17, 23),
    (47, 23),
    (50, 48),
    (45, 62),
    (19, 62),
    (14, 48),
  ], ink);
  c.fillPolygon(<(double, double)>[
    (18, 24),
    (46, 24),
    (48, 47),
    (44, 62),
    (20, 62),
    (16, 47),
  ], hairDeep);
  c.line(18, 30, 16, 48, hairMid);
  c.line(46, 30, 48, 48, hairMid);

  // Layered fluttering cinnabar silk ribbon tail from crown right
  c.taperedBand(40, 13, 50, 20, 3.8, 3.0, cinnabarDark);
  c.taperedBand(40, 12.2, 50, 19.2, 2.8, 2.2, cinnabar);
  c.taperedBand(50, 20, 56, 33, 2.8, 1.2, cinnabarDark);
  c.taperedBand(50, 19.2, 55.4, 32, 2.0, 0.9, cinnabarHi);
  c.taperedBand(41, 15, 48, 29, 2.2, 1.0, cinnabarDark);

  // Sloped Cổ Phong hanfu shoulders & layered crossed collar (giao lĩnh)
  c.fillPolygon(<(double, double)>[
    (6, 64),
    (8, 54),
    (22, 46),
    (42, 46),
    (56, 54),
    (58, 64),
  ], ink);
  c.fillPolygon(<(double, double)>[
    (7, 64),
    (9, 55),
    (22, 47),
    (42, 47),
    (55, 55),
    (57, 64),
  ], robeMid);
  c.fillPolygon(<(double, double)>[
    (34, 48),
    (55, 55),
    (57, 64),
    (32, 64),
  ], robeDark);
  c.fillPolygon(<(double, double)>[
    (9, 55),
    (22, 47),
    (24, 56),
    (11, 63),
  ], robeHi);

  // Crossed inner parchment & muted-jade outer collar
  c.taperedBand(22, 45.5, 33.5, 62, 4.2, 3.2, jade);
  c.taperedBand(21.5, 45.5, 32.5, 61, 1.6, 1.2, jadeHi);
  c.taperedBand(25.2, 45.2, 33.2, 58, 3.0, 2.2, parchment);
  c.taperedBand(42, 45.5, 32.0, 59, 4.0, 3.0, jadeDark);
  c.taperedBand(39, 45.2, 32.2, 56, 2.8, 2.0, parchmentShade);

  // Neck with warm chin cast shadow
  c.fillPolygon(<(double, double)>[
    (26.5, 39),
    (37.5, 39),
    (38, 50),
    (32, 55),
    (26, 50),
  ], skinMid);
  c.fillPolygon(<(double, double)>[
    (26.5, 39),
    (31.5, 39),
    (31.0, 52),
    (26.5, 49),
  ], skinLight);
  c.fillPolygon(<(double, double)>[
    (33.5, 39),
    (37.5, 39),
    (38, 49),
    (33.5, 51),
  ], skinDark);
  c.fillPolygon(<(double, double)>[
    (26, 39),
    (38, 39),
    (37, 45),
    (27, 45),
  ], skinDark, alpha: 0.72);

  // Ears
  c.ellipse(17.5, 30.5, 2.6, 4.4, skinDark);
  c.ellipse(18.0, 30.2, 1.7, 3.0, skinMid);
  c.ellipse(46.5, 30.5, 2.6, 4.4, skinDark);
  c.ellipse(46.0, 30.2, 1.7, 3.0, skinMid);

  // Slender heroic V-jawline face (slight 3/4 warmth, zero square corners)
  c.fillPolygon(<(double, double)>[
    (18.5, 19.0),
    (45.5, 19.0),
    (45.8, 31.0),
    (42.2, 38.5),
    (34.8, 43.2),
    (29.8, 43.2),
    (21.8, 38.2),
    (18.2, 30.8),
  ], ink);
  c.fillPolygon(<(double, double)>[
    (19.6, 19.8),
    (44.4, 19.8),
    (44.6, 30.6),
    (41.2, 37.6),
    (34.4, 42.0),
    (30.2, 42.0),
    (22.8, 37.4),
    (19.4, 30.4),
  ], skinMid);
  // Warm light plane
  c.fillPolygon(<(double, double)>[
    (20.6, 20.4),
    (39.0, 20.4),
    (38.0, 34.5),
    (30.8, 40.2),
    (23.2, 35.6),
    (20.6, 29.5),
  ], skinLight);
  c.ellipse(27.5, 24.5, 5.2, 2.8, skinHi, alpha: 0.65);
  c.ellipse(25.5, 32.5, 3.2, 2.2, skinHi, alpha: 0.42);
  // Soft jawline contour shade (no harsh scratch line across cheek)
  c.ellipse(38.0, 36.2, 4.2, 3.0, skinDark, alpha: 0.24);

  // Sharp nose bridge & calm resolute mouth
  c.line(32, 27, 32, 32, skinHi, alpha: 0.52);
  c.set(32, 33, skinDark);
  c.set(33, 33, skinDark);
  c.set(31, 33, skinMid);
  c.rect(29, 37, 6, 1, skinDark);
  c.set(28, 37, skinMid);

  // Clean slanting sword-brows (kiếm mi) with breathing space above eyes
  c.taperedBand(21.2, 23.6, 29.2, 25.0, 1.9, 1.2, hairDeep);
  c.line(22, 23, 28, 24, hairMid);
  c.taperedBand(35.0, 25.0, 43.0, 23.6, 1.2, 1.9, hairDeep);
  c.line(36, 24, 42, 23, hairMid);

  // Sharp expressive almond eyes with crisp white glint
  // Left eye
  c.taperedBand(21.8, 27.6, 29.2, 28.0, 1.6, 1.3, ink);
  c.fillPolygon(<(double, double)>[
    (22.4, 28.1),
    (28.8, 28.3),
    (28.2, 30.6),
    (23.2, 30.5),
  ], parchment);
  c.rect(25, 28, 3, 3, eyeIris);
  c.set(26, 29, ink);
  c.set(25, 28, _Rgba.hex(0xFFFFFFFF));
  c.line(23, 31, 28, 31, skinDark, alpha: 0.65);
  // Right eye
  c.taperedBand(35.0, 28.0, 42.4, 27.6, 1.3, 1.6, ink);
  c.fillPolygon(<(double, double)>[
    (35.4, 28.3),
    (41.8, 28.1),
    (41.0, 30.5),
    (36.0, 30.6),
  ], parchment);
  c.rect(36, 28, 3, 3, eyeIris);
  c.set(37, 29, ink);
  c.set(36, 28, _Rgba.hex(0xFFFFFFFF));
  c.line(36, 31, 41, 31, skinDark, alpha: 0.65);

  // Rounded voluminous Cổ Phong hair crown dome & cool slate sheen
  c.fillPolygon(<(double, double)>[
    (16.0, 27.6),
    (16.6, 18.0),
    (21.8, 12.8),
    (32.0, 11.2),
    (42.2, 12.8),
    (47.4, 18.0),
    (48.0, 27.6),
    (44.2, 21.8),
    (38.0, 19.6),
    (26.0, 19.6),
    (19.8, 21.8),
  ], ink);
  c.fillPolygon(<(double, double)>[
    (17.0, 26.6),
    (17.6, 18.4),
    (22.2, 13.4),
    (32.0, 12.0),
    (41.8, 13.4),
    (46.4, 18.4),
    (47.0, 26.6),
    (43.6, 21.0),
    (38.0, 19.0),
    (26.0, 19.0),
    (20.4, 21.0),
  ], hairMid);
  c.fillPolygon(<(double, double)>[
    (20.4, 18.0),
    (24.5, 13.6),
    (38.0, 13.6),
    (42.0, 17.8),
    (33.0, 16.8),
    (25.5, 17.8),
  ], hairHi);
  c.line(24, 15, 36, 15, hairSheen);

  // Clean forehead bangs staying gracefully ABOVE the brows
  c.taperedBand(22.5, 18.6, 20.8, 23.2, 2.8, 0.8, hairDark);
  c.taperedBand(31.6, 18.4, 32.0, 22.8, 2.6, 0.8, hairDark);
  c.taperedBand(41.2, 18.6, 42.8, 23.2, 2.8, 0.8, hairDark);

  // Graceful tapered side-locks framing jaw & collarbones
  c.taperedBand(18.5, 20.2, 17.4, 43.0, 3.2, 0.9, hairDeep);
  c.taperedBand(19.0, 21.0, 18.2, 36.0, 1.5, 0.6, hairMid);
  c.taperedBand(45.5, 20.2, 46.6, 42.5, 3.2, 0.9, hairDeep);
  c.taperedBand(45.0, 21.0, 45.8, 35.5, 1.5, 0.6, hairMid);

  // High martial topknot bun + jade-inlaid bronze crown (ngọc quan) + hairpin
  c.ellipse(32.0, 8.8, 8.4, 5.8, ink);
  c.ellipse(31.8, 8.5, 7.2, 4.7, hairMid);
  c.ellipse(29.8, 6.8, 3.4, 1.9, hairHi);
  // Carved bronze crown band
  c.fillPolygon(<(double, double)>[
    (24.0, 10.6),
    (40.0, 10.6),
    (39.2, 14.8),
    (24.8, 14.8),
  ], bronzeMid);
  c.rect(25, 11, 14, 1, gold);
  c.rect(25, 14, 14, 1, bronzeDark);
  // Jade center inlay matching full-body crown
  c.rect(30, 11, 4, 3, jadeDark);
  c.rect(31, 12, 2, 2, jade);
  c.set(31, 12, jadeHi);
  // Refined horizontal bronze hairpin (trâm cài)
  c.rect(20, 9, 24, 2, ink);
  c.rect(21, 9, 22, 1, bronzeHi);
  c.rect(19, 8, 3, 3, gold);
  c.set(20, 9, cinnabar);

  return c;
}

void main() {
  final outDir = Directory('assets/images/hero')..createSync(recursive: true);

  final stagePng = _encodePng(_buildXianxiaStageBackdrop());
  final stageFile = File('${outDir.path}/stage_backdrop.png');
  stageFile.writeAsBytesSync(stagePng);

  final portraitPng = _encodePng(_buildHeroPortrait());
  final portraitFile = File('${outDir.path}/hero_portrait.png');
  portraitFile.writeAsBytesSync(portraitPng);

  stdout.writeln(
    'Generated stage_backdrop.png (240x320, ${(stagePng.length / 1024).toStringAsFixed(1)} KB) '
    'and hero_portrait.png (64x64, ${(portraitPng.length / 1024).toStringAsFixed(1)} KB).',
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
