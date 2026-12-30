import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

// Pure-Dart HD-2D Xianxia / Co Phong pixel art sprite generator for Miles to Immortality (v2.8).
// Produces:
// - assets/images/hero/body_idle_0..3.png (64x96, zero baked shadow)
// - assets/images/hero/body_walk_0..3.png (64x96, zero baked shadow)
// - assets/images/hero/armor_<item_id>_f0/f1.png (64x96)
// - assets/images/hero/weapon_<item_id>_f0/f1.png (64x96)
// - assets/images/hero/stage_backdrop.png (legacy 96x128; skipped with --skip-backdrop for 240x320 Xianxia stage)
// - assets/images/hero/icons/<item_id>.png (24x24)
// - assets/images/hero/icons/empty_{weapon,armor,accessory}.png (24x24)
// Optional: --preview <output.png> writes a 2x nearest-neighbor contact sheet.

const int _heroW = 64;
const int _heroH = 96;
const int _iconSize = 24;
const int _stageW = 96;
const int _stageH = 128;
const int _upperSplitY = 56;
const int _inhaleLift = -2;

// Core palette (Thuy Mac Co Phong + mortal martial tones)
final Rgba _ink = Rgba.hex(0xFF121417);
final Rgba _inkSoft = Rgba.hex(0xFF1F2227);
final Rgba _skinHi = Rgba.hex(0xFFF5E1C8);
final Rgba _skinLight = Rgba.hex(0xFFEBCAAA);
final Rgba _skinMid = Rgba.hex(0xFFD4A782);
final Rgba _skinDark = Rgba.hex(0xFFA0704E);
final Rgba _hairDeep = Rgba.hex(0xFF15141B);
final Rgba _hairDark = Rgba.hex(0xFF1D1C26);
final Rgba _hairMid = Rgba.hex(0xFF2E2C3B);
final Rgba _hairHi = Rgba.hex(0xFF4F4C63);
final Rgba _hairSheen = Rgba.hex(0xFF6A6980);
final Rgba _eyeWhite = Rgba.hex(0xFFF2ECE2);
final Rgba _eyeIris = Rgba.hex(0xFF1C2733);
final Rgba _bronzeDark = Rgba.hex(0xFF564228);
final Rgba _bronzeMid = Rgba.hex(0xFF8C734B);
final Rgba _bronzeHi = Rgba.hex(0xFFD3B474);
final Rgba _gold = Rgba.hex(0xFFE9C46A);
final Rgba _parchment = Rgba.hex(0xFFEAE0D5);
final Rgba _parchmentShade = Rgba.hex(0xFFCBBBA4);
final Rgba _pantsDark = Rgba.hex(0xFF1B1C20);
final Rgba _pantsMid = Rgba.hex(0xFF2D2E35);
final Rgba _pantsHi = Rgba.hex(0xFF464752);
final Rgba _bootDark = Rgba.hex(0xFF1B1512);
final Rgba _bootMid = Rgba.hex(0xFF3A2B22);
final Rgba _bootHi = Rgba.hex(0xFF5D4636);
final Rgba _tunicDeep = Rgba.hex(0xFF1B242B);
final Rgba _tunicDark = Rgba.hex(0xFF26333D);
final Rgba _tunicMid = Rgba.hex(0xFF354754);
final Rgba _tunicHi = Rgba.hex(0xFF4E6573);
final Rgba _beltDark = Rgba.hex(0xFF241D18);
final Rgba _beltMid = Rgba.hex(0xFF44362B);
final Rgba _beltHi = Rgba.hex(0xFF645040);
final Rgba _cinnabarDark = Rgba.hex(0xFF7D2818);
final Rgba _cinnabar = Rgba.hex(0xFFC84B31);
final Rgba _cinnabarHi = Rgba.hex(0xFFE47258);
final Rgba _jadeDark = Rgba.hex(0xFF206763);
final Rgba _jade = Rgba.hex(0xFF3AAFA9);
final Rgba _jadeHi = Rgba.hex(0xFF74D6D0);

class Rgba {
  const Rgba(this.r, this.g, this.b, [this.a = 255]);

  factory Rgba.hex(int argb) {
    return Rgba(
      (argb >> 16) & 0xFF,
      (argb >> 8) & 0xFF,
      argb & 0xFF,
      (argb >> 24) & 0xFF,
    );
  }

  final int r;
  final int g;
  final int b;
  final int a;

  Rgba withAlpha(int alpha) => Rgba(r, g, b, alpha);

  Rgba lerp(Rgba other, double t) {
    final c = t.clamp(0.0, 1.0);
    return Rgba(
      (r + (other.r - r) * c).round(),
      (g + (other.g - g) * c).round(),
      (b + (other.b - b) * c).round(),
      (a + (other.a - a) * c).round(),
    );
  }
}

class PixelCanvas {
  PixelCanvas(this.width, this.height)
    : pixels = Uint8List(width * height * 4);

  final int width;
  final int height;
  final Uint8List pixels;

  void set(int x, int y, Rgba c) {
    if (x < 0 || y < 0 || x >= width || y >= height || c.a == 0) {
      return;
    }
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

  void clearPixel(int x, int y) {
    if (x < 0 || y < 0 || x >= width || y >= height) {
      return;
    }
    final i = (y * width + x) * 4;
    pixels[i] = 0;
    pixels[i + 1] = 0;
    pixels[i + 2] = 0;
    pixels[i + 3] = 0;
  }

  Rgba get(int x, int y) {
    if (x < 0 || y < 0 || x >= width || y >= height) {
      return const Rgba(0, 0, 0, 0);
    }
    final i = (y * width + x) * 4;
    return Rgba(pixels[i], pixels[i + 1], pixels[i + 2], pixels[i + 3]);
  }

  void fillRect(int x, int y, int w, int h, Rgba c) {
    for (var dy = 0; dy < h; dy++) {
      for (var dx = 0; dx < w; dx++) {
        set(x + dx, y + dy, c);
      }
    }
  }

  void hline(int x0, int x1, int y, Rgba c) {
    final a = math.min(x0, x1);
    final b = math.max(x0, x1);
    for (var x = a; x <= b; x++) {
      set(x, y, c);
    }
  }

  void vline(int x, int y0, int y1, Rgba c) {
    final a = math.min(y0, y1);
    final b = math.max(y0, y1);
    for (var y = a; y <= b; y++) {
      set(x, y, c);
    }
  }

  void line(int x0, int y0, int x1, int y1, Rgba c) {
    var cx = x0;
    var cy = y0;
    final dx = (x1 - x0).abs();
    final dy = -(y1 - y0).abs();
    final sx = x0 < x1 ? 1 : -1;
    final sy = y0 < y1 ? 1 : -1;
    var err = dx + dy;
    while (true) {
      set(cx, cy, c);
      if (cx == x1 && cy == y1) {
        break;
      }
      final e2 = 2 * err;
      if (e2 >= dy) {
        err += dy;
        cx += sx;
      }
      if (e2 <= dx) {
        err += dx;
        cy += sy;
      }
    }
  }

  void thickLine(double x0, double y0, double x1, double y1, double radius, Rgba c) {
    final minX = (math.min(x0, x1) - radius - 1).floor();
    final maxX = (math.max(x0, x1) + radius + 1).ceil();
    final minY = (math.min(y0, y1) - radius - 1).floor();
    final maxY = (math.max(y0, y1) + radius + 1).ceil();
    final dx = x1 - x0;
    final dy = y1 - y0;
    final lenSq = dx * dx + dy * dy;
    for (var y = minY; y <= maxY; y++) {
      for (var x = minX; x <= maxX; x++) {
        double t = 0;
        if (lenSq > 1e-6) {
          t = (((x + 0.5) - x0) * dx + ((y + 0.5) - y0) * dy) / lenSq;
          t = t.clamp(0.0, 1.0);
        }
        final px = x0 + dx * t;
        final py = y0 + dy * t;
        final distSq = (x + 0.5 - px) * (x + 0.5 - px) + (y + 0.5 - py) * (y + 0.5 - py);
        if (distSq <= radius * radius) {
          set(x, y, c);
        }
      }
    }
  }

  void ellipse(double cx, double cy, double rx, double ry, Rgba c) {
    for (var y = (cy - ry - 1).floor(); y <= (cy + ry + 1).ceil(); y++) {
      for (var x = (cx - rx - 1).floor(); x <= (cx + rx + 1).ceil(); x++) {
        final nx = (x + 0.5 - cx) / rx;
        final ny = (y + 0.5 - cy) / ry;
        if (nx * nx + ny * ny <= 1.0) {
          set(x, y, c);
        }
      }
    }
  }

  /// Scanline polygon rasterizer for crisp non-boxy pixel silhouettes.
  void fillPolygon(List<(double, double)> pts, Rgba c) {
    if (pts.length < 3) {
      return;
    }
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
          final xi = pts[i].$1;
          final xj = pts[j].$1;
          nodes.add(xi + (sy - yi) / (yj - yi) * (xj - xi));
        }
        j = i;
      }
      nodes.sort();
      for (var i = 0; i + 1 < nodes.length; i += 2) {
        final x0 = math.max(0, nodes[i].round());
        final x1 = math.min(width - 1, (nodes[i + 1] - 0.01).round());
        for (var x = x0; x <= x1; x++) {
          set(x, y, c);
        }
      }
    }
  }

  /// Draws a smooth tapered band along a polyline (sleeves, blades, ribbons, sashes).
  void taperedBand(
    double x0,
    double y0,
    double x1,
    double y1,
    double w0,
    double w1,
    Rgba c,
  ) {
    final dx = x1 - x0;
    final dy = y1 - y0;
    final len = math.sqrt(dx * dx + dy * dy);
    if (len < 1e-4) {
      return;
    }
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

  void clearPolygon(List<(double, double)> pts) {
    if (pts.length < 3) {
      return;
    }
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
          final xi = pts[i].$1;
          final xj = pts[j].$1;
          nodes.add(xi + (sy - yi) / (yj - yi) * (xj - xi));
        }
        j = i;
      }
      nodes.sort();
      for (var i = 0; i + 1 < nodes.length; i += 2) {
        final x0 = math.max(0, nodes[i].round());
        final x1 = math.min(width - 1, (nodes[i + 1] - 0.01).round());
        for (var x = x0; x <= x1; x++) {
          clearPixel(x, y);
        }
      }
    }
  }

  void addOutline(Rgba outlineColor, {int minAlpha = 200}) {
    final out = PixelCanvas(width, height);
    out.pixels.setAll(0, pixels);
    const dirs = <List<int>>[
      <int>[1, 0],
      <int>[-1, 0],
      <int>[0, 1],
      <int>[0, -1],
    ];
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        if (get(x, y).a != 0) {
          continue;
        }
        for (final d in dirs) {
          if (get(x + d[0], y + d[1]).a >= minAlpha) {
            out.set(x, y, outlineColor);
            break;
          }
        }
      }
    }
    pixels.setAll(0, out.pixels);
  }

  void addSelectiveOutline(Rgba darkInk, {int minAlpha = 200}) {
    // Slightly softer top-edge outline and crisp dark ink on sides/bottom for HD-2D warmth.
    final out = PixelCanvas(width, height);
    out.pixels.setAll(0, pixels);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        if (get(x, y).a != 0) {
          continue;
        }
        final hasLeft = get(x - 1, y).a >= minAlpha;
        final hasRight = get(x + 1, y).a >= minAlpha;
        final hasUp = get(x, y - 1).a >= minAlpha;
        final hasDown = get(x, y + 1).a >= minAlpha;
        if (hasLeft || hasRight || hasUp || hasDown) {
          final isTopOnly = hasDown && !hasLeft && !hasRight && !hasUp;
          out.set(x, y, isTopOnly ? darkInk.lerp(_inkSoft, 0.45) : darkInk);
        }
      }
    }
    pixels.setAll(0, out.pixels);
  }

  void blit(PixelCanvas src, {int dx = 0, int dy = 0}) {
    for (var y = 0; y < src.height; y++) {
      for (var x = 0; x < src.width; x++) {
        final c = src.get(x, y);
        if (c.a > 0) {
          set(x + dx, y + dy, c);
        }
      }
    }
  }

  void blitScaled(PixelCanvas src, {required int dx, required int dy, required int scale}) {
    for (var y = 0; y < src.height; y++) {
      for (var x = 0; x < src.width; x++) {
        final c = src.get(x, y);
        if (c.a == 0) {
          continue;
        }
        fillRect(dx + x * scale, dy + y * scale, scale, scale, c);
      }
    }
  }

  PixelCanvas shiftVertical(int dy) {
    final out = PixelCanvas(width, height);
    out.blit(this, dy: dy);
    return out;
  }

  PixelCanvas shiftUpperBodyUp(int splitY, int dy) {
    final out = PixelCanvas(width, height);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final c = get(x, y);
        if (c.a == 0) {
          continue;
        }
        if (y <= splitY) {
          out.set(x, y + dy, c);
        } else {
          out.set(x, y, c);
        }
      }
    }
    // Bridge the shifted waist seam cleanly so zero horizontal gap appears.
    final gapStart = splitY + dy + 1;
    for (var y = gapStart; y <= splitY; y++) {
      for (var x = 0; x < width; x++) {
        if (out.get(x, y).a == 0 &&
            out.get(x, gapStart - 1).a > 128 &&
            out.get(x, splitY + 1).a > 128) {
          out.set(x, y, get(x, splitY));
        }
      }
    }
    return out;
  }

  Uint8List encodePng() {
    final raw = BytesBuilder(copy: false);
    for (var y = 0; y < height; y++) {
      raw.addByte(0);
      final start = y * width * 4;
      raw.add(Uint8List.sublistView(pixels, start, start + width * 4));
    }
    final compressed = zlib.encode(raw.toBytes());

    final out = BytesBuilder(copy: false);
    out.add(const <int>[137, 80, 78, 71, 13, 10, 26, 10]);

    final ihdr = ByteData(13)
      ..setUint32(0, width, Endian.big)
      ..setUint32(4, height, Endian.big)
      ..setUint8(8, 8)
      ..setUint8(9, 6)
      ..setUint8(10, 0)
      ..setUint8(11, 0)
      ..setUint8(12, 0);
    _writeChunk(out, 'IHDR', ihdr.buffer.asUint8List());
    _writeChunk(out, 'IDAT', Uint8List.fromList(compressed));
    _writeChunk(out, 'IEND', Uint8List(0));
    return out.toBytes();
  }

  static void _writeChunk(BytesBuilder out, String type, Uint8List data) {
    final lenBytes = ByteData(4)..setUint32(0, data.length, Endian.big);
    out.add(lenBytes.buffer.asUint8List());
    final typeBytes = ascii.encode(type);
    out.add(typeBytes);
    out.add(data);
    final crcInput = BytesBuilder(copy: false)
      ..add(typeBytes)
      ..add(data);
    final crcVal = _crc32(crcInput.toBytes());
    final crcBytes = ByteData(4)..setUint32(0, crcVal, Endian.big);
    out.add(crcBytes.buffer.asUint8List());
  }

  static final List<int> _crcTable = _buildCrcTable();

  static List<int> _buildCrcTable() {
    final table = List<int>.filled(256, 0);
    for (var n = 0; n < 256; n++) {
      var c = n;
      for (var k = 0; k < 8; k++) {
        if ((c & 1) != 0) {
          c = 0xEDB88320 ^ (c >> 1);
        } else {
          c = c >> 1;
        }
      }
      table[n] = c;
    }
    return table;
  }

  static int _crc32(Uint8List bytes) {
    var c = 0xFFFFFFFF;
    for (var i = 0; i < bytes.length; i++) {
      c = _crcTable[(c ^ bytes[i]) & 0xFF] ^ (c >> 8);
    }
    return (c ^ 0xFFFFFFFF) & 0xFFFFFFFF;
  }
}

enum ArmorStyle { cloth, stealth, beastHide, martialRobe, metalPlate }

class ArmorSpec {
  const ArmorSpec({
    required this.id,
    required this.style,
    required this.dark,
    required this.mid,
    required this.hi,
    required this.trimDark,
    required this.trimMid,
    required this.trimHi,
    required this.accent,
    this.hasFur = false,
    this.hasShoulderSpikes = false,
    this.hasLongCoat = false,
    this.hasMirror = false,
    this.hasGoldTrim = false,
  });

  final String id;
  final ArmorStyle style;
  final Rgba dark;
  final Rgba mid;
  final Rgba hi;
  final Rgba trimDark;
  final Rgba trimMid;
  final Rgba trimHi;
  final Rgba accent;
  final bool hasFur;
  final bool hasShoulderSpikes;
  final bool hasLongCoat;
  final bool hasMirror;
  final bool hasGoldTrim;
}

enum WeaponStyle { shortDao, dualDagger, ironStaff, sword, heavyDao, halberd }

class WeaponSpec {
  const WeaponSpec({
    required this.id,
    required this.style,
    required this.bladeDark,
    required this.bladeMid,
    required this.bladeHi,
    required this.hiltDark,
    required this.hiltMid,
    required this.hiltHi,
    this.tassel,
    this.broader = false,
  });

  final String id;
  final WeaponStyle style;
  final Rgba bladeDark;
  final Rgba bladeMid;
  final Rgba bladeHi;
  final Rgba hiltDark;
  final Rgba hiltMid;
  final Rgba hiltHi;
  final Rgba? tassel;
  final bool broader;
}

enum AccessoryStyle {
  woodCharm,
  leatherBracer,
  fangNecklace,
  scroll,
  boneAmulet,
  jadePendant,
  sealPendant,
}

class AccessorySpec {
  const AccessorySpec({
    required this.id,
    required this.style,
    required this.dark,
    required this.mid,
    required this.hi,
    required this.cord,
  });

  final String id;
  final AccessoryStyle style;
  final Rgba dark;
  final Rgba mid;
  final Rgba hi;
  final Rgba cord;
}

// ---------------------------------------------------------------------------
// Shared 64x96 Anatomical Head & Flowing Hair Helpers
// ---------------------------------------------------------------------------

void _paintRearHair(PixelCanvas canvas, {required double sway}) {
  // Sleek long male martial hair tucked gracefully behind neck & upper back
  canvas.fillPolygon(<(double, double)>[
    (24, 18),
    (40, 18),
    (42 + sway * 0.4, 31),
    (44 + sway * 0.85, 45),
    (40 + sway * 0.65, 48),
    (38 + sway * 0.45, 40),
    (26 + sway * 0.25, 40),
    (23 + sway * 0.35, 46),
    (20 + sway * 0.55, 42),
    (22 + sway * 0.3, 30),
  ], _hairDeep);

  canvas.fillPolygon(<(double, double)>[
    (25, 19),
    (39, 19),
    (40 + sway * 0.35, 31),
    (42 + sway * 0.75, 42),
    (39 + sway * 0.55, 38),
    (25 + sway * 0.25, 38),
    (22 + sway * 0.4, 42),
    (23 + sway * 0.25, 30),
  ], _hairDark);

  canvas.line(23, 25, (22 + sway * 0.4).round(), 41, _hairMid);
  canvas.line(41, 25, (43 + sway * 0.65).round(), 42, _hairMid);
}

void _paintRibbon(PixelCanvas canvas, {required double sway, required bool walking}) {
  final lift = walking ? -2.5 : 0.0;
  final tipX = 48.5 + sway * 1.3 + (walking ? 3.0 : 0.0);
  final tipY = 23.0 + lift + (sway > 1.5 ? -1.5 : 0.6);
  final midX = 41.5 + sway * 0.65 + (walking ? 1.5 : 0.0);
  final midY = 15.5 + lift * 0.6;

  // Primary sweeping cinnabar silk ribbon tail
  canvas.taperedBand(36.0, 11.8, midX, midY, 2.4, 2.0, _cinnabarDark);
  canvas.taperedBand(36.0, 11.3, midX, midY - 0.4, 1.7, 1.5, _cinnabar);
  canvas.taperedBand(midX, midY, tipX, tipY, 1.9, 0.9, _cinnabarDark);
  canvas.taperedBand(midX, midY - 0.4, tipX, tipY - 0.4, 1.3, 0.6, _cinnabarHi);

  // Secondary shorter fluttering tail
  final sTipX = 43.5 + sway * 0.95 + (walking ? 2.2 : 0.0);
  final sTipY = 26.2 + lift * 0.4;
  canvas.taperedBand(35.8, 12.6, midX - 1.5, midY + 4.2, 1.6, 1.3, _cinnabarDark);
  canvas.taperedBand(midX - 1.5, midY + 4.2, sTipX, sTipY, 1.2, 0.7, _cinnabar);
}

void _paintHeadAndFace(PixelCanvas canvas, {required double hairSway}) {
  // Neck with warm chin cast shadow
  canvas.fillRect(29, 29, 6, 7, _skinMid);
  canvas.fillRect(29, 29, 2, 7, _skinLight);
  canvas.fillRect(33, 29, 2, 7, _skinDark);
  canvas.fillPolygon(<(double, double)>[
    (28.5, 29),
    (35.5, 29),
    (35, 32),
    (29, 32),
  ], _skinDark);

  // Ears
  canvas.ellipse(23.7, 24.0, 1.4, 2.2, _skinDark);
  canvas.set(23, 23, _skinMid);
  canvas.ellipse(40.0, 23.8, 1.3, 2.0, _skinDark);

  // Slender heroic V-jawline face (clean handsome young swordsman)
  canvas.fillPolygon(<(double, double)>[
    (24.5, 17.5),
    (39.4, 17.5),
    (39.6, 24.2),
    (37.8, 27.9),
    (33.8, 30.2),
    (30.6, 30.2),
    (26.4, 27.7),
    (24.4, 24.0),
  ], _skinMid);

  // Warm upper-left light plane
  canvas.fillPolygon(<(double, double)>[
    (25.4, 18.2),
    (37.2, 18.2),
    (36.4, 25.8),
    (31.8, 29.0),
    (27.0, 26.5),
    (25.4, 23.2),
  ], _skinLight);

  // Soft forehead/cheek highlights
  canvas.fillRect(28, 19, 6, 2, _skinHi);
  canvas.fillRect(27, 25, 3, 1, _skinHi);

  // Crisp subtle nose shadow & calm mouth
  canvas.set(32, 24, _skinHi);
  canvas.set(32, 26, _skinDark);
  canvas.hline(31, 33, 28, _skinDark);

  // Clean calm sword-brows (kiem mi) — clear 1px skin gap above eyes
  canvas.hline(26, 29, 21, _hairDeep);
  canvas.set(25, 21, _hairMid);
  canvas.hline(35, 38, 21, _hairDeep);
  canvas.set(39, 21, _hairMid);

  // Clean expressive almond eyes (crisp 2px tall iris with glint, matches portrait)
  // Left eye
  canvas.hline(26, 29, 23, _hairDeep);
  canvas.fillRect(26, 24, 4, 2, _eyeWhite);
  canvas.fillRect(27, 24, 2, 2, _eyeIris);
  canvas.set(27, 24, _eyeWhite);
  canvas.set(28, 25, _ink);
  canvas.hline(26, 29, 26, _skinMid);
  // Right eye
  canvas.hline(34, 37, 23, _hairDeep);
  canvas.fillRect(34, 24, 4, 2, _eyeWhite);
  canvas.fillRect(35, 24, 2, 2, _eyeIris);
  canvas.set(35, 24, _eyeWhite);
  canvas.set(36, 25, _ink);
  canvas.hline(34, 37, 26, _skinMid);

  // Rounded voluminous Co Phong hair crown dome (smooth arch, zero flat box top)
  canvas.fillPolygon(<(double, double)>[
    (22.4, 21.6),
    (22.8, 16.4),
    (25.8, 13.0),
    (32.0, 12.0),
    (38.2, 13.0),
    (41.2, 16.4),
    (41.6, 21.6),
    (39.4, 19.2),
    (35.8, 18.0),
    (28.2, 18.0),
    (24.6, 19.2),
  ], _hairMid);

  canvas.fillPolygon(<(double, double)>[
    (24.6, 16.2),
    (27.5, 13.4),
    (36.2, 13.4),
    (38.8, 16.0),
    (33.0, 15.2),
    (27.5, 15.8),
  ], _hairHi);
  canvas.hline(28, 34, 13, _hairSheen);

  // Light refined forehead bangs that STAY ABOVE the brows (y <= 20)
  canvas.taperedBand(26.0, 17.5, 25.0, 20.4, 2.0, 0.8, _hairDark);
  canvas.taperedBand(32.0, 17.2, 32.0, 20.2, 1.8, 0.7, _hairDark);
  canvas.taperedBand(38.0, 17.5, 39.0, 20.4, 2.0, 0.8, _hairDark);

  // Sleek tapered side-locks framing cheeks gently (no heavy blocks)
  final sw = hairSway * 0.4;
  canvas.taperedBand(23.8, 18.5, 23.0 + sw, 32.2, 2.3, 0.8, _hairDeep);
  canvas.taperedBand(24.1, 18.8, 23.5 + sw, 27.5, 1.1, 0.6, _hairMid);
  canvas.taperedBand(40.2, 18.5, 41.0 + sw, 31.8, 2.3, 0.8, _hairDeep);
  canvas.taperedBand(39.9, 18.8, 40.5 + sw, 27.0, 1.1, 0.6, _hairMid);

  // High martial topknot bun (y 6..13)
  canvas.ellipse(32.0, 9.5, 4.9, 3.8, _hairDark);
  canvas.ellipse(31.5, 9.0, 3.6, 2.6, _hairMid);
  canvas.ellipse(30.6, 7.7, 1.9, 0.9, _hairHi);

  // Refined bronze-jade crown band (ngoc quan dong)
  canvas.fillPolygon(<(double, double)>[
    (27.0, 11.2),
    (37.0, 11.2),
    (36.6, 14.2),
    (27.4, 14.2),
  ], _bronzeMid);
  canvas.hline(27, 36, 11, _gold);
  canvas.hline(27, 36, 14, _bronzeDark);
  canvas.fillRect(31, 12, 2, 2, _jade);
  canvas.set(31, 12, _jadeHi);

  // Aristocratic bronze hairpin (shorter & cleaner than wide bar)
  canvas.hline(24, 40, 10, _bronzeDark);
  canvas.hline(25, 39, 9, _bronzeHi);
  canvas.fillRect(23, 8, 2, 3, _gold);
  canvas.set(23, 9, _cinnabar);
}

void _paintLegsAndBoots(
  PixelCanvas lower, {
  required int leftDx,
  required int leftDy,
  required int rightDx,
  required int rightDy,
}) {
  // Pelvis / upper trousers dark underlayer (always joins torso hem cleanly)
  lower.fillPolygon(<(double, double)>[
    (23, 55),
    (41, 55),
    (42, 64),
    (22, 64),
  ], _pantsDark);

  // Left leg (thigh -> knee -> wrapped shin)
  final ltx = 26.5 + leftDx * 0.3;
  final lkx = 25.0 + leftDx * 0.7;
  final lax = 24.5 + leftDx.toDouble();
  final lay = 79.0 + leftDy.toDouble();
  lower.taperedBand(ltx, 58, lkx, 71, 7.6, 6.2, _pantsMid);
  lower.taperedBand(ltx - 1.5, 58, lkx - 1.2, 71, 2.2, 1.8, _pantsHi);
  lower.taperedBand(lkx, 70, lax, lay, 6.0, 5.0, _pantsDark);
  lower.hline((lax - 2.5).round(), (lax + 2.5).round(), (lay - 2).round(), _bronzeDark);
  lower.hline((lax - 2.5).round(), (lax + 2.5).round(), (lay - 5).round(), _beltMid);

  // Right leg (thigh -> knee -> wrapped shin)
  final rtx = 37.5 + rightDx * 0.3;
  final rkx = 38.8 + rightDx * 0.7;
  final rax = 39.2 + rightDx.toDouble();
  final ray = 79.0 + rightDy.toDouble();
  lower.taperedBand(rtx, 58, rkx, 71, 7.6, 6.2, _pantsMid);
  lower.taperedBand(rtx + 1.4, 58, rkx + 1.1, 71, 2.0, 1.6, _pantsDark);
  lower.taperedBand(rkx, 70, rax, ray, 6.0, 5.0, _pantsDark);
  lower.hline((rax - 2.5).round(), (rax + 2.5).round(), (ray - 2).round(), _bronzeDark);
  lower.hline((rax - 2.5).round(), (rax + 2.5).round(), (ray - 5).round(), _beltMid);

  // Sculpted tall leather martial boots (soles anchored at y=90..91 on neutral frame)
  void drawBoot(double cx, double topY, {required bool isLeft}) {
    final dir = isLeft ? -1.0 : 1.0;
    final soleY = (topY + 12.0).clamp(86.0, 91.5);
    lower.fillPolygon(<(double, double)>[
      (cx - 3.2, topY),
      (cx + 3.2, topY),
      (cx + 3.4, soleY - 3.2),
      (cx + (isLeft ? 3.2 : 5.4), soleY - 1.2),
      (cx + (isLeft ? 3.0 : 5.2), soleY),
      (cx + (isLeft ? -5.0 : -2.8), soleY),
      (cx + (isLeft ? -4.8 : -3.0), soleY - 1.6),
      (cx - 3.2, soleY - 3.2),
    ], _bootMid);
    // Top bronze-leather cuff rim
    lower.hline((cx - 3).round(), (cx + 3).round(), topY.round(), _bootHi);
    lower.hline((cx - 3).round(), (cx + 3).round(), (topY + 1).round(), _bronzeDark);
    // Highlight down shin ridge
    lower.line((cx + dir * 0.8).round(), (topY + 2).round(), (cx + dir * 1.4).round(), (soleY - 2).round(), _bootHi);
    // Dark sole trim
    lower.hline((cx + (isLeft ? -5 : -3)).round(), (cx + (isLeft ? 3 : 5)).round(), (soleY - 0.5).round(), _bootDark);
  }

  drawBoot(lax, lay - 1, isLeft: true);
  drawBoot(rax, ray - 1, isLeft: false);
}

void _paintDefaultTunicTorso(PixelCanvas upper, PixelCanvas lower, {required double hemSway}) {
  // Flowing split outer robe hem (tucked cleanly at y<=72 so armor hems cover it 100%)
  lower.fillPolygon(<(double, double)>[
    (24.2, 55.0),
    (30.5, 55.5),
    (28.8 + hemSway * 0.65, 71.8),
    (20.6 + hemSway * 0.85, 70.0),
    (21.6 + hemSway * 0.45, 61.5),
  ], _tunicDark);
  lower.taperedBand(20.9 + hemSway * 0.85, 69.7, 28.6 + hemSway * 0.65, 71.5, 1.6, 1.5, _jadeDark);
  lower.line(23, 57, (22 + hemSway * 0.7).round(), 69, _tunicMid);
  lower.line(27, 57, (26 + hemSway * 0.65).round(), 70, _tunicDeep);

  lower.fillPolygon(<(double, double)>[
    (33.5, 55.5),
    (39.8, 55.0),
    (42.4 + hemSway * 0.45, 61.5),
    (43.4 + hemSway * 0.85, 70.0),
    (35.2 + hemSway * 0.65, 71.8),
  ], _tunicDark);
  lower.taperedBand(35.4 + hemSway * 0.65, 71.5, 43.1 + hemSway * 0.85, 69.7, 1.5, 1.6, _jadeDark);
  lower.line(40, 57, (42 + hemSway * 0.7).round(), 69, _tunicDeep);
  lower.line(36, 57, (37 + hemSway * 0.65).round(), 70, _tunicMid);

  // Subtle parchment inner skirt peeking inside front slit
  lower.fillPolygon(<(double, double)>[
    (30.5, 56),
    (33.5, 56),
    (34.5 + hemSway * 0.6, 68),
    (29.5 + hemSway * 0.6, 68),
  ], _parchmentShade);

  // Hanging jade-tipped waist cord
  lower.taperedBand(34.5, 55.5, 36.5 + hemSway * 0.8, 67.5, 1.6, 1.2, _jadeDark);
  lower.fillRect((36 + hemSway * 0.8).round(), 66, 2, 3, _jade);
  lower.set((36 + hemSway * 0.8).round(), 66, _jadeHi);

  // Tapered Co Phong upper torso with sloped shoulders (NO boxy corners!)
  upper.fillPolygon(<(double, double)>[
    (27.5, 33.2),
    (36.5, 33.2),
    (43.5, 36.6),
    (40.5, 43.0),
    (38.8, 52.0),
    (25.2, 52.0),
    (23.5, 43.0),
    (20.5, 36.6),
  ], _tunicMid);

  // Cel-shading volume folds on torso
  upper.fillPolygon(<(double, double)>[
    (33.5, 35.0),
    (43.0, 36.8),
    (40.0, 44.0),
    (38.5, 51.8),
    (32.0, 51.8),
  ], _tunicDark);
  upper.fillPolygon(<(double, double)>[
    (23.8, 36.5),
    (28.0, 34.5),
    (29.5, 46.0),
    (25.5, 51.0),
    (24.0, 43.0),
  ], _tunicHi);

  // Crisp crossed-collar giao linh (right-over-left)
  // Parchment inner collar (trung y)
  upper.taperedBand(27.5, 33.0, 32.2, 41.5, 2.2, 1.6, _parchment);
  upper.taperedBand(36.5, 33.0, 32.0, 41.5, 2.2, 1.6, _parchmentShade);
  // Muted jade outer trim lapels
  upper.taperedBand(25.8, 33.6, 33.5, 46.5, 2.3, 1.9, _jade);
  upper.taperedBand(25.5, 33.6, 32.8, 45.8, 1.0, 0.8, _jadeHi);
  upper.taperedBand(38.2, 33.6, 32.2, 43.2, 2.1, 1.7, _jadeDark);
  // Open V-neck skin notch
  upper.fillPolygon(<(double, double)>[
    (29.5, 32.5),
    (34.5, 32.5),
    (32.2, 38.2),
  ], _skinMid);
  upper.line(29, 33, 32, 38, _skinDark);

  // Broad leather/cloth martial sash + carved bronze clasp (y 51..56)
  upper.fillPolygon(<(double, double)>[
    (24.4, 51.2),
    (39.6, 51.2),
    (40.4, 56.0),
    (23.6, 56.0),
  ], _beltMid);
  upper.hline(25, 39, 51, _beltHi);
  upper.hline(24, 40, 55, _beltDark);
  // Bronze sash clasp
  upper.fillRect(29, 51, 6, 5, _bronzeDark);
  upper.fillRect(30, 52, 4, 3, _bronzeMid);
  upper.hline(30, 33, 52, _gold);
  upper.set(31, 53, _jade);
  upper.set(32, 53, _jadeHi);
}

void _paintDefaultArms(PixelCanvas upper, {int leftHandDy = 0, int rightHandDy = 0}) {
  // Viewer-left arm (weapon arm) — distinct air gap from waist! Hand centered at (18, 56)
  upper.taperedBand(21.2, 36.8, 17.5, 45.8 + leftHandDy * 0.5, 6.2, 5.2, _tunicMid);
  upper.taperedBand(19.8, 36.8, 16.2, 45.8 + leftHandDy * 0.5, 2.2, 1.8, _tunicHi);
  upper.taperedBand(17.5, 45.5 + leftHandDy * 0.5, 18.0, 54.0 + leftHandDy, 5.0, 4.0, _beltMid);
  upper.hline(15, 19, (46 + leftHandDy * 0.5).round(), _jadeDark);
  upper.hline(16, 20, (52 + leftHandDy).round(), _bronzeMid);
  // Weapon hand
  upper.ellipse(18.0, 55.8 + leftHandDy, 2.3, 2.3, _skinMid);
  upper.set(17, 55 + leftHandDy, _skinLight);
  upper.set(19, 57 + leftHandDy, _skinDark);

  // Viewer-right arm — poised relaxed hand centered at (45, 55)
  upper.taperedBand(42.8, 36.8, 46.5, 45.6 + rightHandDy * 0.5, 6.2, 5.2, _tunicDark);
  upper.taperedBand(44.2, 36.8, 47.6, 45.6 + rightHandDy * 0.5, 2.0, 1.6, _tunicMid);
  upper.taperedBand(46.5, 45.2 + rightHandDy * 0.5, 45.2, 53.2 + rightHandDy, 5.0, 4.0, _beltDark);
  upper.hline(44, 48, (46 + rightHandDy * 0.5).round(), _jadeDark);
  upper.hline(43, 47, (51 + rightHandDy).round(), _bronzeDark);
  // Relaxed hand
  upper.ellipse(45.2, 55.0 + rightHandDy, 2.2, 2.2, _skinMid);
  upper.set(45, 54 + rightHandDy, _skinLight);
  upper.set(46, 56 + rightHandDy, _skinDark);
}

// ---------------------------------------------------------------------------
// Body Idle Sprite (64x96, 4 frames — zero baked shadow)
// ---------------------------------------------------------------------------

PixelCanvas _buildBodyIdleFrame(int frameIndex) {
  final f = frameIndex % 4;
  final isInhale = f == 1 || f == 2;
  final isPeak = f == 2;
  final sway = switch (f) {
    1 => 1.5,
    2 => 2.8,
    3 => 1.2,
    _ => 0.0,
  };
  final hemSway = switch (f) {
    1 => 1.0,
    2 => 1.8,
    3 => 0.7,
    _ => 0.0,
  };

  final lower = PixelCanvas(_heroW, _heroH);
  final upper = PixelCanvas(_heroW, _heroH);

  _paintRearHair(upper, sway: sway);
  _paintRibbon(upper, sway: sway, walking: false);
  _paintLegsAndBoots(lower, leftDx: 0, leftDy: 0, rightDx: 0, rightDy: 0);
  _paintDefaultTunicTorso(upper, lower, hemSway: hemSway);
  _paintDefaultArms(upper);
  if (isPeak) {
    upper.set(27, 39, _tunicHi);
    upper.set(26, 40, _tunicHi);
  }
  _paintHeadAndFace(upper, hairSway: sway);

  final figure = PixelCanvas(_heroW, _heroH);
  figure.blit(lower);
  if (isInhale) {
    // Bridge waist seam when upper torso lifts -2px
    figure.fillRect(25, 54, 14, 3, _beltDark);
    figure.blit(upper, dy: _inhaleLift);
  } else {
    figure.blit(upper);
  }
  figure.addSelectiveOutline(_ink);
  return figure;
}

// ---------------------------------------------------------------------------
// Body Walk Sprite (64x96, 4 frames — seamless dynamic stride loop, zero baked shadow)
// Frame 0: left forward, right back
// Frame 1: passing pose, lifted -2px (matches armor/weapon f1)
// Frame 2: right forward, left back
// Frame 3: passing pose, lifted -2px (matches armor/weapon f1)
// ---------------------------------------------------------------------------

PixelCanvas _buildBodyWalkFrame(int frameIndex) {
  final f = frameIndex % 4;
  final isLift = f == 1 || f == 3;
  final isLeftForward = f == 0;
  final isRightForward = f == 2;

  final leftDx = isLeftForward ? -3 : (isRightForward ? 3 : -1);
  final rightDx = isRightForward ? 3 : (isLeftForward ? -3 : 1);
  final leftDy = isLeftForward ? -3 : (isRightForward ? 1 : 0);
  final rightDy = isRightForward ? -3 : (isLeftForward ? 1 : 0);

  final sway = switch (f) {
    0 => 2.2,
    1 => 3.4,
    2 => 2.0,
    _ => 3.6,
  };
  final hemSway = isLeftForward ? 2.6 : (isRightForward ? -2.2 : 1.0);
  final leftArmDy = isLeftForward ? 1 : (isRightForward ? -1 : 0);
  final rightArmDy = isRightForward ? 1 : (isLeftForward ? -1 : 0);

  final lower = PixelCanvas(_heroW, _heroH);
  final upper = PixelCanvas(_heroW, _heroH);

  _paintRearHair(upper, sway: sway);
  _paintRibbon(upper, sway: sway, walking: true);
  _paintLegsAndBoots(
    lower,
    leftDx: leftDx,
    leftDy: leftDy,
    rightDx: rightDx,
    rightDy: rightDy,
  );
  _paintDefaultTunicTorso(upper, lower, hemSway: hemSway);
  _paintDefaultArms(upper, leftHandDy: leftArmDy, rightHandDy: rightArmDy);
  _paintHeadAndFace(upper, hairSway: sway);

  final figure = PixelCanvas(_heroW, _heroH);
  figure.blit(lower);
  if (isLift) {
    figure.fillRect(25, 54, 14, 3, _beltDark);
    figure.blit(upper, dy: _inhaleLift);
  } else {
    figure.blit(upper);
  }
  figure.addSelectiveOutline(_ink);
  return figure;
}

// ---------------------------------------------------------------------------
// Armor Overlay Sprite (64x96, f0 neutral + f1 inhale/lift)
// Strictly stays at y >= 32 (neck/head/hair remain cleanly visible underneath).
// ---------------------------------------------------------------------------

void _paintArmorSleeves(
  PixelCanvas c, {
  required Rgba mainLeft,
  required Rgba hiLeft,
  required Rgba mainRight,
  required Rgba darkRight,
  required Rgba cuffColor,
  required Rgba cuffTrim,
  double widthBoost = 0.0,
}) {
  // Viewer-left arm sleeve + bracer reaching grip hand (18, 56)
  c.taperedBand(21.2, 36.8, 17.5, 45.8, 6.4 + widthBoost, 5.4 + widthBoost * 0.6, mainLeft);
  c.taperedBand(19.6, 36.8, 16.0, 45.8, 2.2, 1.8, hiLeft);
  c.taperedBand(17.5, 45.5, 18.0, 53.8, 5.2 + widthBoost * 0.4, 4.2, cuffColor);
  c.hline(15, 20, 46, cuffTrim);
  c.hline(16, 20, 52, cuffTrim);

  // Viewer-right arm sleeve + bracer reaching relaxed hand (45, 55)
  c.taperedBand(42.8, 36.8, 46.5, 45.6, 6.4 + widthBoost, 5.4 + widthBoost * 0.6, mainRight);
  c.taperedBand(44.4, 36.8, 47.8, 45.6, 2.0, 1.6, darkRight);
  c.taperedBand(46.5, 45.2, 45.2, 53.0, 5.2 + widthBoost * 0.4, 4.2, cuffColor);
  c.hline(44, 49, 46, cuffTrim);
  c.hline(43, 47, 51, cuffTrim);
}

void _clearNeckVNotch(PixelCanvas c) {
  c.clearPolygon(<(double, double)>[
    (29.8, 31.0),
    (34.2, 31.0),
    (32.0, 36.8),
  ]);
}

PixelCanvas _buildArmorFrame(ArmorSpec spec, {required bool inhale}) {
  final c = PixelCanvas(_heroW, _heroH);

  switch (spec.style) {
    case ArmorStyle.cloth:
      // Flowing linen/cloth crossed-collar martial tunic + sturdy sash
      c.fillPolygon(<(double, double)>[
        (24.0, 55.0),
        (30.8, 55.5),
        (28.5, 73.5),
        (18.5, 71.5),
        (21.2, 61.0),
      ], spec.mid);
      c.taperedBand(18.8, 71.2, 28.2, 73.2, 1.8, 1.6, spec.dark);
      c.fillPolygon(<(double, double)>[
        (33.2, 55.5),
        (40.0, 55.0),
        (42.8, 61.0),
        (45.5, 71.5),
        (35.5, 73.5),
      ], spec.dark);
      c.taperedBand(35.8, 73.2, 45.2, 71.2, 1.6, 1.8, spec.trimDark);

      c.fillPolygon(<(double, double)>[
        (27.5, 33.2),
        (36.5, 33.2),
        (43.5, 36.6),
        (40.6, 43.0),
        (38.9, 52.0),
        (25.1, 52.0),
        (23.4, 43.0),
        (20.5, 36.6),
      ], spec.mid);
      c.fillPolygon(<(double, double)>[
        (33.5, 35.0),
        (43.2, 36.8),
        (40.2, 44.0),
        (38.6, 51.8),
        (32.0, 51.8),
      ], spec.dark);
      c.fillPolygon(<(double, double)>[
        (23.8, 36.6),
        (28.0, 34.6),
        (29.2, 46.5),
        (25.4, 51.2),
        (23.8, 43.0),
      ], spec.hi);

      // Crossed lapels
      c.taperedBand(26.2, 33.5, 33.8, 46.8, 2.4, 1.9, spec.trimHi);
      c.taperedBand(37.8, 33.5, 32.0, 43.0, 2.2, 1.8, spec.trimMid);
      _clearNeckVNotch(c);

      _paintArmorSleeves(
        c,
        mainLeft: spec.mid,
        hiLeft: spec.hi,
        mainRight: spec.dark,
        darkRight: spec.mid,
        cuffColor: spec.trimMid,
        cuffTrim: spec.trimDark,
      );

      // Sash & buckle
      c.fillPolygon(<(double, double)>[
        (24.2, 51.2),
        (39.8, 51.2),
        (40.5, 56.0),
        (23.5, 56.0),
      ], spec.trimMid);
      c.hline(25, 39, 51, spec.trimHi);
      c.hline(24, 40, 55, spec.trimDark);
      c.fillRect(29, 51, 6, 5, spec.accent);
      c.hline(30, 33, 52, spec.trimHi);

    case ArmorStyle.stealth:
      // Sleek fitted night-walker martial vest + high collar scarf + shin wraps
      c.fillPolygon(<(double, double)>[
        (23.8, 55.0),
        (30.4, 55.5),
        (28.6, 70.0),
        (20.0, 67.5),
      ], spec.mid);
      c.fillPolygon(<(double, double)>[
        (33.6, 55.5),
        (40.2, 55.0),
        (44.0, 67.5),
        (35.4, 70.0),
      ], spec.dark);
      c.taperedBand(20.2, 67.5, 28.4, 69.8, 1.6, 1.5, spec.trimHi);
      c.taperedBand(35.6, 69.8, 43.8, 67.5, 1.5, 1.6, spec.trimMid);

      c.fillPolygon(<(double, double)>[
        (27.0, 33.0),
        (37.0, 33.0),
        (43.2, 36.8),
        (40.4, 43.2),
        (38.6, 52.0),
        (25.4, 52.0),
        (23.6, 43.2),
        (20.8, 36.8),
      ], spec.mid);
      c.fillPolygon(<(double, double)>[
        (32.5, 34.5),
        (42.8, 37.0),
        (40.0, 44.0),
        (38.4, 51.8),
        (31.8, 51.8),
      ], spec.dark);
      // High collar scarf
      c.fillPolygon(<(double, double)>[
        (26.2, 32.2),
        (37.8, 32.2),
        (38.5, 36.0),
        (25.5, 36.0),
      ], spec.trimDark);
      c.hline(27, 37, 32, spec.trimHi);
      // Diagonal chest leather strap
      c.taperedBand(25.2, 35.5, 38.6, 51.2, 2.2, 2.2, spec.accent);
      c.taperedBand(26.2, 35.0, 39.2, 50.2, 1.0, 1.0, spec.trimHi);

      _paintArmorSleeves(
        c,
        mainLeft: spec.dark,
        hiLeft: spec.hi,
        mainRight: spec.dark,
        darkRight: spec.mid,
        cuffColor: spec.trimDark,
        cuffTrim: spec.trimHi,
        widthBoost: -0.4,
      );

      // Utility belt
      c.fillPolygon(<(double, double)>[
        (24.2, 51.2),
        (39.8, 51.2),
        (40.2, 55.6),
        (23.8, 55.6),
      ], spec.trimDark);
      c.fillRect(29, 51, 6, 4, spec.accent);
      c.hline(29, 34, 51, spec.trimHi);
      // Fitted leg wraps
      c.hline(22, 28, 76, spec.trimMid);
      c.hline(36, 42, 76, spec.trimMid);

    case ArmorStyle.beastHide:
      // Rugged hunter/martial hide vest with jagged fur shoulder mantle
      c.fillPolygon(<(double, double)>[
        (23.0, 55.0),
        (41.0, 55.0),
        (44.2, 71.0),
        (35.0, 72.0),
        (32.0, 62.5),
        (29.0, 72.0),
        (19.8, 71.0),
      ], spec.mid);
      c.taperedBand(20.0, 70.8, 29.0, 71.8, 2.4, 2.0, spec.trimMid);
      c.taperedBand(35.0, 71.8, 44.0, 70.8, 2.0, 2.4, spec.trimMid);

      c.fillPolygon(<(double, double)>[
        (27.0, 33.2),
        (37.0, 33.2),
        (43.8, 37.0),
        (40.8, 43.2),
        (39.0, 52.0),
        (25.0, 52.0),
        (23.2, 43.2),
        (20.2, 37.0),
      ], spec.mid);
      c.fillPolygon(<(double, double)>[
        (24.0, 36.8),
        (31.5, 35.0),
        (30.5, 50.5),
        (25.4, 51.0),
      ], spec.hi);
      c.fillPolygon(<(double, double)>[
        (33.0, 35.0),
        (42.5, 37.0),
        (38.8, 51.5),
        (32.5, 51.5),
      ], spec.dark);
      // Cross-lapel hide straps
      c.taperedBand(25.6, 35.2, 37.2, 50.2, 2.2, 1.9, spec.accent);
      c.taperedBand(38.0, 35.2, 27.6, 48.0, 1.8, 1.5, spec.trimDark);

      _paintArmorSleeves(
        c,
        mainLeft: spec.dark,
        hiLeft: spec.mid,
        mainRight: spec.dark,
        darkRight: spec.dark,
        cuffColor: spec.trimMid,
        cuffTrim: spec.trimHi,
        widthBoost: 0.4,
      );

      // Thick jagged fur shoulder mantle
      c.fillPolygon(<(double, double)>[
        (17.5, 36.2),
        (24.5, 32.8),
        (39.5, 32.8),
        (46.5, 36.2),
        (45.5, 41.2),
        (41.5, 39.2),
        (37.5, 41.5),
        (32.0, 38.8),
        (26.5, 41.5),
        (22.5, 39.2),
        (18.5, 41.2),
      ], spec.trimMid);
      c.fillPolygon(<(double, double)>[
        (19.0, 36.0),
        (25.0, 33.2),
        (39.0, 33.2),
        (44.8, 36.0),
        (32.0, 37.0),
      ], spec.trimHi);
      if (spec.hasFur) {
        c.line(22, 37, 25, 40, spec.trimHi);
        c.line(31, 35, 32, 38, spec.trimHi);
        c.line(39, 36, 42, 40, spec.trimDark);
      }
      _clearNeckVNotch(c);

      // Heavy hide belt + buckle
      c.fillPolygon(<(double, double)>[
        (24.0, 51.0),
        (40.0, 51.0),
        (40.8, 56.0),
        (23.2, 56.0),
      ], spec.trimDark);
      c.fillRect(29, 51, 6, 5, spec.accent);
      c.hline(30, 33, 52, spec.trimHi);
      // Hide boot cuffs
      c.hline(21, 28, 78, spec.trimHi);
      c.hline(36, 43, 78, spec.trimHi);

    case ArmorStyle.martialRobe:
      // Sweeping grand martial robe (dai vo bao) with wide draped sleeves & long split tails
      c.fillPolygon(<(double, double)>[
        (23.2, 55.0),
        (30.8, 55.5),
        (29.2, 79.5),
        (16.0, 77.5),
        (20.0, 62.0),
      ], spec.mid);
      c.taperedBand(16.3, 77.2, 29.0, 79.2, 2.2, 2.0, spec.accent);
      c.taperedBand(17.4, 75.0, 28.6, 76.8, 1.2, 1.2, spec.trimHi);

      c.fillPolygon(<(double, double)>[
        (33.2, 55.5),
        (40.8, 55.0),
        (44.0, 62.0),
        (48.0, 77.5),
        (34.8, 79.5),
      ], spec.dark);
      c.taperedBand(35.0, 79.2, 47.7, 77.2, 2.0, 2.2, spec.accent);
      c.taperedBand(35.4, 76.8, 46.6, 75.0, 1.2, 1.2, spec.trimHi);

      // Center ornate hanging silk tabard
      c.fillPolygon(<(double, double)>[
        (30.0, 56.0),
        (34.0, 56.0),
        (34.8, 76.0),
        (32.0, 78.5),
        (29.2, 76.0),
      ], spec.trimDark);
      c.vline(32, 57, 76, spec.accent);
      if (spec.hasGoldTrim) {
        c.hline(29, 34, 75, _gold);
      }

      // Upper grand coat torso
      c.fillPolygon(<(double, double)>[
        (27.0, 33.0),
        (37.0, 33.0),
        (44.5, 36.8),
        (41.2, 43.5),
        (39.2, 52.0),
        (24.8, 52.0),
        (22.8, 43.5),
        (19.5, 36.8),
      ], spec.mid);
      c.fillPolygon(<(double, double)>[
        (33.0, 34.5),
        (44.0, 37.0),
        (40.8, 44.0),
        (39.0, 51.8),
        (32.0, 51.8),
      ], spec.dark);
      c.fillPolygon(<(double, double)>[
        (22.5, 37.0),
        (28.0, 34.2),
        (29.0, 47.0),
        (25.2, 51.0),
      ], spec.hi);

      // Layered ornate crossed lapels
      c.taperedBand(26.0, 33.2, 34.2, 48.0, 2.8, 2.1, spec.trimHi);
      c.taperedBand(26.8, 33.4, 33.4, 46.8, 1.3, 1.1, spec.accent);
      c.taperedBand(38.0, 33.2, 32.0, 43.6, 2.6, 2.0, spec.trimMid);
      c.taperedBand(37.2, 33.4, 32.4, 42.8, 1.2, 1.0, spec.accent);
      _clearNeckVNotch(c);

      // Flowing draped sleeves + embroidered wrist guards
      _paintArmorSleeves(
        c,
        mainLeft: spec.mid,
        hiLeft: spec.hi,
        mainRight: spec.dark,
        darkRight: spec.mid,
        cuffColor: spec.trimDark,
        cuffTrim: spec.accent,
        widthBoost: 1.5,
      );

      // Broad ornate waist sash
      c.fillPolygon(<(double, double)>[
        (23.8, 50.6),
        (40.2, 50.6),
        (41.0, 56.2),
        (23.0, 56.2),
      ], spec.trimMid);
      c.hline(24, 40, 51, spec.hasGoldTrim ? _gold : spec.trimHi);
      c.hline(23, 41, 55, spec.trimDark);
      c.fillRect(28, 50, 8, 6, spec.accent);
      c.fillRect(30, 52, 4, 2, spec.hasGoldTrim ? _gold : spec.trimHi);

    case ArmorStyle.metalPlate:
      // Sculpted steel/bronze pauldrons, layered cuirass, heart-mirror & lamellar tassets
      // Tassets (thigh armor plates covering down to y=74 so base tunic never peeks out)
      c.fillPolygon(<(double, double)>[
        (22.6, 55.2),
        (30.8, 55.2),
        (29.8, 74.5),
        (19.0, 72.5),
        (20.8, 60.5),
      ], spec.mid);
      c.hline(21, 30, 60, spec.dark);
      c.hline(20, 30, 64, spec.dark);
      c.hline(20, 30, 68, spec.dark);
      c.hline(19, 30, 71, spec.dark);
      c.taperedBand(19.2, 72.5, 29.6, 74.4, 2.0, 1.8, spec.hasGoldTrim ? _gold : spec.trimHi);

      c.fillPolygon(<(double, double)>[
        (33.2, 55.2),
        (41.4, 55.2),
        (43.2, 60.5),
        (45.0, 72.5),
        (34.2, 74.5),
      ], spec.dark);
      c.hline(34, 43, 60, _inkSoft);
      c.hline(34, 44, 64, _inkSoft);
      c.hline(34, 44, 68, _inkSoft);
      c.hline(34, 45, 71, _inkSoft);
      c.taperedBand(34.4, 74.4, 44.8, 72.5, 1.8, 2.0, spec.hasGoldTrim ? _bronzeHi : spec.trimMid);

      // Center waist armor plate
      c.fillRect(30, 55, 4, 16, spec.trimDark);
      c.fillRect(31, 61, 2, 3, spec.accent);

      // Metal greaves shine over shins
      c.fillRect(22, 75, 5, 7, spec.mid);
      c.vline(23, 75, 81, spec.hi);
      c.fillRect(37, 75, 5, 7, spec.dark);
      c.vline(40, 75, 81, spec.mid);

      // Sculpted cuirass with smoother chest bevel (avoids flat 50/50 split)
      c.fillPolygon(<(double, double)>[
        (26.5, 33.2),
        (37.5, 33.2),
        (44.0, 36.8),
        (41.0, 44.0),
        (39.0, 52.0),
        (25.0, 52.0),
        (23.0, 44.0),
        (20.0, 36.8),
      ], spec.mid);
      c.fillPolygon(<(double, double)>[
        (24.5, 36.8),
        (31.8, 35.2),
        (30.6, 48.0),
        (25.5, 48.5),
      ], spec.hi);
      c.fillPolygon(<(double, double)>[
        (35.8, 36.5),
        (43.2, 37.0),
        (39.0, 51.5),
        (34.5, 51.5),
      ], spec.dark);
      // Gorget collar
      c.fillPolygon(<(double, double)>[
        (26.8, 32.2),
        (37.2, 32.2),
        (37.8, 35.6),
        (26.2, 35.6),
      ], spec.trimMid);
      c.hline(27, 37, 32, spec.hasGoldTrim ? _gold : spec.trimHi);
      _clearNeckVNotch(c);

      // Heart-mirror chest plate (ho tam kinh)
      if (spec.hasMirror) {
        c.ellipse(32.0, 42.2, 4.4, 4.4, spec.trimMid);
        c.ellipse(32.0, 42.2, 3.0, 3.0, spec.accent);
        c.set(31, 41, _parchment);
      } else {
        c.vline(32, 36, 51, spec.dark);
        c.hline(24, 40, 43, spec.dark);
      }

      // Armored arms + vambraces
      _paintArmorSleeves(
        c,
        mainLeft: spec.dark,
        hiLeft: spec.mid,
        mainRight: spec.dark,
        darkRight: spec.dark,
        cuffColor: spec.mid,
        cuffTrim: spec.trimHi,
        widthBoost: 0.6,
      );

      // Layered curved pauldrons (shoulder guards)
      c.fillPolygon(<(double, double)>[
        (16.0, 38.2),
        (20.5, 33.8),
        (26.8, 33.5),
        (25.2, 41.2),
        (17.8, 43.0),
      ], spec.mid);
      c.line(17, 38, 25, 35, spec.hi);
      c.line(18, 42, 25, 40, spec.hasGoldTrim ? _gold : spec.trimMid);

      c.fillPolygon(<(double, double)>[
        (37.2, 33.5),
        (43.5, 33.8),
        (48.0, 38.2),
        (46.2, 43.0),
        (38.8, 41.2),
      ], spec.dark);
      c.line(39, 35, 47, 38, spec.mid);
      c.line(39, 40, 46, 42, spec.hasGoldTrim ? _bronzeHi : spec.trimDark);

      if (spec.hasShoulderSpikes) {
        c.fillPolygon(<(double, double)>[
          (16.8, 37.2),
          (12.8, 32.6),
          (19.2, 34.4),
        ], spec.trimHi);
        c.fillPolygon(<(double, double)>[
          (47.2, 37.2),
          (51.2, 32.6),
          (44.8, 34.4),
        ], spec.trimHi);
      }

      // Heavy armored belt
      c.fillPolygon(<(double, double)>[
        (24.0, 51.0),
        (40.0, 51.0),
        (40.8, 56.0),
        (23.2, 56.0),
      ], spec.trimDark);
      c.fillRect(28, 50, 8, 6, spec.hasGoldTrim ? _gold : spec.trimHi);
      c.fillRect(30, 52, 4, 2, spec.accent);
  }

  final out = inhale ? c.shiftUpperBodyUp(_upperSplitY, _inhaleLift) : c;
  out.addSelectiveOutline(_ink);
  return out;
}

// ---------------------------------------------------------------------------
// Weapon Overlay Sprite (64x96, f0 neutral + f1 inhale/lift)
// Primary grip anchored cleanly at hero weapon hand (18, 56).
// Dual dagger secondary grip at (45, 55).
// ---------------------------------------------------------------------------

PixelCanvas _buildWeaponFrame(WeaponSpec spec, {required bool inhale}) {
  final c = PixelCanvas(_heroW, _heroH);

  switch (spec.style) {
    case WeaponStyle.shortDao:
      // Sweeping short curved hunting/river blade rising behind left shoulder
      c.taperedBand(19.5, 61.5, 17.0, 51.8, 2.6, 2.4, spec.hiltMid);
      c.ellipse(19.8, 62.0, 2.0, 1.8, spec.hiltHi);
      c.taperedBand(13.0, 51.5, 20.5, 51.5, 3.0, 2.6, spec.hiltDark);
      c.line(13, 50, 20, 50, spec.hiltHi);
      // Curved blade
      c.fillPolygon(<(double, double)>[
        (16.8, 50.2),
        (14.0, 40.0),
        (10.0, 29.5),
        (12.2, 31.8),
        (17.8, 41.2),
        (19.5, 50.2),
      ], spec.bladeMid);
      c.line(16, 49, 10, 30, spec.bladeHi);
      c.line(19, 49, 14, 34, spec.bladeDark);

    case WeaponStyle.dualDagger:
      void drawDagger(double hx, double hy, double dir) {
        c.taperedBand(hx, hy - 2.0, hx + dir * 2.0, hy + 3.0, 2.2, 2.0, spec.hiltMid);
        c.ellipse(hx - dir * 0.5, hy - 2.5, 1.6, 1.6, spec.hiltHi);
        c.taperedBand(hx - 2.5, hy + 2.8, hx + 4.5, hy + 2.8, 2.0, 2.0, spec.hiltDark);
        c.fillPolygon(<(double, double)>[
          (hx + dir * 0.5, hy + 3.8),
          (hx + dir * 3.8, hy + 3.8),
          (hx + dir * 10.5, hy + 20.0),
          (hx + dir * 4.5, hy + 14.5),
        ], spec.bladeMid);
        c.line(
          (hx + dir * 3.5).round(),
          (hy + 4).round(),
          (hx + dir * 10.0).round(),
          (hy + 19).round(),
          spec.bladeHi,
        );
      }
      drawDagger(18.0, 56.0, -1.0);
      drawDagger(45.2, 55.0, 1.0);

    case WeaponStyle.ironStaff:
      // Long martial iron staff rising gracefully diagonally behind left arm
      c.taperedBand(15.5, 88.0, 11.0, 10.0, 3.6, 3.4, spec.bladeDark);
      c.taperedBand(16.2, 88.0, 11.7, 10.0, 1.6, 1.6, spec.bladeMid);
      // Metal reinforcement bands
      for (final t in const <double>[0.06, 0.25, 0.45, 0.65, 0.85, 0.96]) {
        final bx = 15.5 + (11.0 - 15.5) * t;
        final by = 88.0 + (10.0 - 88.0) * t;
        c.taperedBand(bx - 2.2, by, bx + 2.2, by, 2.4, 2.4, spec.hiltHi);
      }
      // Leather grip wrapped around hand height
      c.taperedBand(14.5, 62.0, 13.8, 50.0, 4.0, 4.0, spec.hiltDark);
      c.hline(12, 16, 54, spec.hiltMid);
      c.hline(12, 16, 58, spec.hiltMid);

    case WeaponStyle.sword:
      // Classic straight Xianxia martial jian angled gracefully up-left from hand (18, 56)
      final wExtra = spec.broader ? 1.2 : 0.0;
      const tipX = 6.5;
      const tipY = 8.0;
      const guardX = 16.5;
      const guardY = 49.0;

      // Pommel + hilt + flowing tassel
      c.taperedBand(19.0, 62.5, guardX, guardY, 2.6, 2.4, spec.hiltMid);
      c.ellipse(19.3, 63.2, 2.1, 1.9, spec.hiltHi);
      if (spec.tassel != null) {
        c.taperedBand(19.5, 64.0, 16.0, 74.0, 1.8, 1.1, spec.tassel!);
        c.taperedBand(16.0, 74.0, 14.5, 79.0, 1.2, 0.7, spec.tassel!);
      }
      // Sculpted bronze/jade crossguard
      c.taperedBand(11.0, 50.2, 21.8, 47.6, 2.8, 2.8, spec.hiltDark);
      c.taperedBand(11.6, 49.6, 21.2, 47.2, 1.4, 1.4, spec.hiltHi);

      // Straight double-edged blade with crisp central fuller
      c.taperedBand(guardX, guardY - 0.5, tipX + 1.0, tipY + 5.0, 4.4 + wExtra, 3.2 + wExtra * 0.5, spec.bladeMid);
      // Tapered sharp needle point
      c.fillPolygon(<(double, double)>[
        (tipX - 0.8, tipY + 5.5),
        (tipX + 2.8, tipY + 4.5),
        (tipX, tipY),
      ], spec.bladeHi);
      // Bright edge highlight + dark side + fuller
      c.line((guardX - 1.8).round(), (guardY - 1).round(), tipX.round(), tipY.round(), spec.bladeHi);
      c.line((guardX + 1.5).round(), (guardY - 1).round(), (tipX + 2).round(), (tipY + 5).round(), spec.bladeDark);
      c.line(guardX.round(), (guardY - 2).round(), (tipX + 1).round(), (tipY + 8).round(), spec.bladeDark);

    case WeaponStyle.heavyDao:
      // Sweeping broad saber rising cleanly past left shoulder
      c.taperedBand(19.8, 63.0, 16.2, 49.0, 3.2, 2.8, spec.hiltMid);
      c.ellipse(20.2, 64.0, 2.3, 2.0, spec.hiltHi);
      if (spec.tassel != null) {
        c.taperedBand(20.6, 65.0, 22.8, 75.5, 2.0, 1.1, spec.tassel!);
      }
      // Heavy guard
      c.taperedBand(10.8, 50.2, 21.4, 47.4, 3.6, 3.4, spec.hiltDark);
      c.taperedBand(11.4, 49.4, 20.8, 46.8, 1.6, 1.6, spec.hiltHi);
      // Bold curved saber blade
      c.fillPolygon(<(double, double)>[
        (14.5, 48.2),
        (10.6, 35.0),
        (6.8, 22.0),
        (5.5, 11.5),
        (10.8, 14.5),
        (15.6, 26.5),
        (18.5, 39.5),
        (18.6, 47.5),
      ], spec.bladeMid);
      c.fillPolygon(<(double, double)>[
        (14.5, 48.0),
        (10.6, 35.0),
        (6.8, 22.0),
        (5.5, 11.5),
        (7.8, 13.8),
        (12.2, 34.5),
        (16.2, 47.8),
      ], spec.bladeHi);
      c.line(18, 47, 15, 27, spec.bladeDark);
      c.line(15, 27, 10, 14, spec.bladeDark);

    case WeaponStyle.halberd:
      // Tall heroic martial halberd (trong kich)
      c.taperedBand(18.2, 89.0, 11.2, 16.0, 3.4, 3.2, spec.hiltDark);
      c.taperedBand(18.8, 89.0, 11.8, 16.0, 1.4, 1.4, spec.hiltMid);
      // End cap spike
      c.fillPolygon(<(double, double)>[
        (16.8, 87.0),
        (20.0, 87.0),
        (18.6, 92.0),
      ], spec.hiltHi);
      // Spear socket + tassel
      c.taperedBand(9.0, 26.0, 15.0, 25.4, 4.0, 4.0, spec.hiltHi);
      if (spec.tassel != null) {
        c.taperedBand(10.5, 27.0, 6.2, 38.0, 2.6, 1.3, spec.tassel!);
        c.taperedBand(11.2, 27.0, 8.8, 36.5, 1.8, 1.0, _cinnabarHi);
      }
      // Tall tapered spear tip
      c.fillPolygon(<(double, double)>[
        (10.0, 25.5),
        (13.6, 25.0),
        (9.2, 4.0),
      ], spec.bladeHi);
      c.line(13, 25, 10, 8, spec.bladeMid);
      // Crescent side blade (luoi nguyet)
      c.fillPolygon(<(double, double)>[
        (10.5, 24.5),
        (3.5, 23.0),
        (2.5, 16.0),
        (5.2, 11.5),
        (6.6, 16.0),
        (10.8, 19.2),
      ], spec.bladeMid);
      c.line(3, 22, 2, 16, spec.bladeHi);
      c.line(2, 16, 5, 12, spec.bladeHi);
  }

  final out = inhale ? c.shiftVertical(_inhaleLift) : c;
  out.addSelectiveOutline(_ink);
  return out;
}

// ---------------------------------------------------------------------------
// Legacy Stage Backdrop (96x128 — skipped with --skip-backdrop)
// ---------------------------------------------------------------------------

PixelCanvas _buildStageBackdrop() {
  final c = PixelCanvas(_stageW, _stageH);
  for (var y = 0; y < _stageH; y++) {
    final t = y / _stageH;
    final col = const Rgba(20, 24, 27).lerp(const Rgba(52, 47, 40), t * 0.85);
    c.hline(0, _stageW - 1, y, col);
  }
  return c;
}

// ---------------------------------------------------------------------------
// 24x24 Equipment Icons
// ---------------------------------------------------------------------------

PixelCanvas _buildArmorIcon(ArmorSpec spec) {
  final c = PixelCanvas(_iconSize, _iconSize);

  switch (spec.style) {
    case ArmorStyle.cloth:
    case ArmorStyle.stealth:
      c.fillRect(7, 5, 10, 13, spec.mid);
      c.fillRect(4, 5, 4, 7, spec.mid);
      c.fillRect(16, 5, 4, 7, spec.mid);
      c.fillRect(9, 4, 6, 2, spec.trimDark);
      c.line(8, 5, 12, 10, spec.trimHi);
      c.line(15, 5, 11, 10, spec.trimMid);
      c.fillRect(7, 13, 10, 2, spec.accent);
      c.fillRect(7, 15, 10, 3, spec.dark);
      c.vline(8, 6, 12, spec.hi);
      c.vline(15, 6, 12, spec.dark);
    case ArmorStyle.beastHide:
      c.fillRect(6, 6, 12, 12, spec.mid);
      c.fillRect(4, 5, 16, 3, spec.trimMid);
      c.hline(5, 18, 5, spec.trimHi);
      c.fillRect(9, 8, 6, 4, spec.hi);
      c.fillRect(7, 13, 10, 2, spec.trimDark);
      c.fillRect(10, 13, 4, 2, spec.accent);
      c.hline(6, 17, 17, spec.trimMid);
    case ArmorStyle.martialRobe:
      c.fillRect(6, 4, 12, 15, spec.mid);
      c.fillRect(3, 5, 4, 8, spec.mid);
      c.fillRect(17, 5, 4, 8, spec.mid);
      c.line(8, 4, 12, 10, spec.trimHi);
      c.line(15, 4, 12, 10, spec.accent);
      c.fillRect(6, 11, 12, 2, spec.trimMid);
      c.fillRect(10, 11, 4, 2, spec.accent);
      c.vline(12, 13, 18, spec.dark);
      c.hline(6, 17, 18, spec.accent);
    case ArmorStyle.metalPlate:
      c.fillRect(7, 5, 10, 13, spec.mid);
      c.fillRect(3, 5, 4, 6, spec.mid);
      c.fillRect(17, 5, 4, 6, spec.mid);
      c.hline(3, 6, 5, spec.hi);
      c.hline(17, 20, 5, spec.hi);
      c.fillRect(8, 7, 8, 5, spec.hi);
      c.fillRect(10, 8, 4, 3, spec.hasMirror ? spec.accent : spec.trimMid);
      c.fillRect(7, 13, 10, 2, spec.trimDark);
      c.fillRect(6, 15, 12, 3, spec.mid);
      c.hline(6, 17, 17, spec.trimHi);
  }
  c.addOutline(_ink);
  return c;
}

PixelCanvas _buildWeaponIcon(WeaponSpec spec) {
  final c = PixelCanvas(_iconSize, _iconSize);

  switch (spec.style) {
    case WeaponStyle.shortDao:
      for (var i = 0; i < 11; i++) {
        final x = 8 + i;
        final y = 14 - i;
        c.set(x, y, spec.bladeMid);
        c.set(x - 1, y, spec.bladeHi);
        c.set(x, y + 1, spec.bladeDark);
      }
      c.line(6, 13, 10, 17, spec.hiltHi);
      c.line(7, 16, 4, 19, spec.hiltMid);
      c.set(4, 19, spec.hiltHi);
    case WeaponStyle.dualDagger:
      for (var i = 0; i < 10; i++) {
        c.set(5 + i, 5 + i, spec.bladeHi);
        c.set(6 + i, 5 + i, spec.bladeMid);
        c.set(18 - i, 5 + i, spec.bladeHi);
        c.set(17 - i, 5 + i, spec.bladeMid);
      }
      c.line(14, 16, 18, 12, spec.hiltHi);
      c.line(6, 12, 10, 16, spec.hiltHi);
      c.line(16, 15, 19, 18, spec.hiltMid);
      c.line(8, 15, 5, 18, spec.hiltMid);
    case WeaponStyle.ironStaff:
      for (var i = 0; i < 16; i++) {
        final x = 4 + i;
        final y = 19 - i;
        c.set(x, y, spec.bladeMid);
        c.set(x + 1, y, spec.bladeDark);
        if (i % 4 == 0) {
          c.set(x, y, spec.hiltHi);
          c.set(x + 1, y, spec.hiltHi);
        }
      }
      c.fillRect(19, 3, 2, 2, spec.hiltHi);
      c.fillRect(3, 18, 2, 2, spec.hiltHi);
    case WeaponStyle.sword:
      for (var i = 0; i < 13; i++) {
        final x = 8 + i;
        final y = 15 - i;
        c.set(x, y, spec.bladeMid);
        c.set(x - 1, y, spec.bladeHi);
        c.set(x, y + 1, spec.bladeDark);
      }
      c.line(6, 12, 11, 17, spec.hiltHi);
      c.line(8, 16, 4, 20, spec.hiltMid);
      c.set(4, 20, spec.hiltHi);
      if (spec.tassel != null) {
        c.set(3, 21, spec.tassel!);
      }
    case WeaponStyle.heavyDao:
      for (var i = 0; i < 12; i++) {
        final x = 7 + i;
        final y = 15 - i;
        c.set(x, y, spec.bladeDark);
        c.set(x - 1, y, spec.bladeMid);
        c.set(x - 2, y, spec.bladeHi);
        if (i > 4 && i < 11) {
          c.set(x - 3, y, spec.bladeHi);
        }
      }
      c.line(6, 13, 10, 17, spec.hiltHi);
      c.line(7, 16, 4, 19, spec.hiltMid);
      c.set(3, 20, spec.hiltHi);
    case WeaponStyle.halberd:
      for (var i = 0; i < 16; i++) {
        c.set(4 + i, 19 - i, spec.hiltMid);
      }
      c.line(17, 6, 21, 2, spec.bladeHi);
      c.line(18, 7, 21, 4, spec.bladeMid);
      c.line(15, 7, 12, 5, spec.bladeHi);
      c.line(12, 5, 11, 9, spec.bladeHi);
      c.line(11, 9, 15, 11, spec.bladeMid);
      if (spec.tassel != null) {
        c.fillRect(15, 10, 2, 3, spec.tassel!);
      }
  }
  c.addOutline(_ink);
  return c;
}

PixelCanvas _buildAccessoryIcon(AccessorySpec spec) {
  final c = PixelCanvas(_iconSize, _iconSize);

  switch (spec.style) {
    case AccessoryStyle.woodCharm:
      c.line(12, 3, 12, 7, spec.cord);
      c.fillRect(8, 7, 8, 11, spec.mid);
      c.hline(9, 14, 7, spec.hi);
      c.vline(8, 8, 17, spec.dark);
      c.fillRect(10, 10, 4, 5, spec.hi);
      c.vline(12, 18, 21, spec.cord);
    case AccessoryStyle.leatherBracer:
      c.fillRect(6, 7, 12, 10, spec.mid);
      c.hline(6, 17, 7, spec.hi);
      c.hline(6, 17, 16, spec.dark);
      c.hline(6, 17, 10, spec.cord);
      c.hline(6, 17, 13, spec.cord);
      c.fillRect(10, 10, 4, 4, spec.hi);
    case AccessoryStyle.fangNecklace:
      c.line(6, 7, 12, 12, spec.cord);
      c.line(18, 7, 12, 12, spec.cord);
      c.fillRect(11, 11, 2, 5, spec.hi);
      c.set(12, 16, spec.mid);
      c.fillRect(8, 10, 2, 3, spec.mid);
      c.fillRect(14, 10, 2, 3, spec.mid);
    case AccessoryStyle.scroll:
      c.fillRect(6, 6, 12, 12, spec.hi);
      c.fillRect(5, 5, 14, 2, spec.mid);
      c.fillRect(5, 17, 14, 2, spec.mid);
      c.hline(8, 15, 9, spec.dark);
      c.hline(8, 15, 12, spec.dark);
      c.hline(8, 13, 14, spec.dark);
      c.fillRect(10, 11, 2, 2, spec.cord);
    case AccessoryStyle.boneAmulet:
      c.line(12, 3, 12, 7, spec.cord);
      c.ellipse(12, 12, 5, 5, spec.mid);
      c.ellipse(12, 11, 3.5, 3.5, spec.hi);
      c.fillRect(11, 11, 2, 2, spec.dark);
      c.vline(12, 17, 21, spec.cord);
    case AccessoryStyle.jadePendant:
      c.line(12, 3, 12, 6, spec.cord);
      c.ellipse(12, 12, 5.5, 5.5, spec.mid);
      c.ellipse(12, 11, 3.5, 3.5, spec.hi);
      c.ellipse(12, 12, 1.8, 1.8, const Rgba(0, 0, 0, 0));
      c.fillRect(11, 18, 2, 3, spec.cord);
    case AccessoryStyle.sealPendant:
      c.line(12, 3, 12, 6, spec.cord);
      c.fillRect(8, 6, 8, 11, spec.mid);
      c.fillRect(9, 7, 6, 9, spec.hi);
      c.fillRect(10, 10, 4, 4, spec.dark);
      c.fillRect(11, 11, 2, 2, spec.cord);
      c.vline(12, 17, 21, spec.cord);
  }
  c.addOutline(_ink);
  return c;
}

PixelCanvas _buildEmptySlotIcon(String slot) {
  final c = PixelCanvas(_iconSize, _iconSize);
  final fg = const Rgba(148, 134, 114, 185);
  final bg = const Rgba(66, 60, 52, 140);

  if (slot == 'armor') {
    c.fillRect(7, 5, 10, 13, bg);
    c.fillRect(4, 5, 3, 6, bg);
    c.fillRect(17, 5, 3, 6, bg);
    c.hline(4, 19, 5, fg);
    c.hline(7, 16, 17, fg);
    c.vline(7, 5, 17, fg);
    c.vline(16, 5, 17, fg);
    c.vline(4, 5, 10, fg);
    c.vline(19, 5, 10, fg);
  } else if (slot == 'weapon') {
    for (var i = 0; i < 12; i++) {
      c.set(7 + i, 15 - i, fg);
      c.set(8 + i, 15 - i, fg);
      c.set(8 + i, 16 - i, bg);
    }
    c.line(6, 12, 11, 17, fg);
    c.line(7, 16, 4, 19, fg);
    c.set(4, 20, fg);
  } else {
    c.ellipse(12, 12, 5.5, 5.5, bg);
    for (var a = 0; a < 360; a += 15) {
      final rad = a * math.pi / 180.0;
      c.set((12 + math.cos(rad) * 5.2).round(), (12 + math.sin(rad) * 5.2).round(), fg);
      c.set((12 + math.cos(rad) * 4.2).round(), (12 + math.sin(rad) * 4.2).round(), bg);
    }
    c.vline(12, 3, 6, fg);
    c.vline(12, 18, 20, fg);
  }
  return c;
}

// ---------------------------------------------------------------------------
// Complete Equipment Manifest (matches assets/data/items.json)
// ---------------------------------------------------------------------------

final List<ArmorSpec> _armors = <ArmorSpec>[
  ArmorSpec(
    id: 'item_arm_ao_vai_tho',
    style: ArmorStyle.cloth,
    dark: Rgba.hex(0xFF5A5247),
    mid: Rgba.hex(0xFF7B7163),
    hi: Rgba.hex(0xFFA09482),
    trimDark: Rgba.hex(0xFF3E352B),
    trimMid: Rgba.hex(0xFF625546),
    trimHi: Rgba.hex(0xFFCBBBA4),
    accent: _bronzeMid,
  ),
  ArmorSpec(
    id: 'item_arm_bi_giap_soi',
    style: ArmorStyle.beastHide,
    dark: Rgba.hex(0xFF42372F),
    mid: Rgba.hex(0xFF615145),
    hi: Rgba.hex(0xFF816D5E),
    trimDark: Rgba.hex(0xFF3F3E40),
    trimMid: Rgba.hex(0xFF6A686B),
    trimHi: Rgba.hex(0xFF9E9A9D),
    accent: _bronzeHi,
    hasFur: true,
  ),
  ArmorSpec(
    id: 'item_arm_da_hanh_y',
    style: ArmorStyle.stealth,
    dark: Rgba.hex(0xFF1E242E),
    mid: Rgba.hex(0xFF2D3645),
    hi: Rgba.hex(0xFF445166),
    trimDark: Rgba.hex(0xFF191D23),
    trimMid: Rgba.hex(0xFF3E4652),
    trimHi: Rgba.hex(0xFF667385),
    accent: _cinnabarDark,
  ),
  ArmorSpec(
    id: 'item_arm_hac_thiet_khai',
    style: ArmorStyle.metalPlate,
    dark: Rgba.hex(0xFF2E3236),
    mid: Rgba.hex(0xFF484E54),
    hi: Rgba.hex(0xFF6B737B),
    trimDark: Rgba.hex(0xFF232528),
    trimMid: Rgba.hex(0xFF5D4B30),
    trimHi: Rgba.hex(0xFF8C734B),
    accent: _bronzeHi,
  ),
  ArmorSpec(
    id: 'item_arm_bao_bi_trang',
    style: ArmorStyle.beastHide,
    dark: Rgba.hex(0xFF4E3921),
    mid: Rgba.hex(0xFF7B5933),
    hi: Rgba.hex(0xFFA77C49),
    trimDark: Rgba.hex(0xFF2C231A),
    trimMid: Rgba.hex(0xFF4F3E2D),
    trimHi: Rgba.hex(0xFFCCA468),
    accent: Rgba.hex(0xFF282018),
    hasFur: true,
  ),
  ArmorSpec(
    id: 'item_arm_lan_bi_giap',
    style: ArmorStyle.beastHide,
    dark: Rgba.hex(0xFF263B3A),
    mid: Rgba.hex(0xFF365553),
    hi: Rgba.hex(0xFF517A77),
    trimDark: Rgba.hex(0xFF1E2D2C),
    trimMid: Rgba.hex(0xFF4B6B68),
    trimHi: Rgba.hex(0xFF7FA6A2),
    accent: _bronzeMid,
  ),
  ArmorSpec(
    id: 'item_arm_khinh_y_hac_thach',
    style: ArmorStyle.stealth,
    dark: Rgba.hex(0xFF2A2B2E),
    mid: Rgba.hex(0xFF3E4045),
    hi: Rgba.hex(0xFF5A5D63),
    trimDark: Rgba.hex(0xFF2A3D3D),
    trimMid: Rgba.hex(0xFF3A7B77),
    trimHi: Rgba.hex(0xFF6BA6A2),
    accent: _bronzeHi,
  ),
  ArmorSpec(
    id: 'item_arm_hac_dong_ho_tam_giap',
    style: ArmorStyle.metalPlate,
    dark: Rgba.hex(0xFF3F3124),
    mid: Rgba.hex(0xFF634B35),
    hi: Rgba.hex(0xFF8C6B49),
    trimDark: Rgba.hex(0xFF2E261F),
    trimMid: Rgba.hex(0xFF8C734B),
    trimHi: Rgba.hex(0xFFC9A66E),
    accent: _bronzeHi,
    hasMirror: true,
  ),
  ArmorSpec(
    id: 'item_arm_ho_bi_chien_y',
    style: ArmorStyle.beastHide,
    dark: Rgba.hex(0xFF6D421C),
    mid: Rgba.hex(0xFF9F642B),
    hi: Rgba.hex(0xFFC9873E),
    trimDark: Rgba.hex(0xFF261E16),
    trimMid: Rgba.hex(0xFFDCD2C0),
    trimHi: Rgba.hex(0xFFEAE0D5),
    accent: _inkSoft,
    hasFur: true,
  ),
  ArmorSpec(
    id: 'item_arm_tinh_thiet_minh_quang',
    style: ArmorStyle.metalPlate,
    dark: Rgba.hex(0xFF4F5963),
    mid: Rgba.hex(0xFF7B8996),
    hi: Rgba.hex(0xFFBCC8D2),
    trimDark: Rgba.hex(0xFF5A4528),
    trimMid: Rgba.hex(0xFF8C734B),
    trimHi: Rgba.hex(0xFFD2B275),
    accent: _cinnabar,
    hasMirror: true,
    hasGoldTrim: true,
  ),
  ArmorSpec(
    id: 'item_arm_lac_nhat_vo_bao',
    style: ArmorStyle.martialRobe,
    dark: Rgba.hex(0xFF63281E),
    mid: Rgba.hex(0xFF923928),
    hi: Rgba.hex(0xFFBF533C),
    trimDark: Rgba.hex(0xFF3A1A14),
    trimMid: Rgba.hex(0xFF8C734B),
    trimHi: Rgba.hex(0xFFEAE0D5),
    accent: _bronzeHi,
  ),
  ArmorSpec(
    id: 'item_arm_huyen_cuong_tong_su_khai',
    style: ArmorStyle.metalPlate,
    dark: Rgba.hex(0xFF27343F),
    mid: Rgba.hex(0xFF3C5263),
    hi: Rgba.hex(0xFF628199),
    trimDark: Rgba.hex(0xFF4D3E25),
    trimMid: Rgba.hex(0xFF8C734B),
    trimHi: Rgba.hex(0xFFD4B572),
    accent: _jade,
    hasShoulderSpikes: true,
    hasMirror: true,
    hasGoldTrim: true,
  ),
  ArmorSpec(
    id: 'item_arm_thien_khai_vo_bao',
    style: ArmorStyle.martialRobe,
    dark: Rgba.hex(0xFF28414C),
    mid: Rgba.hex(0xFF3C6270),
    hi: Rgba.hex(0xFF6394A4),
    trimDark: Rgba.hex(0xFF1F2B31),
    trimMid: Rgba.hex(0xFF9A8B74),
    trimHi: Rgba.hex(0xFFEAE0D5),
    accent: _jadeHi,
    hasGoldTrim: true,
  ),
  ArmorSpec(
    id: 'item_arm_kim_ti_huyen_giap',
    style: ArmorStyle.metalPlate,
    dark: Rgba.hex(0xFF272420),
    mid: Rgba.hex(0xFF433C32),
    hi: Rgba.hex(0xFF6B5D4A),
    trimDark: Rgba.hex(0xFF7B622F),
    trimMid: Rgba.hex(0xFFB59249),
    trimHi: Rgba.hex(0xFFE5C878),
    accent: _cinnabar,
    hasShoulderSpikes: true,
    hasMirror: true,
    hasGoldTrim: true,
  ),
  ArmorSpec(
    id: 'item_arm_dai_tong_su_chien_y',
    style: ArmorStyle.martialRobe,
    dark: Rgba.hex(0xFF2A2623),
    mid: Rgba.hex(0xFF413B35),
    hi: Rgba.hex(0xFF61584F),
    trimDark: Rgba.hex(0xFF6C2418),
    trimMid: Rgba.hex(0xFF9F3824),
    trimHi: Rgba.hex(0xFFE1C47B),
    accent: _cinnabar,
    hasGoldTrim: true,
  ),
];

final List<WeaponSpec> _weapons = <WeaponSpec>[
  WeaponSpec(
    id: 'item_wpn_dao_san_cu',
    style: WeaponStyle.shortDao,
    bladeDark: Rgba.hex(0xFF56595C),
    bladeMid: Rgba.hex(0xFF7F8488),
    bladeHi: Rgba.hex(0xFFB0B6BA),
    hiltDark: Rgba.hex(0xFF3E2F23),
    hiltMid: Rgba.hex(0xFF624A37),
    hiltHi: Rgba.hex(0xFF8C734B),
  ),
  WeaponSpec(
    id: 'item_wpn_thiet_con',
    style: WeaponStyle.ironStaff,
    bladeDark: Rgba.hex(0xFF3A3E42),
    bladeMid: Rgba.hex(0xFF5D6369),
    bladeHi: Rgba.hex(0xFF8D969E),
    hiltDark: Rgba.hex(0xFF3B2E22),
    hiltMid: Rgba.hex(0xFF6A553B),
    hiltHi: Rgba.hex(0xFF9C8158),
  ),
  WeaponSpec(
    id: 'item_wpn_doan_dao_thanh_khe',
    style: WeaponStyle.shortDao,
    bladeDark: Rgba.hex(0xFF4C6366),
    bladeMid: Rgba.hex(0xFF799AA0),
    bladeHi: Rgba.hex(0xFFB8D4D8),
    hiltDark: Rgba.hex(0xFF2B3D3D),
    hiltMid: Rgba.hex(0xFF496A68),
    hiltHi: Rgba.hex(0xFF8C734B),
  ),
  WeaponSpec(
    id: 'item_wpn_hac_thiet_kiem',
    style: WeaponStyle.sword,
    bladeDark: Rgba.hex(0xFF2F3439),
    bladeMid: Rgba.hex(0xFF4B525A),
    bladeHi: Rgba.hex(0xFF7F8994),
    hiltDark: Rgba.hex(0xFF232528),
    hiltMid: Rgba.hex(0xFF524331),
    hiltHi: Rgba.hex(0xFF9E8255),
    broader: true,
  ),
  WeaponSpec(
    id: 'item_wpn_thanh_phong_kiem',
    style: WeaponStyle.sword,
    bladeDark: Rgba.hex(0xFF4C696C),
    bladeMid: Rgba.hex(0xFF79A3A8),
    bladeHi: Rgba.hex(0xFFC4E3E6),
    hiltDark: Rgba.hex(0xFF2A3E3D),
    hiltMid: Rgba.hex(0xFF5D7F7B),
    hiltHi: Rgba.hex(0xFFB8A276),
    tassel: _jade,
  ),
  WeaponSpec(
    id: 'item_wpn_hac_thach_trong_dao',
    style: WeaponStyle.heavyDao,
    bladeDark: Rgba.hex(0xFF2D2E31),
    bladeMid: Rgba.hex(0xFF494B50),
    bladeHi: Rgba.hex(0xFF787C82),
    hiltDark: Rgba.hex(0xFF3A2C22),
    hiltMid: Rgba.hex(0xFF6B533D),
    hiltHi: Rgba.hex(0xFFA2865A),
  ),
  WeaponSpec(
    id: 'item_wpn_hac_thiet_song_chuy',
    style: WeaponStyle.dualDagger,
    bladeDark: Rgba.hex(0xFF363C42),
    bladeMid: Rgba.hex(0xFF5B646D),
    bladeHi: Rgba.hex(0xFF9BA6B0),
    hiltDark: Rgba.hex(0xFF2B2420),
    hiltMid: Rgba.hex(0xFF5A4938),
    hiltHi: Rgba.hex(0xFF9C8156),
  ),
  WeaponSpec(
    id: 'item_wpn_hac_dong_pha_son_dao',
    style: WeaponStyle.heavyDao,
    bladeDark: Rgba.hex(0xFF4B3726),
    bladeMid: Rgba.hex(0xFF7A5A3E),
    bladeHi: Rgba.hex(0xFFB68B60),
    hiltDark: Rgba.hex(0xFF2B221B),
    hiltMid: Rgba.hex(0xFF6E5338),
    hiltHi: Rgba.hex(0xFFC5A36A),
    tassel: _cinnabarDark,
  ),
  WeaponSpec(
    id: 'item_wpn_ho_nha_khinh_kiem',
    style: WeaponStyle.sword,
    bladeDark: Rgba.hex(0xFF7C7362),
    bladeMid: Rgba.hex(0xFFB8AB93),
    bladeHi: Rgba.hex(0xFFEAE0D5),
    hiltDark: Rgba.hex(0xFF4C331C),
    hiltMid: Rgba.hex(0xFF8C6233),
    hiltHi: Rgba.hex(0xFFD2A45A),
    tassel: Rgba.hex(0xFFC9873E),
  ),
  WeaponSpec(
    id: 'item_wpn_tinh_thiet_trong_kich',
    style: WeaponStyle.halberd,
    bladeDark: Rgba.hex(0xFF505964),
    bladeMid: Rgba.hex(0xFF8492A1),
    bladeHi: Rgba.hex(0xFFC9D5E0),
    hiltDark: Rgba.hex(0xFF33261E),
    hiltMid: Rgba.hex(0xFF6C5139),
    hiltHi: Rgba.hex(0xFFC2A36B),
    tassel: _cinnabar,
  ),
  WeaponSpec(
    id: 'item_wpn_lac_nhat_te_kiem',
    style: WeaponStyle.sword,
    bladeDark: Rgba.hex(0xFF7D3628),
    bladeMid: Rgba.hex(0xFFB95A42),
    bladeHi: Rgba.hex(0xFFEBB096),
    hiltDark: Rgba.hex(0xFF3C1C16),
    hiltMid: Rgba.hex(0xFF8C734B),
    hiltHi: Rgba.hex(0xFFE0C078),
    tassel: _cinnabar,
  ),
  WeaponSpec(
    id: 'item_wpn_huyen_cuong_ba_dao',
    style: WeaponStyle.heavyDao,
    bladeDark: Rgba.hex(0xFF283745),
    bladeMid: Rgba.hex(0xFF445E75),
    bladeHi: Rgba.hex(0xFF89ACC7),
    hiltDark: Rgba.hex(0xFF3B2F21),
    hiltMid: Rgba.hex(0xFF8C734B),
    hiltHi: Rgba.hex(0xFFDAB972),
    tassel: _jade,
  ),
  WeaponSpec(
    id: 'item_wpn_thien_khai_luu_van_kiem',
    style: WeaponStyle.sword,
    bladeDark: Rgba.hex(0xFF4C6470),
    bladeMid: Rgba.hex(0xFF89AAB8),
    bladeHi: Rgba.hex(0xFFE3F0F4),
    hiltDark: Rgba.hex(0xFF2B3B42),
    hiltMid: Rgba.hex(0xFF8C734B),
    hiltHi: Rgba.hex(0xFFE6CF94),
    tassel: _jadeHi,
  ),
  WeaponSpec(
    id: 'item_wpn_hoang_lang_huyen_dao',
    style: WeaponStyle.heavyDao,
    bladeDark: Rgba.hex(0xFF2C261F),
    bladeMid: Rgba.hex(0xFF5A4C3A),
    bladeHi: Rgba.hex(0xFFD0AE63),
    hiltDark: Rgba.hex(0xFF3A1D16),
    hiltMid: Rgba.hex(0xFF9F7E3F),
    hiltHi: Rgba.hex(0xFFE8CA79),
    tassel: _cinnabar,
  ),
  WeaponSpec(
    id: 'item_wpn_tuyet_anh_huyen_kiem',
    style: WeaponStyle.sword,
    bladeDark: Rgba.hex(0xFF24242D),
    bladeMid: Rgba.hex(0xFF454657),
    bladeHi: Rgba.hex(0xFFA7B2C8),
    hiltDark: Rgba.hex(0xFF2A1D24),
    hiltMid: Rgba.hex(0xFF8C734B),
    hiltHi: Rgba.hex(0xFFE2C67C),
    tassel: _cinnabar,
  ),
];

final List<AccessorySpec> _accessories = <AccessorySpec>[
  AccessorySpec(
    id: 'item_acc_bua_go_binh_an',
    style: AccessoryStyle.woodCharm,
    dark: Rgba.hex(0xFF4B3724),
    mid: Rgba.hex(0xFF7B5B3A),
    hi: Rgba.hex(0xFFAC8558),
    cord: _cinnabar,
  ),
  AccessorySpec(
    id: 'item_acc_ho_uyen_da_thu',
    style: AccessoryStyle.leatherBracer,
    dark: Rgba.hex(0xFF3D2E23),
    mid: Rgba.hex(0xFF634A37),
    hi: Rgba.hex(0xFF8F6E51),
    cord: _bronzeHi,
  ),
  AccessorySpec(
    id: 'item_acc_vong_nanh_thu',
    style: AccessoryStyle.fangNecklace,
    dark: Rgba.hex(0xFF7D7466),
    mid: Rgba.hex(0xFFC2B7A3),
    hi: Rgba.hex(0xFFEAE0D5),
    cord: _bronzeMid,
  ),
  AccessorySpec(
    id: 'item_acc_bo_phap_tan_quyen',
    style: AccessoryStyle.scroll,
    dark: Rgba.hex(0xFF6B5D47),
    mid: Rgba.hex(0xFF9C8868),
    hi: Rgba.hex(0xFFE2D3B8),
    cord: _cinnabarDark,
  ),
  AccessorySpec(
    id: 'item_acc_ho_cot_ho_phu',
    style: AccessoryStyle.boneAmulet,
    dark: Rgba.hex(0xFF7A6D5A),
    mid: Rgba.hex(0xFFBFB097),
    hi: Rgba.hex(0xFFF0E6D4),
    cord: _cinnabar,
  ),
  AccessorySpec(
    id: 'item_acc_ngung_khi_tam_quyen',
    style: AccessoryStyle.scroll,
    dark: Rgba.hex(0xFF3A5250),
    mid: Rgba.hex(0xFF5D817E),
    hi: Rgba.hex(0xFFD6E3DF),
    cord: _jade,
  ),
  AccessorySpec(
    id: 'item_acc_tong_su_ngoc_boi',
    style: AccessoryStyle.jadePendant,
    dark: _jadeDark,
    mid: _jade,
    hi: _jadeHi,
    cord: _bronzeHi,
  ),
  AccessorySpec(
    id: 'item_acc_dai_tong_su_an_boi',
    style: AccessoryStyle.sealPendant,
    dark: _bronzeDark,
    mid: _bronzeMid,
    hi: Rgba.hex(0xFFE6C876),
    cord: _cinnabar,
  ),
];

void _writePng(String path, PixelCanvas canvas) {
  final file = File(path);
  file.parent.createSync(recursive: true);
  file.writeAsBytesSync(canvas.encodePng());
}

void _verifyCoverageAgainstItemsJson() {
  final itemsFile = File('assets/data/items.json');
  if (!itemsFile.existsSync()) {
    throw StateError('Missing assets/data/items.json');
  }
  final decoded = jsonDecode(itemsFile.readAsStringSync()) as List<dynamic>;
  final armorIds = _armors.map((a) => a.id).toSet();
  final weaponIds = _weapons.map((w) => w.id).toSet();
  final accessoryIds = _accessories.map((a) => a.id).toSet();

  for (final entry in decoded) {
    final map = entry as Map<String, dynamic>;
    if (map['category'] != 'equipment') {
      continue;
    }
    final id = map['item_id'] as String;
    final slot = map['equip_slot'] as String;
    if (slot == 'armor' && !armorIds.contains(id)) {
      throw StateError('Missing armor sprite spec for $id');
    }
    if (slot == 'weapon' && !weaponIds.contains(id)) {
      throw StateError('Missing weapon sprite spec for $id');
    }
    if (slot == 'accessory' && !accessoryIds.contains(id)) {
      throw StateError('Missing accessory icon spec for $id');
    }
  }
}

void _writePreviewSheet(String outputPath) {
  const scale = 2; // 64x96 -> 128x192 exact showcase scale
  final cellW = _heroW * scale + 16;
  final cellH = _heroH * scale + 20;
  final combos = <List<Object?>>[
    <Object?>[null, null, 0, false],
    <Object?>[null, null, 1, false],
    <Object?>[null, null, 2, false],
    <Object?>[null, null, 3, false],
    <Object?>[null, null, 0, true],
    <Object?>[null, null, 1, true],
    <Object?>[null, null, 2, true],
    <Object?>[null, null, 3, true],
    <Object?>[_armors[0], _weapons[0], 0, false],
    <Object?>[_armors[3], _weapons[4], 1, false],
    <Object?>[_armors[9], _weapons[9], 0, false],
    <Object?>[_armors[14], _weapons[14], 0, false],
  ];
  const cols = 4;
  final rows = (combos.length / cols).ceil();
  final iconStripH = 2 * (_iconSize * 2 + 8) + 20;
  final sheetW = cols * cellW + 16;
  final sheetH = rows * cellH + iconStripH + 24;

  final sheet = PixelCanvas(sheetW, sheetH);
  sheet.fillRect(0, 0, sheetW, sheetH, Rgba.hex(0xFF121417));

  for (var i = 0; i < combos.length; i++) {
    final col = i % cols;
    final row = i ~/ cols;
    final bx = 8 + col * cellW;
    final by = 8 + row * cellH;
    // Soft moonlit ink courtyard gradient inside each preview cell
    for (var py = 0; py < _heroH * scale; py++) {
      final t = py / (_heroH * scale);
      final bg = Rgba.hex(0xFF1C272D).lerp(Rgba.hex(0xFF282521), t);
      sheet.hline(bx + 8, bx + 7 + _heroW * scale, by + 10 + py, bg);
    }
    // Ground plane shadow preview (not baked into sprite)
    sheet.ellipse(
      bx + 8 + _heroW * scale * 0.5,
      by + 10 + _heroH * scale - 10,
      26,
      6,
      const Rgba(8, 10, 12, 140),
    );
    final armor = combos[i][0] as ArmorSpec?;
    final weapon = combos[i][1] as WeaponSpec?;
    final frame = combos[i][2] as int;
    final walking = combos[i][3] as bool;
    final inhale = walking ? (frame == 1 || frame == 3) : (frame == 1 || frame == 2);
    sheet.blitScaled(
      walking ? _buildBodyWalkFrame(frame) : _buildBodyIdleFrame(frame),
      dx: bx + 8,
      dy: by + 10,
      scale: scale,
    );
    if (armor != null) {
      sheet.blitScaled(
        _buildArmorFrame(armor, inhale: inhale),
        dx: bx + 8,
        dy: by + 10,
        scale: scale,
      );
    }
    if (weapon != null) {
      sheet.blitScaled(
        _buildWeaponFrame(weapon, inhale: inhale),
        dx: bx + 8,
        dy: by + 10,
        scale: scale,
      );
    }
    sheet.hline(bx + 7, bx + 8 + _heroW * scale, by + 9, _bronzeMid);
    sheet.hline(bx + 7, bx + 8 + _heroW * scale, by + 10 + _heroH * scale, _bronzeMid);
    sheet.vline(bx + 7, by + 9, by + 10 + _heroH * scale, _bronzeMid);
    sheet.vline(bx + 8 + _heroW * scale, by + 9, by + 10 + _heroH * scale, _bronzeMid);
  }

  final iconBaseY = rows * cellH + 20;
  final sampleIcons = <PixelCanvas>[
    _buildEmptySlotIcon('armor'),
    _buildEmptySlotIcon('weapon'),
    _buildEmptySlotIcon('accessory'),
    for (final a in _armors.take(5)) _buildArmorIcon(a),
    for (final w in _weapons.take(5)) _buildWeaponIcon(w),
    for (final ac in _accessories.take(5)) _buildAccessoryIcon(ac),
  ];
  for (var i = 0; i < sampleIcons.length; i++) {
    final ix = 16 + (i % 9) * (_iconSize * 2 + 8);
    final iy = iconBaseY + (i ~/ 9) * (_iconSize * 2 + 8);
    sheet.fillRect(ix - 2, iy - 2, _iconSize * 2 + 4, _iconSize * 2 + 4, Rgba.hex(0xFF1E1C1A));
    sheet.blitScaled(sampleIcons[i], dx: ix, dy: iy, scale: 2);
  }

  _writePng(outputPath, sheet);
  stdout.writeln('Wrote preview sheet: $outputPath');
}

void main(List<String> args) {
  _verifyCoverageAgainstItemsJson();

  final skipBackdrop = args.contains('--skip-backdrop');
  const heroDir = 'assets/images/hero';
  const iconsDir = '$heroDir/icons';
  var count = 0;

  for (var frame = 0; frame < 4; frame++) {
    _writePng('$heroDir/body_idle_$frame.png', _buildBodyIdleFrame(frame));
    _writePng('$heroDir/body_walk_$frame.png', _buildBodyWalkFrame(frame));
    count += 2;
  }

  for (final armor in _armors) {
    _writePng('$heroDir/armor_${armor.id}_f0.png', _buildArmorFrame(armor, inhale: false));
    _writePng('$heroDir/armor_${armor.id}_f1.png', _buildArmorFrame(armor, inhale: true));
    _writePng('$iconsDir/${armor.id}.png', _buildArmorIcon(armor));
    count += 3;
  }

  for (final weapon in _weapons) {
    _writePng('$heroDir/weapon_${weapon.id}_f0.png', _buildWeaponFrame(weapon, inhale: false));
    _writePng('$heroDir/weapon_${weapon.id}_f1.png', _buildWeaponFrame(weapon, inhale: true));
    _writePng('$iconsDir/${weapon.id}.png', _buildWeaponIcon(weapon));
    count += 3;
  }

  for (final acc in _accessories) {
    _writePng('$iconsDir/${acc.id}.png', _buildAccessoryIcon(acc));
    count++;
  }

  for (final slot in const <String>['weapon', 'armor', 'accessory']) {
    _writePng('$iconsDir/empty_$slot.png', _buildEmptySlotIcon(slot));
    count++;
  }

  if (!skipBackdrop) {
    _writePng('$heroDir/stage_backdrop.png', _buildStageBackdrop());
    count++;
  }

  stdout.writeln(
    'Generated $count pixel PNG assets (${_heroW}x$_heroH) in $heroDir${skipBackdrop ? ' [skip-backdrop]' : ''}.',
  );

  final previewIdx = args.indexOf('--preview');
  if (previewIdx >= 0 && previewIdx + 1 < args.length) {
    _writePreviewSheet(args[previewIdx + 1]);
  }
}
