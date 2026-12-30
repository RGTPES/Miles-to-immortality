import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

// Pure-Dart normalizer for v2.9 studio-grade Xianxia hero artwork (Option 3 + Direction A).
// Reads lossless PNG intermediates converted from approved AI concept art:
// - avatar.png      -> assets/images/hero/hero_portrait.png (128x128, smooth)
// - fullbody.png    -> assets/images/hero/hero_showcase.png (256x384, smooth transparent)
// - chibi_sheet.png -> assets/images/hero/chibi_idle_0..1.png & chibi_walk_0..3.png
//                      (48x64, crisp pixel-art quantized with unified scale & dark ink outline)
// Also writes a Visual QA contact sheet (--qa <path>) on both dark & light/grass backgrounds.

class _Img {
  _Img(this.width, this.height, [Uint8List? data])
      : pixels = data ?? Uint8List(width * height * 4);

  final int width;
  final int height;
  final Uint8List pixels;

  int idx(int x, int y) => (y * width + x) * 4;

  void setPixel(int x, int y, int r, int g, int b, int a) {
    if (x < 0 || y < 0 || x >= width || y >= height) return;
    final i = idx(x, y);
    pixels[i] = r;
    pixels[i + 1] = g;
    pixels[i + 2] = b;
    pixels[i + 3] = a;
  }

  void fillRect(int x, int y, int w, int h, int r, int g, int b, int a) {
    for (var py = y; py < y + h; py++) {
      for (var px = x; px < x + w; px++) {
        setPixel(px, py, r, g, b, a);
      }
    }
  }

  void blitOver(_Img src, int ox, int oy, {int scale = 1}) {
    for (var y = 0; y < src.height; y++) {
      for (var x = 0; x < src.width; x++) {
        final si = src.idx(x, y);
        final sa = src.pixels[si + 3];
        if (sa == 0) continue;
        final sr = src.pixels[si];
        final sg = src.pixels[si + 1];
        final sb = src.pixels[si + 2];
        final f = sa / 255.0;
        for (var sy = 0; sy < scale; sy++) {
          for (var sx = 0; sx < scale; sx++) {
            final dx = ox + x * scale + sx;
            final dy = oy + y * scale + sy;
            if (dx < 0 || dy < 0 || dx >= width || dy >= height) continue;
            final di = idx(dx, dy);
            if (sa == 255) {
              pixels[di] = sr;
              pixels[di + 1] = sg;
              pixels[di + 2] = sb;
              pixels[di + 3] = 255;
            } else {
              pixels[di] = (sr * f + pixels[di] * (1 - f)).round().clamp(0, 255);
              pixels[di + 1] = (sg * f + pixels[di + 1] * (1 - f)).round().clamp(0, 255);
              pixels[di + 2] = (sb * f + pixels[di + 2] * (1 - f)).round().clamp(0, 255);
              pixels[di + 3] = 255;
            }
          }
        }
      }
    }
  }
}

class _BBox {
  const _BBox(this.minX, this.minY, this.maxX, this.maxY);

  final int minX;
  final int minY;
  final int maxX;
  final int maxY;

  int get width => maxX - minX + 1;
  int get height => maxY - minY + 1;
}

_Img _crop(_Img src, int x0, int y0, int w, int h) {
  final out = _Img(w, h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final si = src.idx(x0 + x, y0 + y);
      out.setPixel(
        x,
        y,
        src.pixels[si],
        src.pixels[si + 1],
        src.pixels[si + 2],
        src.pixels[si + 3],
      );
    }
  }
  return out;
}

bool _isMagentaLike(int r, int g, int b, int refR, int refG, int refB) {
  final dr = r - refR;
  final dg = g - refG;
  final db = b - refB;
  if (dr * dr + dg * dg + db * db <= 86 * 86) return true;
  final minRB = math.min(r, b);
  // Protects warm cinnabar red ribbons (low B) while catching JPEG-compressed magenta
  return minRB > 130 && g < 135 && (r - g) > 52 && (b - g) > 52;
}

void _chromaKeyAndDespill(_Img cell, {required bool smoothEdge}) {
  final w = cell.width;
  final h = cell.height;
  final corners = <(int, int)>[
    (2, 2),
    (w - 3, 2),
    (2, h - 3),
    (w - 3, h - 3),
  ];
  var rr = 0, rg = 0, rb = 0;
  for (final pt in corners) {
    final i = cell.idx(pt.$1, pt.$2);
    rr += cell.pixels[i];
    rg += cell.pixels[i + 1];
    rb += cell.pixels[i + 2];
  }
  final refR = rr ~/ 4;
  final refG = rg ~/ 4;
  final refB = rb ~/ 4;

  // 1. Border flood-fill removing exterior magenta background
  final visited = Uint8List(w * h);
  final queue = Queue<int>();
  void trySeed(int x, int y) {
    final p = y * w + x;
    if (visited[p] != 0) return;
    final i = p * 4;
    if (_isMagentaLike(
      cell.pixels[i],
      cell.pixels[i + 1],
      cell.pixels[i + 2],
      refR,
      refG,
      refB,
    )) {
      visited[p] = 1;
      queue.add(p);
    }
  }

  for (var x = 0; x < w; x++) {
    trySeed(x, 0);
    trySeed(x, h - 1);
  }
  for (var y = 0; y < h; y++) {
    trySeed(0, y);
    trySeed(w - 1, y);
  }

  while (queue.isNotEmpty) {
    final p = queue.removeFirst();
    final x = p % w;
    final y = p ~/ w;
    cell.pixels[p * 4 + 3] = 0;
    if (x > 0) trySeed(x - 1, y);
    if (x < w - 1) trySeed(x + 1, y);
    if (y > 0) trySeed(x, y - 1);
    if (y < h - 1) trySeed(x, y + 1);
  }

  // 2. Remove enclosed interior magenta pockets (between sword arm & coat hem, legs, ribbon loop)
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final i = cell.idx(x, y);
      if (cell.pixels[i + 3] == 0) continue;
      final r = cell.pixels[i];
      final g = cell.pixels[i + 1];
      final b = cell.pixels[i + 2];
      final minRB = math.min(r, b);
      if (minRB > 145 && g < 110 && (r - g) > 62 && (b - g) > 62) {
        cell.pixels[i + 3] = 0;
      }
    }
  }

  // 3. Two-pass fringe cleanup & magenta despill on pixels touching transparency
  for (var pass = 0; pass < 2; pass++) {
    final toClear = <int>[];
    final toSoften = <(int, int)>[];
    for (var y = 1; y < h - 1; y++) {
      for (var x = 1; x < w - 1; x++) {
        final i = cell.idx(x, y);
        if (cell.pixels[i + 3] == 0) continue;
        final touchesBg = cell.pixels[((y - 1) * w + x) * 4 + 3] == 0 ||
            cell.pixels[((y + 1) * w + x) * 4 + 3] == 0 ||
            cell.pixels[(y * w + (x - 1)) * 4 + 3] == 0 ||
            cell.pixels[(y * w + (x + 1)) * 4 + 3] == 0;
        if (!touchesBg) continue;
        final r = cell.pixels[i];
        final g = cell.pixels[i + 1];
        final b = cell.pixels[i + 2];
        final minRB = math.min(r, b);
        final magentaExcess = minRB - g;
        if (magentaExcess > 24 && b > 65) {
          if (magentaExcess > 56) {
            toClear.add(i + 3);
          } else {
            // Pull residual pink/purple strongly back into neutral obsidian ink
            final clampedR = math.min(r, g + 14);
            final clampedB = math.min(b, g + 14);
            cell.pixels[i] = (clampedR * 0.62 + 18 * 0.38).round().clamp(0, 255);
            cell.pixels[i + 1] = (g * 0.72 + 20 * 0.28).round().clamp(0, 255);
            cell.pixels[i + 2] = (clampedB * 0.62 + 23 * 0.38).round().clamp(0, 255);
            if (smoothEdge) {
              final nextAlpha = (255 - (magentaExcess * 2.6)).round().clamp(64, 230);
              toSoften.add((i + 3, math.min(cell.pixels[i + 3], nextAlpha)));
            }
          }
        }
      }
    }
    for (final alphaIdx in toClear) {
      cell.pixels[alphaIdx] = 0;
    }
    for (final pair in toSoften) {
      cell.pixels[pair.$1] = pair.$2;
    }
  }

  // 4. Final radius-1 interior despill for JPEG chroma bleed near outlines
  for (var y = 1; y < h - 1; y++) {
    for (var x = 1; x < w - 1; x++) {
      final i = cell.idx(x, y);
      if (cell.pixels[i + 3] == 0) continue;
      final r = cell.pixels[i];
      final g = cell.pixels[i + 1];
      final b = cell.pixels[i + 2];
      if (r > g + 18 && b > g + 18 && b > 70) {
        final nearBg = cell.pixels[((y - 1) * w + x) * 4 + 3] < 200 ||
            cell.pixels[((y + 1) * w + x) * 4 + 3] < 200 ||
            cell.pixels[(y * w + (x - 1)) * 4 + 3] < 200 ||
            cell.pixels[(y * w + (x + 1)) * 4 + 3] < 200;
        if (nearBg) {
          cell.pixels[i] = math.min(r, g + 16);
          cell.pixels[i + 2] = math.min(b, g + 16);
        }
      }
    }
  }
}

_BBox _boundingBox(_Img img, {int minAlpha = 32}) {
  var minX = img.width;
  var maxX = -1;
  var minY = img.height;
  var maxY = -1;
  for (var y = 0; y < img.height; y++) {
    for (var x = 0; x < img.width; x++) {
      if (img.pixels[img.idx(x, y) + 3] >= minAlpha) {
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
        if (y < minY) minY = y;
        if (y > maxY) maxY = y;
      }
    }
  }
  if (maxX < minX || maxY < minY) {
    return _BBox(0, 0, img.width - 1, img.height - 1);
  }
  return _BBox(minX, minY, maxX, maxY);
}

void _removeTinyNoiseComponents(_Img img, {int minPixels = 200}) {
  final w = img.width;
  final h = img.height;
  final seen = Uint8List(w * h);
  final comp = <int>[];
  final queue = Queue<int>();

  for (var p = 0; p < w * h; p++) {
    if (seen[p] != 0 || img.pixels[p * 4 + 3] == 0) continue;
    comp.clear();
    queue.add(p);
    seen[p] = 1;
    while (queue.isNotEmpty) {
      final cur = queue.removeFirst();
      comp.add(cur);
      final x = cur % w;
      final y = cur ~/ w;
      void visit(int nx, int ny) {
        final np = ny * w + nx;
        if (seen[np] == 0 && img.pixels[np * 4 + 3] > 0) {
          seen[np] = 1;
          queue.add(np);
        }
      }

      if (x > 0) visit(x - 1, y);
      if (x < w - 1) visit(x + 1, y);
      if (y > 0) visit(x, y - 1);
      if (y < h - 1) visit(x, y + 1);
    }
    if (comp.length < minPixels) {
      for (final idx in comp) {
        img.pixels[idx * 4 + 3] = 0;
      }
    }
  }
}

_Img _areaDownscaleSmooth(_Img src, int targetW, int targetH) {
  final out = _Img(targetW, targetH);
  final scaleX = src.width / targetW;
  final scaleY = src.height / targetH;
  for (var dy = 0; dy < targetH; dy++) {
    final sy0 = dy * scaleY;
    final sy1 = (dy + 1) * scaleY;
    final iy0 = sy0.floor().clamp(0, src.height - 1);
    final iy1 = math.max(iy0 + 1, sy1.ceil().clamp(1, src.height));
    for (var dx = 0; dx < targetW; dx++) {
      final sx0 = dx * scaleX;
      final sx1 = (dx + 1) * scaleX;
      final ix0 = sx0.floor().clamp(0, src.width - 1);
      final ix1 = math.max(ix0 + 1, sx1.ceil().clamp(1, src.width));

      var sumR = 0.0, sumG = 0.0, sumB = 0.0, sumA = 0.0, count = 0.0;
      for (var sy = iy0; sy < iy1; sy++) {
        for (var sx = ix0; sx < ix1; sx++) {
          final i = src.idx(sx, sy);
          final a = src.pixels[i + 3] / 255.0;
          sumA += a;
          sumR += src.pixels[i] * a;
          sumG += src.pixels[i + 1] * a;
          sumB += src.pixels[i + 2] * a;
          count += 1.0;
        }
      }
      if (count == 0 || sumA <= 0.01) continue;
      final outA = ((sumA / count) * 255.0).round().clamp(0, 255);
      if (outA < 8) continue;
      out.setPixel(
        dx,
        dy,
        (sumR / sumA).round().clamp(0, 255),
        (sumG / sumA).round().clamp(0, 255),
        (sumB / sumA).round().clamp(0, 255),
        outA,
      );
    }
  }
  return out;
}

_Img _placeSmoothFit(_Img src, {required int targetW, required int targetH, required int marginY}) {
  final box = _boundingBox(src);
  final cropped = _crop(src, box.minX, box.minY, box.width, box.height);
  final availW = targetW - 8;
  final availH = targetH - marginY * 2;
  final scale = math.min(availW / cropped.width, availH / cropped.height);
  final fitW = math.max(1, (cropped.width * scale).round());
  final fitH = math.max(1, (cropped.height * scale).round());
  final scaled = _areaDownscaleSmooth(cropped, fitW, fitH);

  final out = _Img(targetW, targetH);
  final ox = ((targetW - fitW) / 2.0).round();
  final oy = targetH - marginY - fitH;
  out.blitOver(scaled, ox, oy);
  return out;
}

_Img _pixelizeChibiFrame(
  _Img src, {
  required _BBox box,
  required double unifiedScale,
  required int targetW,
  required int targetH,
}) {
  const bottomMargin = 2;
  final fitW = math.max(1, (box.width * unifiedScale).round());
  final fitH = math.max(1, (box.height * unifiedScale).round());
  final ox = ((targetW - fitW) / 2.0).round();
  final oy = targetH - bottomMargin - fitH;

  final out = _Img(targetW, targetH);
  for (var dy = 0; dy < fitH; dy++) {
    final sy0 = box.minY + (dy * box.height) / fitH;
    final sy1 = box.minY + ((dy + 1) * box.height) / fitH;
    final iy0 = sy0.floor().clamp(0, src.height - 1);
    final iy1 = math.max(iy0 + 1, sy1.ceil().clamp(1, src.height));
    for (var dx = 0; dx < fitW; dx++) {
      final sx0 = box.minX + (dx * box.width) / fitW;
      final sx1 = box.minX + ((dx + 1) * box.width) / fitW;
      final ix0 = sx0.floor().clamp(0, src.width - 1);
      final ix1 = math.max(ix0 + 1, sx1.ceil().clamp(1, src.width));

      var sumR = 0.0, sumG = 0.0, sumB = 0.0;
      var opaque = 0;
      var total = 0;
      for (var sy = iy0; sy < iy1; sy++) {
        for (var sx = ix0; sx < ix1; sx++) {
          final i = src.idx(sx, sy);
          total++;
          if (src.pixels[i + 3] >= 128) {
            opaque++;
            sumR += src.pixels[i];
            sumG += src.pixels[i + 1];
            sumB += src.pixels[i + 2];
          }
        }
      }
      if (total == 0) continue;
      final isRibbonRed = opaque > 0 &&
          (sumR / opaque) > 130 &&
          (sumG / opaque) < 95 &&
          (sumB / opaque) < 95;
      final threshold = isRibbonRed ? 0.22 : 0.36;
      if (opaque / total < threshold) continue;
      // Gentle retro color step quantization to match hex-map buildings & NPCs
      int q(double v) => (((v / opaque) / 6.0).round() * 6).clamp(0, 255);
      final r = q(sumR);
      final g = q(sumG);
      final b = q(sumB);
      out.setPixel(ox + dx, oy + dy, r, g, b, 255);
    }
  }

  // Crisp 1px dark-ink outline (#121417) matching world map tileset
  final outlined = _Img(targetW, targetH, Uint8List.fromList(out.pixels));
  for (var y = 0; y < targetH; y++) {
    for (var x = 0; x < targetW; x++) {
      if (out.pixels[out.idx(x, y) + 3] != 0) continue;
      final touch = (x > 0 && out.pixels[out.idx(x - 1, y) + 3] == 255) ||
          (x < targetW - 1 && out.pixels[out.idx(x + 1, y) + 3] == 255) ||
          (y > 0 && out.pixels[out.idx(x, y - 1) + 3] == 255) ||
          (y < targetH - 1 && out.pixels[out.idx(x, y + 1) + 3] == 255);
      if (touch) {
        outlined.setPixel(x, y, 0x12, 0x14, 0x17, 255);
      }
    }
  }
  return outlined;
}

_Img _liftUpperBody(_Img src, {required int splitY, required int dy}) {
  final out = _Img(src.width, src.height);
  for (var y = 0; y < src.height; y++) {
    for (var x = 0; x < src.width; x++) {
      final si = src.idx(x, y);
      if (src.pixels[si + 3] == 0) continue;
      final ny = y <= splitY ? y + dy : y;
      out.setPixel(
        x,
        ny,
        src.pixels[si],
        src.pixels[si + 1],
        src.pixels[si + 2],
        src.pixels[si + 3],
      );
    }
  }
  // Bridge the 1px waist seam cleanly so zero horizontal gap appears
  for (var x = 0; x < src.width; x++) {
    final dstI = out.idx(x, splitY);
    if (out.pixels[dstI + 3] == 0 &&
        out.pixels[out.idx(x, splitY - 1) + 3] > 0 &&
        out.pixels[out.idx(x, splitY + 1) + 3] > 0) {
      final srcI = src.idx(x, splitY);
      out.setPixel(
        x,
        splitY,
        src.pixels[srcI],
        src.pixels[srcI + 1],
        src.pixels[srcI + 2],
        255,
      );
    }
  }
  return out;
}

void _writeQaSheet({
  required _Img portrait,
  required _Img showcase,
  required List<_Img> chibiFrames,
  required String outPath,
}) {
  final sheet = _Img(960, 680);
  sheet.fillRect(0, 0, sheet.width, sheet.height, 0x1A, 0x1C, 0x20, 255);

  // Row 1: Portrait (128x128) + Showcase over dark obsidian & light parchment (exposers!)
  sheet.fillRect(20, 20, 148, 148, 0x26, 0x24, 0x20, 255);
  sheet.blitOver(portrait, 30, 30);

  sheet.fillRect(190, 20, 276, 404, 0x12, 0x14, 0x17, 255);
  sheet.blitOver(showcase, 200, 30);

  sheet.fillRect(486, 20, 276, 404, 0xEA, 0xE0, 0xD5, 255);
  sheet.blitOver(showcase, 496, 30);

  // Row 2: All 6 Chibi frames scaled 3x over split hex-grass green & dark ink
  const scale = 3;
  final fw = chibiFrames.first.width * scale;
  final fh = chibiFrames.first.height * scale;
  for (var i = 0; i < chibiFrames.length; i++) {
    final bx = 20 + i * (fw + 12);
    final by = 450;
    sheet.fillRect(bx, by, fw ~/ 2, fh, 0x6B, 0x8E, 0x55, 255);
    sheet.fillRect(bx + fw ~/ 2, by, fw - fw ~/ 2, fh, 0x12, 0x14, 0x17, 255);
    sheet.blitOver(chibiFrames[i], bx, by, scale: scale);
  }

  File(outPath)
    ..parent.createSync(recursive: true)
    ..writeAsBytesSync(_encodePng(sheet));
}

void main(List<String> args) {
  String? srcDir;
  String? qaPath;
  var gender = 'male';
  for (var i = 0; i < args.length; i++) {
    if (args[i] == '--src' && i + 1 < args.length) {
      srcDir = args[++i];
    } else if (args[i] == '--qa' && i + 1 < args.length) {
      qaPath = args[++i];
    } else if (args[i] == '--gender' && i + 1 < args.length) {
      gender = args[++i].toLowerCase();
    }
  }
  if (srcDir == null || (gender != 'male' && gender != 'female')) {
    stderr.writeln(
      'Usage: dart run tool/normalize_hero_art.dart --src <dir> [--gender male|female] [--qa <out.png>]',
    );
    exitCode = 1;
    return;
  }

  final isFemale = gender == 'female';
  final portraitName = isFemale ? 'hero_female_portrait.png' : 'hero_portrait.png';
  final showcaseName = isFemale ? 'hero_female_showcase.png' : 'hero_showcase.png';
  final chibiPrefix = isFemale ? 'chibi_female' : 'chibi';

  const outDir = 'assets/images/hero';
  Directory(outDir).createSync(recursive: true);

  // 1. Portrait (128x128 smooth)
  final avatarRaw = _decodePng(File('$srcDir/avatar.png').readAsBytesSync());
  final portrait = _areaDownscaleSmooth(avatarRaw, 128, 128);
  File('$outDir/$portraitName').writeAsBytesSync(_encodePng(portrait));

  // 2. Full-body showcase illustration (256x384 smooth transparent)
  final fullbodyRaw = _decodePng(File('$srcDir/fullbody.png').readAsBytesSync());
  _chromaKeyAndDespill(fullbodyRaw, smoothEdge: true);
  _removeTinyNoiseComponents(fullbodyRaw, minPixels: 300);
  final showcase = _placeSmoothFit(fullbodyRaw, targetW: 256, targetH: 384, marginY: 6);
  File('$outDir/$showcaseName').writeAsBytesSync(_encodePng(showcase));

  // 3. Chibi 2x2 sheet -> 48x64 pixel-art normalized frames with unified scale
  final sheetRaw = _decodePng(File('$srcDir/chibi_sheet.png').readAsBytesSync());
  final qw = sheetRaw.width ~/ 2;
  final qh = sheetRaw.height ~/ 2;
  const trim = 10;

  final quadCoords = <(int, int)>[
    (0, 0), // TL -> idle
    (1, 0), // TR -> walk stride 1
    (0, 1), // BL -> walk passing
    (1, 1), // BR -> walk wide stride 2
  ];
  final quads = <_Img>[];
  final boxes = <_BBox>[];
  var maxBoxW = 1;
  var maxBoxH = 1;
  for (final q in quadCoords) {
    final cell = _crop(
      sheetRaw,
      q.$1 * qw + trim,
      q.$2 * qh + trim,
      qw - trim * 2,
      qh - trim * 2,
    );
    _chromaKeyAndDespill(cell, smoothEdge: false);
    _removeTinyNoiseComponents(cell, minPixels: 180);
    final box = _boundingBox(cell);
    quads.add(cell);
    boxes.add(box);
    if (box.width > maxBoxW) maxBoxW = box.width;
    if (box.height > maxBoxH) maxBoxH = box.height;
  }

  // Unified scale factor so head/body proportions stay rock-steady across all frames
  const targetW = 48;
  const targetH = 64;
  const availW = targetW - 4; // room for 1px dark outline each side + breathing margin
  const availH = targetH - 4;
  final unifiedScale = math.min(availW / maxBoxW, availH / maxBoxH);

  final idle0 = _pixelizeChibiFrame(
    quads[0],
    box: boxes[0],
    unifiedScale: unifiedScale,
    targetW: targetW,
    targetH: targetH,
  );
  final idle1 = _liftUpperBody(idle0, splitY: 36, dy: -1);
  final walk0 = _pixelizeChibiFrame(
    quads[1],
    box: boxes[1],
    unifiedScale: unifiedScale,
    targetW: targetW,
    targetH: targetH,
  );
  final walk1 = _pixelizeChibiFrame(
    quads[2],
    box: boxes[2],
    unifiedScale: unifiedScale,
    targetW: targetW,
    targetH: targetH,
  );
  final walk2 = _pixelizeChibiFrame(
    quads[3],
    box: boxes[3],
    unifiedScale: unifiedScale,
    targetW: targetW,
    targetH: targetH,
  );
  final walk3 = walk1;

  File('$outDir/${chibiPrefix}_idle_0.png').writeAsBytesSync(_encodePng(idle0));
  File('$outDir/${chibiPrefix}_idle_1.png').writeAsBytesSync(_encodePng(idle1));
  File('$outDir/${chibiPrefix}_walk_0.png').writeAsBytesSync(_encodePng(walk0));
  File('$outDir/${chibiPrefix}_walk_1.png').writeAsBytesSync(_encodePng(walk1));
  File('$outDir/${chibiPrefix}_walk_2.png').writeAsBytesSync(_encodePng(walk2));
  File('$outDir/${chibiPrefix}_walk_3.png').writeAsBytesSync(_encodePng(walk3));

  stdout.writeln(
    'Normalized hero art ($gender): '
    '$portraitName=128x128 (${(File('$outDir/$portraitName').lengthSync() / 1024).toStringAsFixed(1)} KB), '
    '$showcaseName=256x384 (${(File('$outDir/$showcaseName').lengthSync() / 1024).toStringAsFixed(1)} KB), '
    '$chibiPrefix=6x 48x64 (unifiedScale=${unifiedScale.toStringAsFixed(4)})',
  );

  if (qaPath != null) {
    _writeQaSheet(
      portrait: portrait,
      showcase: showcase,
      chibiFrames: <_Img>[idle0, idle1, walk0, walk1, walk2, walk3],
      outPath: qaPath,
    );
    stdout.writeln('Wrote Visual QA sheet: $qaPath');
  }
}

// Pure-Dart 8-bit RGB/RGBA PNG decoder (supports filter types 0..4)
_Img _decodePng(Uint8List bytes) {
  const sig = <int>[137, 80, 78, 71, 13, 10, 26, 10];
  for (var i = 0; i < 8; i++) {
    if (bytes[i] != sig[i]) {
      throw const FormatException('Invalid PNG signature');
    }
  }
  var offset = 8;
  var width = 0;
  var height = 0;
  var colorType = 6;
  var bitDepth = 8;
  final idat = BytesBuilder(copy: false);

  while (offset + 8 <= bytes.length) {
    final bd = ByteData.sublistView(bytes, offset, offset + 8);
    final length = bd.getUint32(0, Endian.big);
    final type = ascii.decode(bytes.sublist(offset + 4, offset + 8));
    final dataStart = offset + 8;
    final dataEnd = dataStart + length;
    if (type == 'IHDR') {
      final ihdr = ByteData.sublistView(bytes, dataStart, dataEnd);
      width = ihdr.getUint32(0, Endian.big);
      height = ihdr.getUint32(4, Endian.big);
      bitDepth = ihdr.getUint8(8);
      colorType = ihdr.getUint8(9);
      if (bitDepth != 8 || (colorType != 6 && colorType != 2)) {
        throw FormatException('Unsupported PNG format: bitDepth=$bitDepth colorType=$colorType');
      }
    } else if (type == 'IDAT') {
      idat.add(Uint8List.sublistView(bytes, dataStart, dataEnd));
    } else if (type == 'IEND') {
      break;
    }
    offset = dataEnd + 4;
  }

  final bpp = colorType == 6 ? 4 : 3;
  final stride = width * bpp;
  final raw = zlib.decode(idat.toBytes());
  final recon = Uint8List(height * stride);

  int paeth(int a, int b, int c) {
    final p = a + b - c;
    final pa = (p - a).abs();
    final pb = (p - b).abs();
    final pc = (p - c).abs();
    if (pa <= pb && pa <= pc) return a;
    if (pb <= pc) return b;
    return c;
  }

  var pos = 0;
  for (var y = 0; y < height; y++) {
    final filter = raw[pos++];
    final rowStart = y * stride;
    final prevStart = (y - 1) * stride;
    for (var x = 0; x < stride; x++) {
      final val = raw[pos++];
      final a = x >= bpp ? recon[rowStart + x - bpp] : 0;
      final b = y > 0 ? recon[prevStart + x] : 0;
      final c = (y > 0 && x >= bpp) ? recon[prevStart + x - bpp] : 0;
      final out = switch (filter) {
        0 => val,
        1 => (val + a) & 0xFF,
        2 => (val + b) & 0xFF,
        3 => (val + ((a + b) >> 1)) & 0xFF,
        4 => (val + paeth(a, b, c)) & 0xFF,
        _ => throw FormatException('Unsupported PNG filter $filter'),
      };
      recon[rowStart + x] = out;
    }
  }

  final img = _Img(width, height);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final si = y * stride + x * bpp;
      img.setPixel(
        x,
        y,
        recon[si],
        recon[si + 1],
        recon[si + 2],
        bpp == 4 ? recon[si + 3] : 255,
      );
    }
  }
  return img;
}

Uint8List _encodePng(_Img img) {
  final raw = BytesBuilder(copy: false);
  for (var y = 0; y < img.height; y++) {
    raw.addByte(0);
    raw.add(
      Uint8List.sublistView(
        img.pixels,
        y * img.width * 4,
        (y + 1) * img.width * 4,
      ),
    );
  }
  final compressed = zlib.encode(raw.toBytes());
  final ihdr = ByteData(13)
    ..setUint32(0, img.width, Endian.big)
    ..setUint32(4, img.height, Endian.big)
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
