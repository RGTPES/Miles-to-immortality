import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

// Pure-Dart pixel art generator for Region 1 Hex World Map ("Thủy Mặc Cổ Phong").
// Produces:
// - assets/images/world/terrain_<name>.png (64x72 pointy-top hex tile with 2.5D bevel)
// - assets/images/world/prop_<name>.png (48x48 transparent Eastern prop overlay)
// - assets/images/world/poi_<name>.png (24x24 transparent POI bubble icon)
// Optional: --preview <output.png> writes a nearest-neighbor contact sheet.

const int _tileW = 64;
const int _tileH = 72;
const int _hexTopH = 56;
const int _propSize = 48;

// Thủy Mặc Cổ Phong palette
final _Rgba _ink = _Rgba.hex(0xFF121417);
final _Rgba _bronzeDark = _Rgba.hex(0xFF5D4B30);
final _Rgba _bronze = _Rgba.hex(0xFF8C734B);
final _Rgba _bronzeHi = _Rgba.hex(0xFFC2A36B);
final _Rgba _gold = _Rgba.hex(0xFFE9C46A);
final _Rgba _jadeDark = _Rgba.hex(0xFF236E6A);
final _Rgba _jade = _Rgba.hex(0xFF3AAFA9);
final _Rgba _jadeHi = _Rgba.hex(0xFF7AD6CF);
final _Rgba _cinnabarDark = _Rgba.hex(0xFF7D2919);
final _Rgba _cinnabar = _Rgba.hex(0xFFC84B31);
final _Rgba _cinnabarHi = _Rgba.hex(0xFFE37258);
final _Rgba _parchment = _Rgba.hex(0xFFEAE0D5);
final _Rgba _parchmentDim = _Rgba.hex(0xFFC6BAA8);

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

  _Rgba shift(int delta) => _Rgba(
        (r + delta).clamp(0, 255),
        (g + delta).clamp(0, 255),
        (b + delta).clamp(0, 255),
        a,
      );

  _Rgba mix(_Rgba other, double t) => _Rgba(
        (r + (other.r - r) * t).round().clamp(0, 255),
        (g + (other.g - g) * t).round().clamp(0, 255),
        (b + (other.b - b) * t).round().clamp(0, 255),
        (a + (other.a - a) * t).round().clamp(0, 255),
      );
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
    } else {
      final sa = c.a / 255.0;
      final da = pixels[i + 3] / 255.0;
      final outA = sa + da * (1 - sa);
      pixels[i] = ((c.r * sa + pixels[i] * da * (1 - sa)) / outA).round();
      pixels[i + 1] = ((c.g * sa + pixels[i + 1] * da * (1 - sa)) / outA).round();
      pixels[i + 2] = ((c.b * sa + pixels[i + 2] * da * (1 - sa)) / outA).round();
      pixels[i + 3] = (outA * 255).round();
    }
  }

  void rect(int x, int y, int w, int h, _Rgba c) {
    for (var py = y; py < y + h; py++) {
      for (var px = x; px < x + w; px++) {
        set(px, py, c);
      }
    }
  }

  void circleSmooth(double cx, double cy, double r, _Rgba c) {
    final r2 = r * r;
    for (var py = (cy - r - 1).floor(); py <= (cy + r + 1).ceil(); py++) {
      for (var px = (cx - r - 1).floor(); px <= (cx + r + 1).ceil(); px++) {
        final dx = (px + 0.5) - cx;
        final dy = (py + 0.5) - cy;
        if (dx * dx + dy * dy <= r2) {
          set(px, py, c);
        }
      }
    }
  }

  void circle(int cx, int cy, int r, _Rgba c) {
    for (var py = cy - r; py <= cy + r; py++) {
      for (var px = cx - r; px <= cx + r; px++) {
        final dx = px - cx;
        final dy = py - cy;
        if (dx * dx + dy * dy <= r * r) {
          set(px, py, c);
        }
      }
    }
  }

  void blit(_Canvas src, int ox, int oy, {int scale = 1}) {
    for (var y = 0; y < src.height; y++) {
      for (var x = 0; x < src.width; x++) {
        final i = (y * src.width + x) * 4;
        if (src.pixels[i + 3] == 0) continue;
        final c = _Rgba(
          src.pixels[i],
          src.pixels[i + 1],
          src.pixels[i + 2],
          src.pixels[i + 3],
        );
        for (var sy = 0; sy < scale; sy++) {
          for (var sx = 0; sx < scale; sx++) {
            set(ox + x * scale + sx, oy + y * scale + sy, c);
          }
        }
      }
    }
  }

  void outline(_Rgba borderColor) {
    final copy = Uint8List.fromList(pixels);
    for (var y = 1; y < height - 1; y++) {
      for (var x = 1; x < width - 1; x++) {
        final i = (y * width + x) * 4;
        if (copy[i + 3] != 0) continue;
        final hasOpaqueNeighbor = copy[((y - 1) * width + x) * 4 + 3] > 180 ||
            copy[((y + 1) * width + x) * 4 + 3] > 180 ||
            copy[(y * width + (x - 1)) * 4 + 3] > 180 ||
            copy[(y * width + (x + 1)) * 4 + 3] > 180;
        if (hasOpaqueNeighbor) {
          set(x, y, borderColor);
        }
      }
    }
  }
}

bool _inPointyHex(double px, double py, double cx, double cy, double hw, double hh) {
  final dx = (px - cx).abs() / hw;
  final dy = (py - cy).abs() / hh;
  if (dx > 1.0 || dy > 1.0) return false;
  return dy <= 1.0 - 0.5 * dx;
}

int _hash(int x, int y, int seed) {
  var h = x * 374761393 + y * 668265263 + seed * 1442695041;
  h = (h ^ (h >> 13)) * 1274126177;
  return (h ^ (h >> 16)) & 0x7FFFFFFF;
}

_Canvas _makeHexTile({
  required _Rgba topBase,
  required _Rgba rimColor,
  required _Rgba borderColor,
  required int seed,
  bool isWater = false,
  bool isMist = false,
  bool isMountain = false,
  bool isBridge = false,
  bool isPaved = false,
  bool hasPathTint = false,
  bool hasGrassBlades = false,
  bool hasBambooHint = false,
  bool hasForestHint = false,
}) {
  final c = _Canvas(_tileW, _tileH);
  const cx = _tileW / 2.0;
  const cy = _hexTopH / 2.0;
  const hw = _tileW / 2.0 - 1.0;
  const hh = _hexTopH / 2.0 - 1.0;
  const depth = _tileH - _hexTopH - 2;

  // 1. Extruded 2.5D bottom skirt bevel
  for (var y = 0; y < _tileH; y++) {
    for (var x = 0; x < _tileW; x++) {
      final inTop = _inPointyHex(x + 0.5, y + 0.5, cx, cy, hw, hh);
      if (inTop) continue;
      for (var d = 1; d <= depth; d++) {
        if (_inPointyHex(x + 0.5, y + 0.5 - d, cx, cy, hw, hh)) {
          final shade = d > depth - 2 ? -18 : (d > depth ~/ 2 ? -8 : 0);
          final n = (_hash(x, y, seed + 17) % 9) - 4;
          c.set(x, y, rimColor.shift(shade + (n ~/ 2)));
          break;
        }
      }
    }
  }

  // 2. Top hex face with watercolor pixel dithering
  for (var y = 0; y < _hexTopH; y++) {
    for (var x = 0; x < _tileW; x++) {
      if (!_inPointyHex(x + 0.5, y + 0.5, cx, cy, hw, hh)) continue;
      final isEdge = !_inPointyHex(x + 0.5, y - 0.5, cx, cy, hw, hh) ||
          !_inPointyHex(x + 0.5, y + 1.5, cx, cy, hw, hh) ||
          !_inPointyHex(x - 0.5, y + 0.5, cx, cy, hw, hh) ||
          !_inPointyHex(x + 1.5, y + 0.5, cx, cy, hw, hh);
      if (isEdge) {
        c.set(x, y, borderColor);
        continue;
      }

      final n = _hash(x, y, seed) % 100;
      var col = topBase;
      if (n < 22) {
        col = col.shift(-9);
      } else if (n > 80) {
        col = col.shift(8);
      }

      if (isWater) {
        final ripple = ((x + y * 2) % 14 == 0 && (y % 7 < 3));
        if (ripple) {
          col = col.mix(_Rgba.hex(0xFF9BE4DF), 0.55);
        }
        if ((x - cx).abs() < 18 && (y - cy).abs() < 14 && (x + y * 3) % 19 == 0) {
          col = col.shift(18);
        }
      } else if (isMist) {
        final wave = math.sin(y * 0.34 + math.sin(x * 0.14) * 1.6);
        final band = (x * 0.08 + y * 0.25).sinClamped;
        if (wave > 0.35 || (band > 0.65 && y < 38)) {
          col = col.mix(_parchment, 0.52);
        } else if (wave < -0.45) {
          col = col.mix(_Rgba.hex(0xFF7B8B94), 0.42);
        } else {
          col = col.mix(_Rgba.hex(0xFF9EB0B8), 0.28);
        }
      } else if (isPaved) {
        final grout = (y % 9 == 0) || (((y ~/ 9).isEven ? x : x + 6) % 12 == 0);
        if (grout) col = col.shift(-22);
      } else if (hasPathTint) {
        if (n % 7 == 0) col = col.mix(_bronzeDark, 0.28);
      } else if (isBridge) {
        final plank = y % 5 == 0;
        col = plank ? col.shift(-28) : (y % 5 == 1 ? col.shift(10) : col);
      } else if (isMountain) {
        final p1 = (x - (cx - 4)).abs() * 0.95 + (y - (cy - 6)).abs() * 1.2;
        final p2 = (x - (cx + 9)).abs() * 1.05 + (y - (cy + 1)).abs() * 1.25;
        if (p1 < 7) {
          col = _parchmentDim.mix(col, 0.28);
        } else if (p1 < 18) {
          col = x < (cx - 4) ? col.shift(16) : col.shift(-20);
        } else if (p2 < 6) {
          col = _parchmentDim.mix(col, 0.45);
        } else if (p2 < 14) {
          col = x < (cx + 9) ? col.shift(10) : col.shift(-22);
        }
      }

      c.set(x, y, col);
    }
  }

  // 3. Subtle surface detail motifs
  if (hasGrassBlades) {
    final bladeDark = topBase.shift(-24);
    final bladeHi = topBase.shift(22);
    for (var i = 0; i < 8; i++) {
      final bx = 14 + (_hash(i, 1, seed) % 36);
      final by = 14 + (_hash(i, 2, seed) % 28);
      c.set(bx, by, bladeDark);
      c.set(bx, by - 1, bladeHi);
      c.set(bx + 1, by, bladeHi);
    }
  }
  if (hasBambooHint) {
    final bCol = _Rgba.hex(0xFF4F8762);
    for (var i = 0; i < 5; i++) {
      final bx = 14 + (_hash(i, 5, seed) % 36);
      final by = 12 + (_hash(i, 7, seed) % 30);
      c.rect(bx, by, 2, 4, bCol);
      c.set(bx - 1, by + 1, bCol.shift(18));
    }
  }
  if (hasForestHint) {
    final leafDark = _Rgba.hex(0xFF284232);
    final leafHi = _Rgba.hex(0xFF4B704D);
    for (var i = 0; i < 7; i++) {
      final bx = 14 + (_hash(i, 9, seed) % 36);
      final by = 12 + (_hash(i, 11, seed) % 28);
      c.circle(bx, by, 2, leafDark);
      c.set(bx - 1, by - 1, leafHi);
    }
  }

  if (isBridge) {
    // Timber side rails hinting at Eastern wooden bridge
    c.rect(10, 18, 44, 3, _bronzeDark);
    c.rect(10, 36, 44, 3, _bronzeDark);
    c.rect(10, 18, 44, 1, _bronzeHi);
    c.rect(10, 36, 44, 1, _bronzeHi);
  }

  return c;
}

_Canvas _makePropPineTree() {
  final c = _Canvas(_propSize, _propSize);
  c.rect(22, 30, 4, 14, _Rgba.hex(0xFF4A3424));
  c.rect(22, 30, 1, 14, _Rgba.hex(0xFF6B4D36));
  c.circle(24, 24, 10, _Rgba.hex(0xFF223C2F));
  c.circle(18, 26, 7, _Rgba.hex(0xFF2B4D3B));
  c.circle(30, 26, 7, _Rgba.hex(0xFF1B3025));
  c.circle(24, 16, 8, _Rgba.hex(0xFF355F48));
  c.circle(22, 13, 4, _Rgba.hex(0xFF4C8061));
  c.outline(_ink);
  return c;
}

_Canvas _makePropBamboo() {
  final c = _Canvas(_propSize, _propSize);
  final stalks = <int>[16, 23, 30];
  for (var i = 0; i < stalks.length; i++) {
    final sx = stalks[i];
    final top = 8 + i * 3;
    for (var y = top; y < 43; y++) {
      final isNode = y % 6 == 0;
      c.rect(sx, y, 2, 1, isNode ? _Rgba.hex(0xFF9AC98E) : _Rgba.hex(0xFF487A50));
    }
    c.rect(sx + 2, top + 2, 5, 2, _Rgba.hex(0xFF5D9963));
    c.rect(sx - 4, top + 6, 4, 2, _Rgba.hex(0xFF3F6E47));
    c.rect(sx + 2, top + 12, 4, 2, _Rgba.hex(0xFF6FAB70));
  }
  c.outline(_ink);
  return c;
}

_Canvas _makePropHouseThatch() {
  final c = _Canvas(_propSize, _propSize);
  // Mud-plaster walls
  c.rect(12, 24, 24, 18, _Rgba.hex(0xFFCBBBA0));
  c.rect(12, 24, 6, 18, _Rgba.hex(0xFFA8987E));
  c.rect(21, 30, 6, 12, _Rgba.hex(0xFF4F3824));
  // Timber beams
  c.rect(12, 24, 24, 2, _bronzeDark);
  // Warm golden thatch roof with curved eaves
  for (var row = 0; row < 12; row++) {
    final span = 12 + row * 2;
    final x = 24 - span ~/ 2;
    final col = row % 2 == 0 ? _Rgba.hex(0xFFB59457) : _Rgba.hex(0xFF967841);
    c.rect(x, 14 + row, span, 1, col);
  }
  c.rect(16, 13, 16, 2, _gold);
  c.outline(_ink);
  return c;
}

_Canvas _makePropHouseTile() {
  final c = _Canvas(_propSize, _propSize);
  // Eastern stone/timber manor with curved grey-blue âm-dương roof
  c.rect(10, 24, 28, 19, _parchmentDim);
  c.rect(10, 24, 28, 3, _cinnabarDark);
  c.rect(14, 24, 2, 19, _cinnabarDark);
  c.rect(32, 24, 2, 19, _cinnabarDark);
  c.rect(20, 30, 8, 13, _Rgba.hex(0xFF3E2A20));
  c.rect(23, 30, 2, 13, _bronze);
  for (var row = 0; row < 13; row++) {
    final extra = row > 9 ? (row - 9) * 3 : 0;
    final span = 14 + row * 2 + extra;
    final x = (24 - span ~/ 2).clamp(2, 46);
    final col = row % 2 == 0 ? _Rgba.hex(0xFF3E4B52) : _Rgba.hex(0xFF2B353A);
    c.rect(x, 12 + row, math.min(span, _propSize - x - 1), 1, col);
  }
  c.rect(14, 11, 20, 2, _bronzeHi);
  c.rect(23, 9, 2, 3, _gold);
  c.outline(_ink);
  return c;
}

_Canvas _makePropLantern() {
  final c = _Canvas(_propSize, _propSize);
  c.rect(22, 18, 4, 25, _Rgba.hex(0xFF6B655D));
  c.rect(18, 40, 12, 4, _Rgba.hex(0xFF524D47));
  c.rect(17, 13, 14, 4, _Rgba.hex(0xFF7D766D));
  c.rect(19, 17, 10, 6, _gold);
  c.rect(21, 18, 6, 4, _Rgba.hex(0xFFFFEAB0));
  c.rect(19, 23, 10, 2, _Rgba.hex(0xFF524D47));
  c.outline(_ink);
  return c;
}

_Canvas _makePropRock() {
  final c = _Canvas(_propSize, _propSize);
  c.circle(22, 32, 9, _Rgba.hex(0xFF595D5F));
  c.circle(30, 34, 7, _Rgba.hex(0xFF43474A));
  c.circle(20, 28, 5, _Rgba.hex(0xFF7D8285));
  c.outline(_ink);
  return c;
}

_Canvas _makePropGateWood() {
  final c = _Canvas(_propSize, _propSize);
  c.rect(11, 14, 4, 30, _Rgba.hex(0xFF5C3B24));
  c.rect(33, 14, 4, 30, _Rgba.hex(0xFF5C3B24));
  c.rect(6, 13, 36, 4, _Rgba.hex(0xFF734A2E));
  c.rect(9, 19, 30, 3, _bronze);
  c.rect(18, 12, 12, 4, _cinnabarDark);
  c.outline(_ink);
  return c;
}

_Canvas _makePropGateStone() {
  final c = _Canvas(_propSize, _propSize);
  c.rect(9, 13, 7, 31, _Rgba.hex(0xFF696762));
  c.rect(32, 13, 7, 31, _Rgba.hex(0xFF696762));
  c.rect(5, 11, 38, 6, _Rgba.hex(0xFF84817A));
  c.rect(12, 8, 24, 4, _bronze);
  c.rect(20, 11, 8, 6, _cinnabarDark);
  c.rect(22, 12, 4, 4, _gold);
  c.outline(_ink);
  return c;
}

_Canvas _makePropWell() {
  final c = _Canvas(_propSize, _propSize);
  c.circle(24, 32, 10, _Rgba.hex(0xFF6C6A65));
  c.circle(24, 32, 6, _jadeDark);
  c.circle(23, 31, 3, _jade);
  c.rect(15, 18, 2, 14, _bronzeDark);
  c.rect(31, 18, 2, 14, _bronzeDark);
  c.rect(12, 16, 24, 4, _Rgba.hex(0xFF47545B));
  c.outline(_ink);
  return c;
}

_Canvas _makePropTombPillar() {
  final c = _Canvas(_propSize, _propSize);
  c.rect(18, 12, 12, 32, _Rgba.hex(0xFF4D5156));
  c.rect(20, 14, 4, 28, _Rgba.hex(0xFF6B7077));
  c.rect(16, 10, 16, 3, _bronze);
  c.rect(15, 41, 18, 4, _Rgba.hex(0xFF393C40));
  c.rect(23, 19, 2, 14, _jadeDark);
  c.outline(_ink);
  return c;
}

_Canvas _makePropBridgeRail() {
  final c = _Canvas(_propSize, _propSize);
  c.rect(8, 14, 3, 10, _cinnabarDark);
  c.rect(37, 14, 3, 10, _cinnabarDark);
  c.rect(8, 30, 3, 10, _cinnabarDark);
  c.rect(37, 30, 3, 10, _cinnabarDark);
  c.rect(8, 16, 32, 2, _bronzeHi);
  c.rect(8, 32, 32, 2, _bronzeHi);
  c.outline(_ink);
  return c;
}

_Canvas _makePoiRestHouse() {
  final c = _Canvas(48, 48);
  // Warm Eastern Inn / Khách Điếm with glowing windows, hanging red lantern & inn banner
  c.rect(9, 23, 30, 19, _Rgba.hex(0xFFCBBBA0));
  c.rect(9, 23, 6, 19, _Rgba.hex(0xFFA8987E));
  // Timber beams & pillars
  c.rect(9, 23, 30, 2, _bronzeDark);
  c.rect(12, 23, 2, 19, _cinnabarDark);
  c.rect(34, 23, 2, 19, _cinnabarDark);
  // Doorway + warm glowing windows
  c.rect(21, 29, 7, 13, _Rgba.hex(0xFF473120));
  c.rect(24, 29, 1, 13, _bronze);
  c.rect(14, 28, 5, 6, _gold);
  c.rect(15, 29, 3, 4, _Rgba.hex(0xFFFFF1C2));
  c.rect(30, 28, 4, 6, _gold);
  c.rect(31, 29, 2, 4, _Rgba.hex(0xFFFFF1C2));
  // Curved warm terracotta/bronze tile roof
  for (var row = 0; row < 13; row++) {
    final extra = row > 9 ? (row - 9) * 3 : 0;
    final span = 16 + row * 2 + extra;
    final x = (24 - span ~/ 2).clamp(2, 45);
    final col = row % 2 == 0 ? _Rgba.hex(0xFF8C3B2B) : _Rgba.hex(0xFF69281D);
    c.rect(x, 11 + row, math.min(span, 46 - x), 1, col);
  }
  c.rect(15, 10, 18, 2, _gold);
  // Hanging inn banner + lantern
  c.rect(39, 22, 4, 10, _cinnabar);
  c.rect(40, 24, 2, 6, _gold);
  c.circle(19, 26, 2, _cinnabarHi);
  c.set(19, 26, _gold);
  c.outline(_ink);
  return c;
}

_Canvas _makePoiYQuan() {
  final c = _Canvas(48, 48);
  // Jade-roofed Apothecary Pavilion with medicine gourd & herb tray
  c.rect(10, 24, 28, 18, _parchmentDim);
  c.rect(13, 24, 2, 18, _bronzeDark);
  c.rect(33, 24, 2, 18, _bronzeDark);
  c.rect(20, 30, 8, 12, _Rgba.hex(0xFF3E2E22));
  // Cross pharmacy sign above door
  c.rect(21, 24, 6, 5, _jadeDark);
  c.rect(23, 25, 2, 3, _parchment);
  c.rect(22, 26, 4, 1, _parchment);
  // Curved jade tile roof
  for (var row = 0; row < 12; row++) {
    final extra = row > 8 ? (row - 8) * 3 : 0;
    final span = 16 + row * 2 + extra;
    final x = (24 - span ~/ 2).clamp(2, 45);
    final col = row % 2 == 0 ? _jade : _jadeDark;
    c.rect(x, 12 + row, math.min(span, 46 - x), 1, col);
  }
  c.rect(15, 11, 18, 2, _jadeHi);
  // Hanging medicine gourd
  c.circle(10, 31, 2, _gold);
  c.circle(10, 34, 3, _bronzeHi);
  c.outline(_ink);
  return c;
}

_Canvas _makePoiTiemRen() {
  final c = _Canvas(48, 48);
  // Blacksmith Forge Shed with glowing ember hearth & dark steel anvil
  c.rect(9, 25, 30, 17, _Rgba.hex(0xFF4B4742));
  c.rect(9, 25, 30, 2, _bronzeDark);
  // Chimney on right
  c.rect(30, 8, 7, 16, _Rgba.hex(0xFF3F3D3B));
  c.rect(29, 8, 9, 2, _Rgba.hex(0xFF5D5955));
  // Glowing furnace arch
  c.circle(28, 36, 6, _cinnabarDark);
  c.circle(28, 37, 4, _cinnabar);
  c.circle(28, 38, 2, _gold);
  // Slanted dark slate forge roof
  for (var row = 0; row < 10; row++) {
    final span = 22 + row * 2;
    final x = (22 - span ~/ 2).clamp(3, 44);
    final col = row % 2 == 0 ? _Rgba.hex(0xFF3D342E) : _Rgba.hex(0xFF2B2420);
    c.rect(x, 15 + row, math.min(span, 44 - x), 1, col);
  }
  c.rect(12, 14, 22, 2, _bronze);
  // Iron anvil outside left
  c.rect(11, 35, 9, 3, _Rgba.hex(0xFF8A949E));
  c.rect(13, 38, 5, 4, _Rgba.hex(0xFF52585E));
  c.rect(9, 35, 3, 2, _parchmentDim);
  c.outline(_ink);
  return c;
}

_Canvas _makePoiHiddenShrine() {
  final c = _Canvas(44, 44);
  // Ancient carved stone shrine with subtle jade core
  c.rect(10, 34, 24, 5, _Rgba.hex(0xFF4F5459));
  c.rect(13, 18, 18, 16, _Rgba.hex(0xFF6A7075));
  c.rect(18, 22, 8, 10, _jadeDark);
  c.circle(22, 26, 3, _jade);
  c.set(22, 25, _jadeHi);
  // Tiered stone roof
  c.rect(8, 14, 28, 4, _Rgba.hex(0xFF54595E));
  c.rect(12, 10, 20, 4, _bronzeDark);
  c.rect(18, 7, 8, 3, _bronzeHi);
  c.circle(22, 6, 2, _gold);
  c.outline(_ink);
  return c;
}

_Canvas _makePoiNpc({
  required _Rgba robeDark,
  required _Rgba robe,
  required _Rgba sash,
  required _Rgba hat,
  bool conicalHat = false,
  bool hairBun = false,
}) {
  final c = _Canvas(32, 40);
  // Boots / ground stance
  c.rect(12, 33, 3, 4, _Rgba.hex(0xFF3E2D20));
  c.rect(17, 33, 3, 4, _Rgba.hex(0xFF3E2D20));
  // Lower robe
  c.rect(10, 23, 12, 11, robeDark);
  c.rect(12, 22, 8, 11, robe);
  // Torso + sash
  c.rect(9, 17, 14, 7, robe);
  c.rect(10, 22, 12, 2, sash);
  // Arms
  c.rect(8, 18, 3, 6, robeDark);
  c.rect(21, 18, 3, 6, robeDark);
  c.rect(8, 24, 2, 2, _Rgba.hex(0xFFE3B891));
  c.rect(22, 24, 2, 2, _Rgba.hex(0xFFE3B891));
  // Head
  c.circle(16, 12, 4, _Rgba.hex(0xFFE8C09B));
  c.set(14, 12, _ink);
  c.set(18, 12, _ink);
  c.set(16, 14, _Rgba.hex(0xFFC48C6A));
  if (conicalHat) {
    c.rect(6, 9, 20, 2, hat);
    c.rect(9, 7, 14, 2, hat);
    c.rect(12, 5, 8, 2, _bronzeHi);
    c.rect(15, 4, 2, 1, _gold);
  } else {
    c.rect(12, 7, 8, 3, hat);
    if (hairBun) {
      c.rect(14, 4, 4, 3, hat);
      c.rect(13, 6, 6, 1, sash);
    }
  }
  c.outline(_ink);
  return c;
}

_Canvas _makeBadgeQuestAvailable() {
  final c = _Canvas(16, 16);
  c.circleSmooth(8, 8, 6.2, _ink);
  c.circleSmooth(8, 8, 5.0, _Rgba.hex(0xFF3A2D16));
  c.rect(7, 4, 2, 5, _gold);
  c.rect(7, 10, 2, 2, _gold);
  return c;
}

_Canvas _makeBadgeQuestReady() {
  final c = _Canvas(16, 16);
  c.circleSmooth(8, 8, 6.2, _ink);
  c.circleSmooth(8, 8, 5.0, _jadeDark);
  c.rect(6, 4, 4, 2, _gold);
  c.rect(8, 6, 2, 2, _gold);
  c.rect(7, 8, 2, 2, _gold);
  c.rect(7, 11, 2, 2, _gold);
  return c;
}

_Canvas _makeBadgeBossCrown() {
  final c = _Canvas(18, 12);
  c.rect(3, 7, 12, 3, _cinnabar);
  c.rect(3, 4, 2, 4, _gold);
  c.rect(8, 2, 2, 6, _gold);
  c.rect(13, 4, 2, 4, _gold);
  c.rect(5, 8, 2, 1, _gold);
  c.rect(11, 8, 2, 1, _gold);
  c.outline(_ink);
  return c;
}

Map<String, _Canvas> _buildTerrains() => <String, _Canvas>{
      'terrain_grass': _makeHexTile(
        topBase: _Rgba.hex(0xFF6B8451),
        rimColor: _Rgba.hex(0xFF425232),
        borderColor: _Rgba.hex(0xFF53693D),
        seed: 1,
        hasGrassBlades: true,
      ),
      'terrain_path': _makeHexTile(
        topBase: _Rgba.hex(0xFFA9936D),
        rimColor: _Rgba.hex(0xFF6E5D42),
        borderColor: _Rgba.hex(0xFF8C7756),
        seed: 2,
        hasPathTint: true,
      ),
      'terrain_water': _makeHexTile(
        topBase: _Rgba.hex(0xFF3E8C9E),
        rimColor: _Rgba.hex(0xFF235261),
        borderColor: _Rgba.hex(0xFF2D6D7D),
        seed: 3,
        isWater: true,
      ),
      'terrain_bridge': _makeHexTile(
        topBase: _Rgba.hex(0xFF8A6542),
        rimColor: _Rgba.hex(0xFF4D3723),
        borderColor: _Rgba.hex(0xFF5C422A),
        seed: 4,
        isBridge: true,
      ),
      'terrain_forest': _makeHexTile(
        topBase: _Rgba.hex(0xFF435E43),
        rimColor: _Rgba.hex(0xFF293B2A),
        borderColor: _Rgba.hex(0xFF334A34),
        seed: 5,
        hasForestHint: true,
      ),
      'terrain_bamboo': _makeHexTile(
        topBase: _Rgba.hex(0xFF527858),
        rimColor: _Rgba.hex(0xFF324C36),
        borderColor: _Rgba.hex(0xFF406146),
        seed: 6,
        hasBambooHint: true,
      ),
      'terrain_mountain': _makeHexTile(
        topBase: _Rgba.hex(0xFF4F5559),
        rimColor: _Rgba.hex(0xFF2E3235),
        borderColor: _Rgba.hex(0xFF3C4145),
        seed: 7,
        isMountain: true,
      ),
      'terrain_stone': _makeHexTile(
        topBase: _Rgba.hex(0xFF70706C),
        rimColor: _Rgba.hex(0xFF484744),
        borderColor: _Rgba.hex(0xFF585753),
        seed: 8,
        isPaved: true,
      ),
      'terrain_village_ground': _makeHexTile(
        topBase: _Rgba.hex(0xFF8D9C5D),
        rimColor: _Rgba.hex(0xFF576138),
        borderColor: _Rgba.hex(0xFF717E48),
        seed: 9,
        hasGrassBlades: true,
      ),
      'terrain_town_ground': _makeHexTile(
        topBase: _Rgba.hex(0xFF8D8576),
        rimColor: _Rgba.hex(0xFF575248),
        borderColor: _Rgba.hex(0xFF70695C),
        seed: 10,
        isPaved: true,
      ),
      'terrain_palace_floor': _makeHexTile(
        topBase: _Rgba.hex(0xFFB3A997),
        rimColor: _Rgba.hex(0xFF756E61),
        borderColor: _Rgba.hex(0xFF948B7B),
        seed: 11,
        isPaved: true,
      ),
      'terrain_tomb_floor': _makeHexTile(
        topBase: _Rgba.hex(0xFF3A4146),
        rimColor: _Rgba.hex(0xFF21262A),
        borderColor: _Rgba.hex(0xFF2C3236),
        seed: 12,
        isPaved: true,
      ),
      'terrain_mist_wall': _makeHexTile(
        topBase: _Rgba.hex(0xFFB5C0C4),
        rimColor: _Rgba.hex(0xFF6B777D),
        borderColor: _Rgba.hex(0xFF93A0A6),
        seed: 13,
        isMist: true,
      ),
    };

Map<String, _Canvas> _buildProps() => <String, _Canvas>{
      'prop_pine_tree': _makePropPineTree(),
      'prop_bamboo_clump': _makePropBamboo(),
      'prop_house_thatch': _makePropHouseThatch(),
      'prop_house_tile': _makePropHouseTile(),
      'prop_lantern': _makePropLantern(),
      'prop_rock': _makePropRock(),
      'prop_gate_wood': _makePropGateWood(),
      'prop_gate_stone': _makePropGateStone(),
      'prop_well': _makePropWell(),
      'prop_tomb_pillar': _makePropTombPillar(),
      'prop_bridge_rail': _makePropBridgeRail(),
    };

Map<String, _Canvas> _buildPois() => <String, _Canvas>{
      'poi_rest_house': _makePoiRestHouse(),
      'poi_station_y_quan': _makePoiYQuan(),
      'poi_station_tiem_ren': _makePoiTiemRen(),
      'poi_hidden_shrine': _makePoiHiddenShrine(),
      'poi_npc_villager': _makePoiNpc(
        robeDark: _Rgba.hex(0xFF5A5243),
        robe: _Rgba.hex(0xFF8C7E66),
        sash: _bronzeHi,
        hat: _Rgba.hex(0xFFC2A36B),
        conicalHat: true,
      ),
      'poi_npc_martial': _makePoiNpc(
        robeDark: _cinnabarDark,
        robe: _Rgba.hex(0xFF5C3A32),
        sash: _gold,
        hat: _Rgba.hex(0xFF282B30),
        hairBun: true,
      ),
      'poi_npc_scholar': _makePoiNpc(
        robeDark: _jadeDark,
        robe: _Rgba.hex(0xFF3E6E75),
        sash: _parchmentDim,
        hat: _Rgba.hex(0xFF2D3136),
        hairBun: true,
      ),
      'badge_quest_available': _makeBadgeQuestAvailable(),
      'badge_quest_ready': _makeBadgeQuestReady(),
      'badge_boss_crown': _makeBadgeBossCrown(),
    };

void main(List<String> args) {
  final outDir = Directory('assets/images/world')..createSync(recursive: true);
  final terrains = _buildTerrains();
  final props = _buildProps();
  final pois = _buildPois();

  var totalBytes = 0;
  var fileCount = 0;
  void writeAll(Map<String, _Canvas> group) {
    for (final entry in group.entries) {
      final png = _encodePng(entry.value);
      final f = File('${outDir.path}/${entry.key}.png');
      f.writeAsBytesSync(png);
      totalBytes += png.length;
      fileCount++;
    }
  }

  writeAll(terrains);
  writeAll(props);
  writeAll(pois);

  stdout.writeln(
    'Generated $fileCount world PNG assets (${(totalBytes / 1024).toStringAsFixed(1)} KB total).',
  );

  final previewIdx = args.indexOf('--preview');
  if (previewIdx != -1 && previewIdx + 1 < args.length) {
    final previewPath = args[previewIdx + 1];
    final sheet = _Canvas(560, 420);
    sheet.rect(0, 0, sheet.width, sheet.height, _ink);
    var x = 8;
    var y = 8;
    for (final t in terrains.values) {
      sheet.blit(t, x, y);
      x += _tileW + 6;
      if (x + _tileW > sheet.width) {
        x = 8;
        y += _tileH + 6;
      }
    }
    x = 8;
    y += _tileH + 16;
    for (final p in props.values) {
      sheet.blit(p, x, y);
      x += _propSize + 4;
      if (x + _propSize > sheet.width) {
        x = 8;
        y += _propSize + 6;
      }
    }
    x = 8;
    y += _propSize + 14;
    for (final icon in pois.values) {
      sheet.blit(icon, x, y, scale: 1);
      x += icon.width + 8;
      if (x + 56 > sheet.width) {
        x = 8;
        y += 52;
      }
    }
    File(previewPath)
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync(_encodePng(sheet));
    stdout.writeln('Wrote preview contact sheet to $previewPath');
  }
}

// Pure-Dart minimal RGBA PNG encoder (IHDR + zlib IDAT + IEND)
Uint8List _encodePng(_Canvas canvas) {
  final raw = BytesBuilder(copy: false);
  for (var y = 0; y < canvas.height; y++) {
    raw.addByte(0); // filter type None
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
    ..setUint8(8, 8) // bit depth
    ..setUint8(9, 6) // RGBA
    ..setUint8(10, 0)
    ..setUint8(11, 0)
    ..setUint8(12, 0);

  final out = BytesBuilder(copy: false)
    ..add(const <int>[137, 80, 78, 71, 13, 10, 26, 10])
    ..add(_chunk('IHDR', ihdr.buffer.asUint8List()))
    ..add(_chunk('IDAT', Uint8List.fromList(compressed)))
    ..add(_chunk('IEND', Uint8List(0)));
  return out.toBytes();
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

extension on double {
  double get sinClamped => math.sin(this);
}
