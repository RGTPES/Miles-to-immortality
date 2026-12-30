import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

// Pure-Dart pixel art sprite generator for Miles to Immortality.
// Produces:
// - assets/images/hero/body_idle_0..3.png (32x48)
// - assets/images/hero/body_walk_0..3.png (32x48)
// - assets/images/hero/armor_<item_id>_f0/f1.png (32x48)
// - assets/images/hero/weapon_<item_id>_f0/f1.png (32x48)
// - assets/images/hero/stage_backdrop.png (legacy 96x128; skipped with --skip-backdrop for 240x320 Xianxia stage)
// - assets/images/hero/icons/<item_id>.png (24x24)
// - assets/images/hero/icons/empty_{weapon,armor,accessory}.png (24x24)
// Optional: --preview <output.png> writes a 4x nearest-neighbor contact sheet.

const int _heroW = 32;
const int _heroH = 48;
const int _iconSize = 24;
const int _stageW = 96;
const int _stageH = 128;

// Core palette (Thuy Mac Co Phong + mortal martial tones)
final Rgba _ink = Rgba.hex(0xFF121417);
final Rgba _inkSoft = Rgba.hex(0xFF1F2227);
final Rgba _shadowAlpha = const Rgba(10, 12, 14, 130);
final Rgba _skinLight = Rgba.hex(0xFFE6C5A3);
final Rgba _skinMid = Rgba.hex(0xFFD0A37E);
final Rgba _skinDark = Rgba.hex(0xFF9F7151);
final Rgba _hairDark = Rgba.hex(0xFF1C1B20);
final Rgba _hairMid = Rgba.hex(0xFF2E2C36);
final Rgba _hairHi = Rgba.hex(0xFF4B4756);
final Rgba _eyeWhite = Rgba.hex(0xFFEAE0D5);
final Rgba _eyeIris = Rgba.hex(0xFF202A34);
final Rgba _bronzeDark = Rgba.hex(0xFF5D4B30);
final Rgba _bronzeMid = Rgba.hex(0xFF8C734B);
final Rgba _bronzeHi = Rgba.hex(0xFFC2A36B);
final Rgba _parchment = Rgba.hex(0xFFEAE0D5);
final Rgba _pantsDark = Rgba.hex(0xFF202022);
final Rgba _pantsMid = Rgba.hex(0xFF343337);
final Rgba _pantsHi = Rgba.hex(0xFF4C4A4F);
final Rgba _bootDark = Rgba.hex(0xFF1E1916);
final Rgba _bootMid = Rgba.hex(0xFF3B2F27);
final Rgba _bootHi = Rgba.hex(0xFF5B483A);
final Rgba _underTunicDark = Rgba.hex(0xFF46423D);
final Rgba _underTunicMid = Rgba.hex(0xFF6A6359);
final Rgba _underTunicHi = Rgba.hex(0xFF92887A);
final Rgba _beltDark = Rgba.hex(0xFF2D251F);
final Rgba _beltMid = Rgba.hex(0xFF4B3D32);
final Rgba _cinnabar = Rgba.hex(0xFFC84B31);
final Rgba _cinnabarDark = Rgba.hex(0xFF842D1C);
final Rgba _jade = Rgba.hex(0xFF3AAFA9);
final Rgba _jadeDark = Rgba.hex(0xFF236E6A);
final Rgba _jadeHi = Rgba.hex(0xFF6FD3CD);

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

  bool get isTransparent => a == 0;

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
    // Alpha blend src over dst.
    final sa = c.a / 255.0;
    final da = pixels[i + 3] / 255.0;
    final outA = sa + da * (1 - sa);
    pixels[i] = ((c.r * sa + pixels[i] * da * (1 - sa)) / outA).round();
    pixels[i + 1] = ((c.g * sa + pixels[i + 1] * da * (1 - sa)) / outA).round();
    pixels[i + 2] = ((c.b * sa + pixels[i + 2] * da * (1 - sa)) / outA).round();
    pixels[i + 3] = (outA * 255).round();
  }

  Rgba get(int x, int y) {
    if (x < 0 || y < 0 || x >= width || y >= height) {
      return const Rgba(0, 0, 0, 0);
    }
    final i = (y * width + x) * 4;
    return Rgba(pixels[i], pixels[i + 1], pixels[i + 2], pixels[i + 3]);
  }

  bool isOpaque(int x, int y) => get(x, y).a > 128;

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

  void ellipse(int cx, int cy, double rx, double ry, Rgba c) {
    for (var y = (cy - ry).floor(); y <= (cy + ry).ceil(); y++) {
      for (var x = (cx - rx).floor(); x <= (cx + rx).ceil(); x++) {
        final nx = (x - cx) / rx;
        final ny = (y - cy) / ry;
        if (nx * nx + ny * ny <= 1.0) {
          set(x, y, c);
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

  PixelCanvas shiftUpperBodyUpOne(int splitY) {
    final out = PixelCanvas(width, height);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final c = get(x, y);
        if (c.a == 0) {
          continue;
        }
        if (y <= splitY) {
          out.set(x, y - 1, c);
        } else {
          out.set(x, y, c);
        }
      }
    }
    // Fill split seam using row just below splitY (or above) where adjacent pixels are solid.
    for (var x = 0; x < width; x++) {
      if (out.get(x, splitY).a == 0 &&
          out.get(x, splitY - 1).a > 128 &&
          out.get(x, splitY + 1).a > 128) {
        out.set(x, splitY, get(x, splitY));
      }
    }
    return out;
  }

  PixelCanvas flipHorizontal() {
    final out = PixelCanvas(width, height);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        out.set(width - 1 - x, y, get(x, y));
      }
    }
    return out;
  }

  Uint8List encodePng() {
    final raw = BytesBuilder(copy: false);
    for (var y = 0; y < height; y++) {
      raw.addByte(0); // filter type None
      final start = y * width * 4;
      raw.add(Uint8List.sublistView(pixels, start, start + width * 4));
    }
    final compressed = zlib.encode(raw.toBytes());

    final out = BytesBuilder(copy: false);
    // PNG signature
    out.add(const <int>[137, 80, 78, 71, 13, 10, 26, 10]);

    // IHDR
    final ihdr = ByteData(13)
      ..setUint32(0, width, Endian.big)
      ..setUint32(4, height, Endian.big)
      ..setUint8(8, 8) // bit depth
      ..setUint8(9, 6) // RGBA
      ..setUint8(10, 0) // compression
      ..setUint8(11, 0) // filter
      ..setUint8(12, 0); // interlace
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
// Body Idle Sprite (32x48, 4 frames)
// ---------------------------------------------------------------------------

PixelCanvas _buildBodyIdleFrame(int frameIndex) {
  final isInhale = frameIndex == 1 || frameIndex == 2;
  final isPeak = frameIndex == 2;
  final upper = PixelCanvas(_heroW, _heroH);
  final lower = PixelCanvas(_heroW, _heroH);

  // Legs, wrapped trousers, boots (anchored at ground)
  // Left leg (x 11..14), Right leg (x 17..20)
  lower.fillRect(10, 32, 12, 3, _pantsMid);
  lower.hline(10, 21, 32, _pantsDark);
  lower.vline(10, 32, 35, _pantsDark);
  lower.vline(21, 32, 35, _pantsDark);

  // Trousers thighs -> calves
  for (var y = 34; y <= 39; y++) {
    lower.fillRect(10, y, 5, 1, _pantsMid);
    lower.set(10, y, _pantsDark);
    lower.set(12, y, _pantsHi);
    lower.set(14, y, _pantsDark);

    lower.fillRect(17, y, 5, 1, _pantsMid);
    lower.set(17, y, _pantsDark);
    lower.set(19, y, _pantsHi);
    lower.set(21, y, _pantsDark);
  }
  // Subtle trousers folds
  lower.hline(11, 13, 37, _pantsDark);
  lower.hline(18, 20, 37, _pantsDark);
  // Leg wrap bands
  lower.hline(10, 14, 39, _bronzeDark);
  lower.hline(17, 21, 39, _bronzeDark);

  // Boots / cloth shoes (y 40..43)
  lower.fillRect(10, 40, 5, 3, _bootMid);
  lower.hline(10, 14, 40, _bootHi);
  lower.fillRect(9, 42, 6, 2, _bootMid);
  lower.hline(9, 14, 43, _bootDark);
  lower.set(10, 42, _bootHi);
  lower.set(11, 42, _bootHi);

  lower.fillRect(17, 40, 5, 3, _bootMid);
  lower.hline(17, 21, 40, _bootHi);
  lower.fillRect(17, 42, 6, 2, _bootMid);
  lower.hline(17, 22, 43, _bootDark);
  lower.set(18, 42, _bootHi);
  lower.set(19, 42, _bootHi);

  // Upper body (shifts up 1px on inhale frames 1 & 2)
  // Torso (crossed-collar mortal cloth under-tunic, visible when no armor equipped)
  upper.fillRect(10, 22, 12, 10, _underTunicMid);
  upper.fillRect(10, 22, 2, 10, _underTunicDark);
  upper.fillRect(20, 22, 2, 10, _underTunicDark);
  // Crossed collar (right-over-left) — refined Cổ Phong slate & muted-jade trim
  upper.line(12, 22, 16, 26, _parchment);
  upper.line(11, 22, 15, 26, _jadeDark);
  upper.line(19, 22, 15, 26, _underTunicHi);
  upper.line(20, 22, 16, 26, _jadeDark);
  upper.line(15, 26, 17, 29, _underTunicDark);
  // Subtle lower robe trim highlight
  upper.hline(10, 21, 29, _jadeDark);
  // Neck opening skin
  upper.fillRect(14, 21, 4, 2, _skinMid);
  upper.hline(14, 17, 22, _skinDark);
  upper.line(14, 22, 16, 24, _skinMid);
  upper.set(15, 23, _skinLight);

  // Chest shading
  upper.vline(13, 25, 29, _underTunicHi);
  upper.vline(18, 25, 29, _underTunicDark);
  if (isPeak) {
    upper.set(14, 25, _underTunicHi);
    upper.set(17, 25, _underTunicHi);
  }

  // Cloth sash / belt (y 30..32)
  upper.fillRect(10, 30, 12, 2, _beltMid);
  upper.hline(10, 21, 31, _beltDark);
  upper.fillRect(14, 30, 4, 2, _bronzeMid);
  upper.set(15, 30, _bronzeHi);
  upper.set(16, 31, _bronzeDark);
  // Small hanging sash tail
  upper.vline(17, 32, 34, _beltDark);
  upper.set(17, 33, _beltMid);

  // Arms (left-viewer = hero right arm holds weapon at x 7..9, right-viewer x 22..24)
  // Left shoulder & sleeve
  upper.fillRect(7, 22, 3, 7, _underTunicMid);
  upper.vline(7, 23, 28, _underTunicDark);
  upper.set(8, 23, _underTunicHi);
  // Left forearm wrap
  upper.fillRect(7, 29, 3, 3, _beltMid);
  upper.hline(7, 9, 29, _bronzeDark);
  // Left fist/hand
  upper.fillRect(7, 32, 3, 2, _skinMid);
  upper.set(8, 32, _skinLight);
  upper.set(7, 33, _skinDark);

  // Right shoulder & sleeve
  upper.fillRect(22, 22, 3, 7, _underTunicMid);
  upper.vline(24, 23, 28, _underTunicDark);
  upper.set(23, 23, _underTunicHi);
  // Right forearm wrap
  upper.fillRect(22, 29, 3, 3, _beltMid);
  upper.hline(22, 24, 29, _bronzeDark);
  // Right fist/hand
  upper.fillRect(22, 32, 3, 2, _skinMid);
  upper.set(23, 32, _skinLight);
  upper.set(24, 33, _skinDark);

  // Head & Neck
  upper.fillRect(14, 19, 4, 3, _skinDark);
  upper.fillRect(14, 19, 2, 2, _skinMid);

  // Ears
  upper.fillRect(9, 14, 1, 3, _skinMid);
  upper.set(9, 16, _skinDark);
  upper.fillRect(22, 14, 1, 3, _skinMid);
  upper.set(22, 16, _skinDark);

  // Face oval (x 10..21, y 12..19) with softly tapered heroic jawline
  upper.fillRect(10, 12, 12, 6, _skinMid);
  upper.fillRect(11, 18, 10, 1, _skinMid);
  upper.fillRect(12, 19, 8, 1, _skinDark);
  upper.hline(13, 18, 20, _skinDark);
  // Cheek & forehead highlights
  upper.fillRect(12, 13, 8, 4, _skinLight);
  upper.hline(12, 19, 17, _skinLight);
  upper.set(11, 17, _skinMid);
  upper.set(20, 17, _skinMid);
  upper.set(10, 17, _skinDark);
  upper.set(21, 17, _skinDark);
  // Subtle nose shadow
  upper.set(16, 16, _skinDark);
  // Calm subtle mouth
  upper.hline(15, 16, 18, _skinDark);

  // Eyes (x 12..13 and 18..19, y 15..16)
  upper.fillRect(11, 14, 3, 1, _hairDark); // brow
  upper.fillRect(18, 14, 3, 1, _hairDark); // brow
  upper.set(12, 15, _eyeWhite);
  upper.set(13, 15, _eyeIris);
  upper.set(12, 16, _eyeIris);
  upper.set(13, 16, _ink);
  upper.set(18, 15, _eyeIris);
  upper.set(19, 15, _eyeWhite);
  upper.set(18, 16, _ink);
  upper.set(19, 16, _eyeIris);

  // Hair cap & side locks framing face (classic male martial artist)
  upper.fillRect(10, 8, 12, 4, _hairMid);
  upper.fillRect(11, 7, 10, 2, _hairMid);
  upper.hline(12, 19, 7, _hairHi);
  upper.hline(11, 15, 9, _hairHi);
  upper.hline(17, 20, 9, _hairDark);
  // Side framing locks
  upper.fillRect(9, 10, 2, 7, _hairDark);
  upper.set(10, 11, _hairMid);
  upper.fillRect(21, 10, 2, 7, _hairDark);
  upper.set(21, 11, _hairMid);
  // Forehead bangs
  upper.fillRect(10, 12, 4, 1, _hairDark);
  upper.fillRect(15, 11, 2, 2, _hairDark);
  upper.fillRect(18, 12, 4, 1, _hairDark);
  upper.set(12, 12, _hairMid);
  upper.set(19, 12, _hairMid);

  // Topknot bun (y 3..6) + bronze crown tie (y 6..7)
  upper.fillRect(13, 3, 6, 4, _hairMid);
  upper.hline(14, 17, 2, _hairDark);
  upper.hline(14, 16, 3, _hairHi);
  upper.vline(18, 3, 5, _hairDark);
  upper.fillRect(12, 6, 8, 2, _bronzeMid);
  upper.hline(13, 18, 6, _bronzeHi);
  upper.hline(12, 19, 7, _bronzeDark);
  // Flowing cinnabar ribbon tail from topknot (graceful 4-frame wind sway)
  final tailDx = switch (frameIndex) {
    1 => 1,
    2 => 2,
    3 => 1,
    _ => 0,
  };
  upper.line(19, 7, 21 + tailDx, 10, _cinnabar);
  upper.line(21 + tailDx, 10, 22 + tailDx, 13, _cinnabar);
  upper.set(23 + tailDx, 13, _cinnabarDark);
  upper.set(20, 8, _cinnabarDark);

  // Compose ground shadow + lower + shifted upper
  final canvas = PixelCanvas(_heroW, _heroH);
  // Soft elliptical ground shadow anchored at y 43..45
  canvas.ellipse(16, 44, 7.5, 2.2, _shadowAlpha);

  // Build silhouette (lower + upper shifted up on inhale)
  final figure = PixelCanvas(_heroW, _heroH);
  figure.blit(lower);
  if (isInhale) {
    // Stretch 1px at waist/trousers seam so torso rising -1px has no hole
    for (var x = 10; x <= 21; x++) {
      figure.set(x, 31, _pantsDark);
    }
    figure.blit(upper, dy: -1);
  } else {
    figure.blit(upper);
  }
  figure.addOutline(_ink);
  canvas.blit(figure);
  return canvas;
}

// ---------------------------------------------------------------------------
// Body Walk Sprite (32x48, 4 frames — seamless stride loop)
// Frame 0: left boot forward / right boot back
// Frame 1: passing pose (body lifted -1px to match armor/weapon f1)
// Frame 2: right boot forward / left boot back
// Frame 3: passing pose (body lifted -1px to match armor/weapon f1)
// ---------------------------------------------------------------------------

PixelCanvas _buildBodyWalkFrame(int frameIndex) {
  final f = frameIndex % 4;
  final isLift = f == 1 || f == 3;
  final isLeftForward = f == 0;
  final isRightForward = f == 2;

  final upper = PixelCanvas(_heroW, _heroH);
  final lower = PixelCanvas(_heroW, _heroH);

  // Pelvis / upper trousers seam
  lower.fillRect(10, 32, 12, 3, _pantsMid);
  lower.hline(10, 21, 32, _pantsDark);

  // Left & Right leg vertical strides
  final leftLegDy = isLeftForward ? -2 : (isRightForward ? 1 : 0);
  final rightLegDy = isRightForward ? -2 : (isLeftForward ? 1 : 0);
  final leftLegDx = isLeftForward ? -1 : (isRightForward ? 1 : 0);
  final rightLegDx = isRightForward ? 1 : (isLeftForward ? -1 : 0);

  for (var y = 34; y <= 39; y++) {
    final lx = 10 + (y > 36 ? leftLegDx : 0);
    final ly = y + (y > 37 ? leftLegDy : 0);
    lower.fillRect(lx, ly, 5, 1, _pantsMid);
    lower.set(lx, ly, _pantsDark);
    lower.set(lx + 2, ly, _pantsHi);
    lower.set(lx + 4, ly, _pantsDark);

    final rx = 17 + (y > 36 ? rightLegDx : 0);
    final ry = y + (y > 37 ? rightLegDy : 0);
    lower.fillRect(rx, ry, 5, 1, _pantsMid);
    lower.set(rx, ry, _pantsDark);
    lower.set(rx + 2, ry, _pantsHi);
    lower.set(rx + 4, ry, _pantsDark);
  }

  // Leg wrap bands
  lower.hline(10 + leftLegDx, 14 + leftLegDx, 39 + leftLegDy, _bronzeDark);
  lower.hline(17 + rightLegDx, 21 + rightLegDx, 39 + rightLegDy, _bronzeDark);

  // Boots striding
  final lbx = 9 + leftLegDx;
  final lby = (40 + leftLegDy).clamp(38, 42);
  lower.fillRect(lbx + 1, lby, 5, 3, _bootMid);
  lower.hline(lbx + 1, lbx + 5, lby, _bootHi);
  lower.fillRect(lbx, lby + 2, 6, 2, _bootMid);
  lower.hline(lbx, lbx + 5, lby + 3, _bootDark);
  lower.set(lbx + 1, lby + 2, _bootHi);

  final rbx = 17 + rightLegDx;
  final rby = (40 + rightLegDy).clamp(38, 42);
  lower.fillRect(rbx, rby, 5, 3, _bootMid);
  lower.hline(rbx, rbx + 4, rby, _bootHi);
  lower.fillRect(rbx, rby + 2, 6, 2, _bootMid);
  lower.hline(rbx, rbx + 5, rby + 3, _bootDark);
  lower.set(rbx + 1, rby + 2, _bootHi);

  // Subtle flowing robe skirt over upper thighs
  final skirtSway = isLeftForward ? 1 : (isRightForward ? -1 : 0);
  lower.hline(10, 21, 33, _underTunicDark);
  lower.set(10 + skirtSway, 34, _underTunicDark);
  lower.set(21 + skirtSway, 34, _underTunicDark);

  // Upper body: dignified dark-slate Cổ Phong tunic with jade trim
  upper.fillRect(10, 22, 12, 10, _underTunicMid);
  upper.fillRect(10, 22, 2, 10, _underTunicDark);
  upper.fillRect(20, 22, 2, 10, _underTunicDark);
  upper.line(12, 22, 16, 26, _parchment);
  upper.line(11, 22, 15, 26, _jadeDark);
  upper.line(19, 22, 15, 26, _underTunicHi);
  upper.line(20, 22, 16, 26, _jadeDark);
  upper.line(15, 26, 17, 29, _underTunicDark);
  upper.hline(10, 21, 29, _jadeDark);
  upper.fillRect(14, 21, 4, 2, _skinMid);
  upper.hline(14, 17, 22, _skinDark);
  upper.line(14, 22, 16, 24, _skinMid);
  upper.set(15, 23, _skinLight);
  upper.vline(13, 25, 29, _underTunicHi);
  upper.vline(18, 25, 29, _underTunicDark);

  // Belt & swaying sash tail
  upper.fillRect(10, 30, 12, 2, _beltMid);
  upper.hline(10, 21, 31, _beltDark);
  upper.fillRect(14, 30, 4, 2, _bronzeMid);
  upper.set(15, 30, _bronzeHi);
  upper.set(16, 31, _bronzeDark);
  upper.vline(17 + skirtSway, 32, 34, _beltDark);
  upper.set(17 + skirtSway, 33, _beltMid);

  // Swinging arms opposite to legs
  final leftArmDy = isLeftForward ? 1 : (isRightForward ? -1 : 0);
  final rightArmDy = isRightForward ? 1 : (isLeftForward ? -1 : 0);

  upper.fillRect(7, 22 + leftArmDy, 3, 7, _underTunicMid);
  upper.vline(7, 23 + leftArmDy, 28 + leftArmDy, _underTunicDark);
  upper.set(8, 23 + leftArmDy, _underTunicHi);
  upper.fillRect(7, 29 + leftArmDy, 3, 3, _beltMid);
  upper.hline(7, 9, 29 + leftArmDy, _bronzeDark);
  upper.fillRect(7, 32 + leftArmDy, 3, 2, _skinMid);
  upper.set(8, 32 + leftArmDy, _skinLight);

  upper.fillRect(22, 22 + rightArmDy, 3, 7, _underTunicMid);
  upper.vline(24, 23 + rightArmDy, 28 + rightArmDy, _underTunicDark);
  upper.set(23, 23 + rightArmDy, _underTunicHi);
  upper.fillRect(22, 29 + rightArmDy, 3, 3, _beltMid);
  upper.hline(22, 24, 29 + rightArmDy, _bronzeDark);
  upper.fillRect(22, 32 + rightArmDy, 3, 2, _skinMid);
  upper.set(23, 32 + rightArmDy, _skinLight);

  // Head & Neck
  upper.fillRect(14, 19, 4, 3, _skinDark);
  upper.fillRect(14, 19, 2, 2, _skinMid);
  upper.fillRect(9, 14, 1, 3, _skinMid);
  upper.set(9, 16, _skinDark);
  upper.fillRect(22, 14, 1, 3, _skinMid);
  upper.set(22, 16, _skinDark);

  upper.fillRect(10, 12, 12, 6, _skinMid);
  upper.fillRect(11, 18, 10, 1, _skinMid);
  upper.fillRect(12, 19, 8, 1, _skinDark);
  upper.hline(13, 18, 20, _skinDark);
  upper.fillRect(12, 13, 8, 4, _skinLight);
  upper.hline(12, 19, 17, _skinLight);
  upper.set(11, 17, _skinMid);
  upper.set(20, 17, _skinMid);
  upper.set(16, 16, _skinDark);
  upper.hline(15, 16, 18, _skinDark);

  upper.fillRect(11, 14, 3, 1, _hairDark);
  upper.fillRect(18, 14, 3, 1, _hairDark);
  upper.set(12, 15, _eyeWhite);
  upper.set(13, 15, _eyeIris);
  upper.set(12, 16, _eyeIris);
  upper.set(13, 16, _ink);
  upper.set(18, 15, _eyeIris);
  upper.set(19, 15, _eyeWhite);
  upper.set(18, 16, _ink);
  upper.set(19, 16, _eyeIris);

  // Hair cap, bronze crown topknot & fluttering ribbon
  upper.fillRect(10, 8, 12, 4, _hairMid);
  upper.fillRect(11, 7, 10, 2, _hairMid);
  upper.hline(12, 19, 7, _hairHi);
  upper.hline(11, 15, 9, _hairHi);
  upper.hline(17, 20, 9, _hairDark);
  upper.fillRect(9, 10, 2, 7, _hairDark);
  upper.set(10, 11, _hairMid);
  upper.fillRect(21, 10, 2, 7, _hairDark);
  upper.set(21, 11, _hairMid);
  upper.fillRect(10, 12, 4, 1, _hairDark);
  upper.fillRect(15, 11, 2, 2, _hairDark);
  upper.fillRect(18, 12, 4, 1, _hairDark);

  upper.fillRect(13, 3, 6, 4, _hairMid);
  upper.hline(14, 17, 2, _hairDark);
  upper.hline(14, 16, 3, _hairHi);
  upper.vline(18, 3, 5, _hairDark);
  upper.fillRect(12, 6, 8, 2, _bronzeMid);
  upper.hline(13, 18, 6, _bronzeHi);
  upper.hline(12, 19, 7, _bronzeDark);
  final ribDx = f.isEven ? 1 : 2;
  upper.line(19, 7, 22 + ribDx, 9, _cinnabar);
  upper.line(22 + ribDx, 9, 23 + ribDx, 12, _cinnabar);
  upper.set(24 + ribDx, 12, _cinnabarDark);

  final canvas = PixelCanvas(_heroW, _heroH);
  canvas.ellipse(16, 44, isLift ? 6.5 : 8.0, 2.2, _shadowAlpha);
  final figure = PixelCanvas(_heroW, _heroH);
  figure.blit(lower);
  if (isLift) {
    for (var x = 10; x <= 21; x++) {
      figure.set(x, 31, _pantsDark);
    }
    figure.blit(upper, dy: -1);
  } else {
    figure.blit(upper);
  }
  figure.addOutline(_ink);
  canvas.blit(figure);
  return canvas;
}

// ---------------------------------------------------------------------------
// Armor Overlay Sprite (32x48, f0 neutral + f1 inhale)
// ---------------------------------------------------------------------------

PixelCanvas _buildArmorFrame(ArmorSpec spec, {required bool inhale}) {
  final c = PixelCanvas(_heroW, _heroH);

  switch (spec.style) {
    case ArmorStyle.cloth:
      // Crossed-collar tunic with sturdy sash and wrapped cuffs
      c.fillRect(10, 22, 12, 11, spec.mid);
      c.fillRect(10, 22, 2, 11, spec.dark);
      c.fillRect(20, 22, 2, 11, spec.dark);
      c.vline(13, 26, 29, spec.hi);
      c.vline(18, 25, 29, spec.dark);
      c.line(11, 22, 16, 27, spec.trimHi);
      c.line(12, 22, 17, 27, spec.trimMid);
      c.line(20, 22, 16, 26, spec.trimMid);
      c.fillRect(14, 21, 4, 2, const Rgba(0, 0, 0, 0)); // keep neck open
      // Clear V-notch skin opening
      c.set(15, 22, _skinMid);
      c.set(16, 22, _skinMid);
      c.set(15, 23, _skinDark);
      c.set(16, 23, _skinMid);
      // Sleeves
      c.fillRect(7, 22, 3, 7, spec.mid);
      c.vline(7, 22, 28, spec.dark);
      c.set(8, 23, spec.hi);
      c.fillRect(22, 22, 3, 7, spec.mid);
      c.vline(24, 22, 28, spec.dark);
      c.set(23, 23, spec.hi);
      // Cuffs
      c.fillRect(7, 29, 3, 3, spec.trimMid);
      c.hline(7, 9, 29, spec.trimDark);
      c.fillRect(22, 29, 3, 3, spec.trimMid);
      c.hline(22, 24, 29, spec.trimDark);
      // Belt & skirt hem
      c.fillRect(10, 30, 12, 2, spec.trimMid);
      c.hline(10, 21, 31, spec.trimDark);
      c.fillRect(14, 30, 4, 2, spec.accent);
      c.fillRect(10, 32, 12, 3, spec.mid);
      c.hline(10, 21, 34, spec.dark);
      c.vline(15, 32, 34, spec.dark);

    case ArmorStyle.stealth:
      // Sleek martial stealth jacket with diagonal chest strap & shoulder wraps
      c.fillRect(10, 22, 12, 10, spec.mid);
      c.fillRect(10, 22, 2, 10, spec.dark);
      c.fillRect(20, 22, 2, 10, spec.dark);
      c.fillRect(13, 23, 6, 4, spec.hi);
      // High collar scarf
      c.fillRect(11, 21, 10, 2, spec.trimDark);
      c.hline(12, 19, 21, spec.trimMid);
      // Diagonal strap
      c.line(11, 23, 20, 30, spec.accent);
      c.line(12, 23, 20, 29, spec.trimHi);
      // Fitted shoulders & arm wraps
      c.fillRect(7, 22, 3, 9, spec.dark);
      c.vline(8, 22, 30, spec.mid);
      c.hline(7, 9, 24, spec.trimMid);
      c.hline(7, 9, 28, spec.trimMid);
      c.fillRect(22, 22, 3, 9, spec.dark);
      c.vline(23, 22, 30, spec.mid);
      c.hline(22, 24, 24, spec.trimMid);
      c.hline(22, 24, 28, spec.trimMid);
      // Utility belt & sleek skirt flaps
      c.fillRect(10, 30, 12, 2, spec.trimDark);
      c.fillRect(14, 30, 4, 2, spec.accent);
      c.fillRect(10, 32, 5, 4, spec.mid);
      c.fillRect(17, 32, 5, 4, spec.mid);
      c.hline(10, 14, 35, spec.dark);
      c.hline(17, 21, 35, spec.dark);
      c.vline(10, 32, 35, spec.trimDark);
      c.vline(21, 32, 35, spec.trimDark);
      // Shin wraps
      c.hline(10, 14, 38, spec.trimMid);
      c.hline(17, 21, 38, spec.trimMid);

    case ArmorStyle.beastHide:
      // Rugged hide vest with fur mantle & layered hide tassets
      c.fillRect(10, 22, 12, 10, spec.mid);
      c.fillRect(10, 22, 2, 10, spec.dark);
      c.fillRect(20, 22, 2, 10, spec.dark);
      c.fillRect(13, 24, 6, 5, spec.hi);
      // Fur shoulder mantle (jagged silhouette)
      c.fillRect(6, 21, 6, 3, spec.trimMid);
      c.hline(7, 11, 21, spec.trimHi);
      c.set(6, 24, spec.trimDark);
      c.set(8, 24, spec.trimDark);
      c.set(10, 24, spec.trimDark);
      c.fillRect(20, 21, 6, 3, spec.trimMid);
      c.hline(20, 24, 21, spec.trimHi);
      c.set(21, 24, spec.trimDark);
      c.set(23, 24, spec.trimDark);
      c.set(25, 24, spec.trimDark);
      if (spec.hasFur) {
        c.hline(11, 20, 22, spec.trimHi);
        c.hline(12, 19, 23, spec.trimMid);
      }
      // Clean diagonal cross-lapel hide vest (no button-like dots)
      c.line(12, 23, 18, 29, spec.dark);
      c.line(13, 23, 19, 29, spec.accent);
      c.line(19, 23, 14, 28, spec.trimDark);
      c.hline(14, 17, 25, spec.accent);
      // Arms & hide bracers
      c.fillRect(7, 24, 3, 7, spec.dark);
      c.fillRect(7, 28, 3, 3, spec.trimMid);
      c.fillRect(22, 24, 3, 7, spec.dark);
      c.fillRect(22, 28, 3, 3, spec.trimMid);
      // Heavy belt & beast-hide skirt
      c.fillRect(10, 30, 12, 2, spec.trimDark);
      c.fillRect(14, 30, 4, 2, spec.accent);
      c.fillRect(10, 32, 12, 5, spec.mid);
      c.vline(10, 32, 36, spec.dark);
      c.vline(21, 32, 36, spec.dark);
      c.vline(15, 33, 36, spec.dark);
      c.hline(10, 21, 36, spec.trimMid);
      c.hline(11, 20, 35, spec.hi);
      // Hide boot cuffs
      c.hline(10, 14, 39, spec.trimHi);
      c.hline(17, 21, 39, spec.trimHi);

    case ArmorStyle.martialRobe:
      // Long layered martial coat with ornate collar, broad sash & split hem
      c.fillRect(10, 22, 12, 11, spec.mid);
      c.fillRect(10, 22, 2, 11, spec.dark);
      c.fillRect(20, 22, 2, 11, spec.dark);
      c.fillRect(13, 24, 6, 5, spec.hi);
      // Ornate crossed lapels
      c.line(11, 22, 16, 28, spec.trimHi);
      c.line(20, 22, 15, 28, spec.trimMid);
      c.line(12, 22, 16, 26, spec.accent);
      c.line(19, 22, 16, 26, spec.accent);
      // Layered shoulders / flowing sleeves
      c.fillRect(6, 22, 4, 7, spec.mid);
      c.vline(6, 22, 28, spec.trimHi);
      c.vline(9, 22, 28, spec.dark);
      c.hline(6, 9, 28, spec.accent);
      c.fillRect(22, 22, 4, 7, spec.mid);
      c.vline(25, 22, 28, spec.trimHi);
      c.vline(22, 22, 28, spec.dark);
      c.hline(22, 25, 28, spec.accent);
      // Embroidered wrist guards
      c.fillRect(7, 29, 3, 3, spec.trimDark);
      c.hline(7, 9, 30, spec.accent);
      c.fillRect(22, 29, 3, 3, spec.trimDark);
      c.hline(22, 24, 30, spec.accent);
      // Broad waist sash + hanging ribbon
      c.fillRect(10, 29, 12, 3, spec.trimMid);
      c.hline(10, 21, 29, spec.trimHi);
      c.hline(10, 21, 31, spec.trimDark);
      c.fillRect(14, 29, 4, 3, spec.accent);
      // Flowing split coat tails (down to y 39)
      c.fillRect(9, 32, 6, 7, spec.mid);
      c.vline(9, 32, 38, spec.trimHi);
      c.vline(14, 32, 38, spec.dark);
      c.hline(9, 14, 38, spec.accent);
      c.fillRect(17, 32, 6, 7, spec.mid);
      c.vline(22, 32, 38, spec.trimHi);
      c.vline(17, 32, 38, spec.dark);
      c.hline(17, 22, 38, spec.accent);
      // Center hanging silk panel
      c.fillRect(15, 32, 2, 6, spec.trimDark);
      c.set(15, 37, spec.accent);
      c.set(16, 37, spec.accent);
      if (spec.hasGoldTrim) {
        c.hline(10, 14, 37, _bronzeHi);
        c.hline(17, 21, 37, _bronzeHi);
      }

    case ArmorStyle.metalPlate:
      // Sculpted steel/bronze pauldrons, cuirass, heart-mirror & tassets
      c.fillRect(10, 22, 12, 10, spec.mid);
      c.fillRect(10, 22, 2, 10, spec.dark);
      c.fillRect(20, 22, 2, 10, spec.dark);
      c.fillRect(12, 23, 8, 5, spec.hi);
      // Collar gorget
      c.fillRect(11, 21, 10, 2, spec.trimMid);
      c.hline(12, 19, 21, spec.trimHi);
      // Sculpted pauldrons
      c.fillRect(6, 21, 4, 5, spec.mid);
      c.hline(6, 9, 21, spec.hi);
      c.hline(6, 9, 25, spec.trimMid);
      c.vline(6, 22, 25, spec.dark);
      c.fillRect(22, 21, 4, 5, spec.mid);
      c.hline(22, 25, 21, spec.hi);
      c.hline(22, 25, 25, spec.trimMid);
      c.vline(25, 22, 25, spec.dark);
      if (spec.hasShoulderSpikes) {
        c.set(5, 21, spec.trimHi);
        c.set(5, 22, spec.trimMid);
        c.set(26, 21, spec.trimHi);
        c.set(26, 22, spec.trimMid);
      }
      // Heart-mirror chest plate (ho tam kinh)
      if (spec.hasMirror) {
        c.fillRect(14, 24, 4, 4, spec.trimMid);
        c.fillRect(15, 25, 2, 2, spec.accent);
        c.set(14, 24, spec.trimHi);
      } else {
        c.vline(15, 23, 29, spec.dark);
        c.vline(16, 23, 29, spec.hi);
        c.hline(11, 20, 26, spec.dark);
      }
      // Gauntlets / vambraces
      c.fillRect(7, 26, 3, 5, spec.dark);
      c.fillRect(7, 27, 3, 4, spec.mid);
      c.hline(7, 9, 27, spec.hi);
      c.hline(7, 9, 30, spec.trimMid);
      c.fillRect(22, 26, 3, 5, spec.dark);
      c.fillRect(22, 27, 3, 4, spec.mid);
      c.hline(22, 24, 27, spec.hi);
      c.hline(22, 24, 30, spec.trimMid);
      // Heavy plate belt
      c.fillRect(10, 30, 12, 2, spec.trimDark);
      c.fillRect(14, 29, 4, 3, spec.trimHi);
      c.fillRect(15, 30, 2, 1, spec.accent);
      // Layered tassets (lamellar thigh guards)
      c.fillRect(9, 32, 6, 6, spec.mid);
      c.hline(9, 14, 34, spec.dark);
      c.hline(9, 14, 36, spec.dark);
      c.hline(9, 14, 37, spec.trimMid);
      c.vline(10, 32, 36, spec.hi);
      c.fillRect(17, 32, 6, 6, spec.mid);
      c.hline(17, 22, 34, spec.dark);
      c.hline(17, 22, 36, spec.dark);
      c.hline(17, 22, 37, spec.trimMid);
      c.vline(21, 32, 36, spec.hi);
      // Center waist plate
      c.fillRect(15, 32, 2, 5, spec.trimDark);
      c.set(15, 34, spec.accent);
      // Greaves shine
      c.fillRect(11, 39, 3, 3, spec.mid);
      c.vline(11, 39, 41, spec.hi);
      c.fillRect(18, 39, 3, 3, spec.mid);
      c.vline(20, 39, 41, spec.hi);
      if (spec.hasGoldTrim) {
        c.hline(10, 21, 22, _bronzeHi);
        c.hline(9, 14, 37, _bronzeHi);
        c.hline(17, 22, 37, _bronzeHi);
      }
  }

  final out = inhale ? c.shiftUpperBodyUpOne(32) : c;
  out.addOutline(_ink);
  return out;
}

// ---------------------------------------------------------------------------
// Weapon Overlay Sprite (32x48, f0 neutral + f1 inhale)
// Held on viewer's left hand (x 7..9, y 32..34), angled clearly away from head.
// ---------------------------------------------------------------------------

PixelCanvas _buildWeaponFrame(WeaponSpec spec, {required bool inhale}) {
  final c = PixelCanvas(_heroW, _heroH);

  switch (spec.style) {
    case WeaponStyle.shortDao:
      // Short curved hunting/river blade rising diagonally behind left shoulder
      // Grip at (7, 33) -> pommel (8, 35)
      c.line(8, 34, 7, 31, spec.hiltMid);
      c.set(8, 35, spec.hiltHi);
      c.hline(5, 8, 30, spec.hiltDark);
      c.hline(5, 7, 29, spec.hiltHi);
      // Curved short blade (y 19..29, x 3..6)
      for (var i = 0; i <= 10; i++) {
        final y = 29 - i;
        final x = 6 - (i * 0.25).round();
        c.set(x, y, spec.bladeDark);
        c.set(x - 1, y, spec.bladeMid);
        if (i >= 2) {
          c.set(x - 2, y, spec.bladeHi);
        }
      }
      c.set(3, 18, spec.bladeHi);

    case WeaponStyle.dualDagger:
      // Twin short daggers held in BOTH hands pointing down-outward/upward
      void drawDagger(int hx, int hy, int dir) {
        c.set(hx, hy - 1, spec.hiltHi);
        c.set(hx, hy, spec.hiltMid);
        c.hline(hx - 1, hx + 1, hy + 1, spec.hiltDark);
        for (var i = 1; i <= 8; i++) {
          final px = hx + dir * ((i * 0.55).round());
          final py = hy + 1 + i;
          c.set(px, py, spec.bladeMid);
          c.set(px - dir, py, spec.bladeHi);
          c.set(px, py - 1, spec.bladeDark);
        }
      }
      drawDagger(7, 32, -1);
      drawDagger(24, 32, 1);

    case WeaponStyle.ironStaff:
      // Bold vertical iron staff on viewer's left side (x 5..6, y 4..43)
      for (var y = 4; y <= 43; y++) {
        c.set(5, y, spec.bladeDark);
        c.set(6, y, spec.bladeMid);
        if (y % 6 == 0) {
          c.set(5, y, spec.hiltHi);
          c.set(6, y, spec.hiltHi);
        }
      }
      // Metal end caps
      c.fillRect(5, 3, 2, 2, spec.hiltHi);
      c.fillRect(5, 42, 2, 2, spec.hiltHi);
      // Grip wrap around hand height (y 30..34)
      c.fillRect(5, 30, 2, 5, spec.hiltDark);
      c.set(6, 31, spec.hiltMid);
      c.set(6, 33, spec.hiltMid);

    case WeaponStyle.sword:
      // Classic straight martial sword held upright-diagonal behind left side
      final widthExtra = spec.broader ? 1 : 0;
      // Pommel + grip + tassel
      c.set(7, 36, spec.hiltHi);
      c.vline(7, 32, 35, spec.hiltMid);
      if (spec.tassel != null) {
        c.line(7, 37, 6, 40, spec.tassel!);
        c.set(5, 41, spec.tassel!);
      }
      // Crossguard
      c.hline(4, 9, 30, spec.hiltDark);
      c.hline(4, 9, 31, spec.hiltHi);
      c.set(6, 30, spec.hiltHi);
      // Straight blade rising from y 29 up to y 8 (or y 6)
      for (var i = 0; i <= 21; i++) {
        final y = 29 - i;
        final cx = 6 - (i * 0.14).round();
        c.set(cx, y, spec.bladeDark);
        c.set(cx - 1, y, spec.bladeMid);
        if (widthExtra > 0) {
          c.set(cx + 1, y, spec.bladeDark);
        }
        if (i >= 1 && i <= 19) {
          c.set(cx - 1, y, spec.bladeHi);
        }
      }
      // Tapered tip
      c.set(3, 7, spec.bladeHi);
      c.set(2, 6, spec.bladeHi);

    case WeaponStyle.heavyDao:
      // Smooth wide curved broadsaber rising cleanly beside left shoulder (1px outline margin)
      c.set(8, 36, spec.hiltHi);
      c.set(7, 36, spec.hiltDark);
      c.vline(7, 32, 35, spec.hiltMid);
      if (spec.tassel != null) {
        c.line(8, 37, 9, 40, spec.tassel!);
      }
      // Guard
      c.fillRect(4, 29, 5, 2, spec.hiltDark);
      c.hline(4, 8, 29, spec.hiltHi);
      // Clean sweeping blade curve (y 7..28, spine on right, sharp edge on left)
      const spineX = <int>[
        6, 6, 6, 6, 6, 6, 6, 6, 5, 5, 5, 5, 5, 4, 4, 4, 4, 3, 3, 3, 2, 2,
      ];
      for (var i = 0; i < spineX.length; i++) {
        final y = 28 - i;
        final sx = spineX[i];
        final w = i < 4 ? 2 : (i < 16 ? 3 : (i < 19 ? 2 : 1));
        c.set(sx, y, spec.bladeDark);
        if (w >= 2) {
          c.set(sx - 1, y, spec.bladeMid);
        }
        if (w >= 3) {
          c.set(sx - 2, y, spec.bladeHi);
        }
        if (i == spineX.length - 1) {
          c.set(sx, y, spec.bladeHi);
        }
      }

    case WeaponStyle.halberd:
      // Tall martial halberd (trong kich): dark shaft + spear head + crescent blade
      for (var y = 6; y <= 43; y++) {
        c.set(5, y, spec.hiltDark);
        c.set(6, y, spec.hiltMid);
      }
      c.fillRect(5, 42, 2, 2, spec.hiltHi);
      // Collar + red tassel under head
      c.fillRect(4, 15, 4, 2, spec.hiltHi);
      if (spec.tassel != null) {
        c.line(4, 17, 2, 21, spec.tassel!);
        c.line(3, 17, 2, 20, spec.tassel!);
      }
      // Tapered spear tip (y 2..14)
      c.vline(5, 2, 14, spec.bladeHi);
      c.vline(6, 5, 14, spec.bladeMid);
      c.set(5, 1, spec.bladeHi);
      c.set(4, 10, spec.bladeHi);
      c.set(4, 11, spec.bladeHi);
      c.set(4, 12, spec.bladeMid);
      c.set(4, 13, spec.bladeDark);
      // Crescent side blade (x 1..4, y 9..15)
      c.line(4, 11, 2, 9, spec.bladeHi);
      c.line(1, 10, 1, 14, spec.bladeHi);
      c.line(2, 14, 4, 15, spec.bladeMid);
      c.fillRect(2, 10, 2, 4, spec.bladeMid);
      c.set(3, 12, spec.bladeDark);
  }

  final out = inhale ? c.shiftVertical(-1) : c;
  out.addOutline(_ink);
  return out;
}

// ---------------------------------------------------------------------------
// Atmospheric Thuy Mac Stage Backdrop (96x128)
// ---------------------------------------------------------------------------

PixelCanvas _buildStageBackdrop() {
  final c = PixelCanvas(_stageW, _stageH);
  final rng = math.Random(4207);

  // Sky / fog vertical ink gradient inside archway
  for (var y = 0; y < _stageH; y++) {
    final t = y / _stageH;
    final col = const Rgba(20, 24, 27).lerp(const Rgba(52, 47, 40), t * 0.85);
    c.hline(0, _stageW - 1, y, col);
  }

  // Distant misty mountain ridges visible inside arch
  for (var x = 0; x < _stageW; x++) {
    final h1 = (58 + math.sin(x * 0.08) * 10 + math.cos(x * 0.04) * 6).round();
    for (var y = h1; y < 96; y++) {
      c.set(x, y, const Rgba(28, 33, 35));
    }
    final h2 = (70 + math.sin(x * 0.12 + 1.2) * 7 + math.cos(x * 0.05) * 4).round();
    for (var y = h2; y < 96; y++) {
      c.set(x, y, const Rgba(38, 37, 34));
    }
  }

  // Subtle moonlight mist glow behind central archway opening (separates black hair cleanly)
  for (var y = 20; y < 96; y++) {
    for (var x = 20; x < 76; x++) {
      final dx = (x - 48) / 29.0;
      final dy = (y - 54) / 38.0;
      final dist = math.sqrt(dx * dx + dy * dy);
      if (dist < 1.0) {
        final alpha = ((1.0 - dist) * 112).round();
        c.set(x, y, Rgba(158, 146, 126, alpha));
      }
    }
  }

  // Subtle bamboo stalks on inner edges of arch opening
  for (final bx in <int>[25, 29, 67, 71]) {
    for (var y = 48; y < 94; y++) {
      c.set(bx, y, const Rgba(22, 30, 29, 175));
      if (y % 9 == 0) {
        c.hline(bx - 2, bx + 2, y, const Rgba(30, 42, 40, 140));
      }
    }
  }

  // Courtyard flagstone floor (y 94..127)
  for (var y = 94; y < _stageH; y++) {
    final t = (y - 94) / (_stageH - 94);
    final base = const Rgba(46, 41, 35).lerp(const Rgba(24, 22, 20), t);
    c.hline(0, _stageW - 1, y, base);
  }
  // Stone tile perspective lines
  for (final rowY in <int>[98, 104, 111, 119]) {
    c.hline(0, _stageW - 1, rowY, const Rgba(22, 20, 18));
    c.hline(0, _stageW - 1, rowY + 1, const Rgba(66, 58, 48, 90));
  }
  for (var i = -3; i <= 3; i++) {
    final topX = 48 + i * 10;
    final botX = 48 + i * 21;
    c.line(topX, 94, botX, 127, const Rgba(22, 20, 18, 180));
  }

  // Soft stage carpet/circle directly beneath hero feet (x 48, y 106)
  c.ellipse(48, 106, 22, 6, const Rgba(68, 59, 46, 120));
  c.ellipse(48, 106, 18, 4.5, const Rgba(84, 71, 52, 110));

  // Ancient stone archway framing left, right, and top
  final stoneDark = const Rgba(22, 22, 24);
  final stoneMid = const Rgba(38, 36, 33);
  final stoneHi = const Rgba(60, 54, 46);
  final stoneTrim = const Rgba(86, 72, 52);

  // Fill outer wall around central arch cutout (arch opening x 20..75, y 28..95)
  for (var y = 0; y < 96; y++) {
    for (var x = 0; x < _stageW; x++) {
      final inRectOpening = x >= 21 && x <= 74 && y >= 48 && y <= 95;
      final dx = (x - 47.5) / 27.0;
      final dy = (y - 48.0) / 26.0;
      final inArchTop = y < 48 && (dx * dx + dy * dy) <= 1.0;
      if (inRectOpening || inArchTop) {
        continue;
      }
      final brickRow = y ~/ 8;
      final brickOffset = (brickRow % 2) * 6;
      final isMortar = (y % 8 == 0) || ((x + brickOffset) % 12 == 0);
      if (isMortar) {
        c.set(x, y, stoneDark);
      } else {
        final noise = rng.nextInt(3);
        c.set(x, y, noise == 0 ? stoneHi : (noise == 1 ? stoneMid : stoneMid.lerp(stoneDark, 0.35)));
      }
    }
  }

  // Sculpted dark bronze/stone arch rim
  for (var deg = 0; deg <= 180; deg += 1) {
    final rad = deg * math.pi / 180.0;
    final x = (47.5 + math.cos(rad) * 27.5).round();
    final y = (48.0 - math.sin(rad) * 26.5).round();
    c.fillRect(x - 1, y - 1, 3, 2, stoneTrim);
    c.set(x, y - 1, stoneHi);
  }
  c.vline(19, 48, 95, stoneDark);
  c.vline(20, 48, 95, stoneTrim);
  c.vline(75, 48, 95, stoneTrim);
  c.vline(76, 48, 95, stoneDark);

  // Wooden pillar accents & warm dim lanterns at left/right sides
  for (final lx in <int>[11, 84]) {
    c.fillRect(lx - 1, 46, 3, 48, const Rgba(34, 26, 20));
    c.vline(lx, 46, 93, const Rgba(56, 44, 34));
    // Soft lantern glow
    for (var dy = -9; dy <= 9; dy++) {
      for (var dx = -9; dx <= 9; dx++) {
        final dist = math.sqrt(dx * dx + dy * dy);
        if (dist <= 9.0) {
          final a = ((1.0 - dist / 9.0) * 65).round();
          c.set(lx + dx, 54 + dy, Rgba(200, 145, 76, a));
        }
      }
    }
    c.fillRect(lx - 1, 52, 3, 4, const Rgba(214, 166, 94));
    c.set(lx, 53, const Rgba(246, 224, 174));
    c.hline(lx - 2, lx + 2, 51, stoneDark);
    c.hline(lx - 2, lx + 2, 56, stoneDark);
  }

  // Subtle floating dust motes / mist specks
  for (var i = 0; i < 18; i++) {
    final mx = 22 + rng.nextInt(52);
    final my = 24 + rng.nextInt(64);
    c.set(mx, my, Rgba(234, 224, 213, 60 + rng.nextInt(80)));
  }

  // Dark vignette along edges so flanking equipment columns pop sharply
  for (var y = 0; y < _stageH; y++) {
    for (var x = 0; x < _stageW; x++) {
      final edgeX = math.min(x, _stageW - 1 - x) / 14.0;
      final edgeY = math.min(y, _stageH - 1 - y) / 14.0;
      final edge = math.min(edgeX, edgeY).clamp(0.0, 1.0);
      if (edge < 1.0) {
        c.set(x, y, _ink.withAlpha(((1.0 - edge) * 145).round()));
      }
    }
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
      // Tunic icon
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
      // Hide armor with fur shoulders
      c.fillRect(6, 6, 12, 12, spec.mid);
      c.fillRect(4, 5, 16, 3, spec.trimMid);
      c.hline(5, 18, 5, spec.trimHi);
      c.fillRect(9, 8, 6, 4, spec.hi);
      c.fillRect(7, 13, 10, 2, spec.trimDark);
      c.fillRect(10, 13, 4, 2, spec.accent);
      c.hline(6, 17, 17, spec.trimMid);
    case ArmorStyle.martialRobe:
      // Robe icon with flowing coat tails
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
      // Breastplate + pauldrons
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
      // Spear tip
      c.line(17, 6, 21, 2, spec.bladeHi);
      c.line(18, 7, 21, 4, spec.bladeMid);
      // Crescent side blade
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
  const scale = 3;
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
    <Object?>[_armors[0], _weapons[0], 0, true],
    <Object?>[_armors[3], _weapons[3], 1, true],
    <Object?>[_armors[9], _weapons[9], 2, true],
    <Object?>[_armors[14], _weapons[14], 0, false],
  ];
  const cols = 4;
  final rows = (combos.length / cols).ceil();
  final iconStripH = 2 * (_iconSize * 2 + 8) + 20;
  final sheetW = cols * cellW + 16;
  final sheetH = rows * cellH + iconStripH + 24;

  final sheet = PixelCanvas(sheetW, sheetH);
  sheet.fillRect(0, 0, sheetW, sheetH, Rgba.hex(0xFF121417));

  final stage = _buildStageBackdrop();
  for (var i = 0; i < combos.length; i++) {
    final col = i % cols;
    final row = i ~/ cols;
    final bx = 8 + col * cellW;
    final by = 8 + row * cellH;
    // Draw cropped backdrop region behind each hero preview
    for (var py = 0; py < _heroH * scale; py++) {
      for (var px = 0; px < _heroW * scale; px++) {
        final sx = (px / (_heroW * scale) * _stageW).floor();
        final sy = (py / (_heroH * scale) * _stageH).floor();
        sheet.set(bx + 8 + px, by + 10 + py, stage.get(sx, sy));
      }
    }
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
    // Cell border
    sheet.hline(bx + 7, bx + 8 + _heroW * scale, by + 9, _bronzeMid);
    sheet.hline(bx + 7, bx + 8 + _heroW * scale, by + 10 + _heroH * scale, _bronzeMid);
    sheet.vline(bx + 7, by + 9, by + 10 + _heroH * scale, _bronzeMid);
    sheet.vline(bx + 8 + _heroW * scale, by + 9, by + 10 + _heroH * scale, _bronzeMid);
  }

  // Bottom icon strip (sample weapons, armors, accessories at 2x)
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
    'Generated $count pixel PNG assets in $heroDir${skipBackdrop ? ' [skip-backdrop]' : ''}.',
  );

  final previewIdx = args.indexOf('--preview');
  if (previewIdx >= 0 && previewIdx + 1 < args.length) {
    _writePreviewSheet(args[previewIdx + 1]);
  }
}
