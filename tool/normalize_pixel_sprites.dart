import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

// Pure-Dart sprite sheet normalizer for v2.5 Hybrid pixel assets.
// - Decodes 8-bit RGB/RGBA PNGs (unfiltering types 0..4).
// - Border flood-fill chroma key removes solid magenta (#FF00FF) backgrounds
//   with JPEG-compression tolerance + 1-pass magenta despill on adjacent edge pixels.
// - Tight-crops each sprite, aspect-preserving downscales to exact target dimensions
//   (48x48 buildings/props, 32x40 NPCs, 32x32 resources/enemies) with crisp binary alpha,
//   optional 1px dark-ink outline, and writes a 4x Visual QA contact sheet.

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

  void blitScaled(_Img src, int ox, int oy, int scale) {
    for (var y = 0; y < src.height; y++) {
      for (var x = 0; x < src.width; x++) {
        final si = src.idx(x, y);
        final sa = src.pixels[si + 3];
        if (sa == 0) continue;
        final sr = src.pixels[si];
        final sg = src.pixels[si + 1];
        final sb = src.pixels[si + 2];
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
              final f = sa / 255.0;
              pixels[di] = (sr * f + pixels[di] * (1 - f)).round();
              pixels[di + 1] = (sg * f + pixels[di + 1] * (1 - f)).round();
              pixels[di + 2] = (sb * f + pixels[di + 2] * (1 - f)).round();
              pixels[di + 3] = 255;
            }
          }
        }
      }
    }
  }
}

class _SheetSpec {
  const _SheetSpec({
    required this.fileName,
    required this.cols,
    required this.rows,
    required this.targets,
    this.trimRatio = 0.03,
  });

  final String fileName;
  final int cols;
  final int rows;
  final List<_TargetSpec> targets;
  final double trimRatio;
}

class _TargetSpec {
  const _TargetSpec({
    required this.col,
    required this.row,
    required this.outPath,
    required this.width,
    required this.height,
  });

  final int col;
  final int row;
  final String outPath;
  final int width;
  final int height;
}

const List<_SheetSpec> _specs = <_SheetSpec>[
  _SheetSpec(
    fileName: 'poi_buildings_sheet.png',
    cols: 2,
    rows: 2,
    targets: <_TargetSpec>[
      _TargetSpec(
        col: 0,
        row: 0,
        outPath: 'assets/images/world/poi_rest_house.png',
        width: 48,
        height: 48,
      ),
      _TargetSpec(
        col: 1,
        row: 0,
        outPath: 'assets/images/world/poi_station_y_quan.png',
        width: 48,
        height: 48,
      ),
      _TargetSpec(
        col: 0,
        row: 1,
        outPath: 'assets/images/world/poi_station_tiem_ren.png',
        width: 48,
        height: 48,
      ),
      _TargetSpec(
        col: 1,
        row: 1,
        outPath: 'assets/images/world/poi_hidden_shrine.png',
        width: 48,
        height: 48,
      ),
    ],
  ),
  _SheetSpec(
    fileName: 'poi_npcs_props_sheet.png',
    cols: 3,
    rows: 2,
    targets: <_TargetSpec>[
      _TargetSpec(
        col: 0,
        row: 0,
        outPath: 'assets/images/world/poi_npc_villager.png',
        width: 32,
        height: 40,
      ),
      _TargetSpec(
        col: 1,
        row: 0,
        outPath: 'assets/images/world/poi_npc_martial.png',
        width: 32,
        height: 40,
      ),
      _TargetSpec(
        col: 2,
        row: 0,
        outPath: 'assets/images/world/poi_npc_scholar.png',
        width: 32,
        height: 40,
      ),
      _TargetSpec(
        col: 0,
        row: 1,
        outPath: 'assets/images/world/prop_pine_tree.png',
        width: 48,
        height: 48,
      ),
      _TargetSpec(
        col: 1,
        row: 1,
        outPath: 'assets/images/world/prop_bamboo_clump.png',
        width: 48,
        height: 48,
      ),
      _TargetSpec(
        col: 2,
        row: 1,
        outPath: 'assets/images/world/prop_well.png',
        width: 48,
        height: 48,
      ),
    ],
  ),
  _SheetSpec(
    fileName: 'poi_extra_props_sheet.png',
    cols: 3,
    rows: 2,
    targets: <_TargetSpec>[
      _TargetSpec(
        col: 0,
        row: 0,
        outPath: 'assets/images/world/prop_house_thatch.png',
        width: 48,
        height: 48,
      ),
      _TargetSpec(
        col: 1,
        row: 0,
        outPath: 'assets/images/world/prop_house_tile.png',
        width: 48,
        height: 48,
      ),
      _TargetSpec(
        col: 2,
        row: 0,
        outPath: 'assets/images/world/prop_lantern.png',
        width: 48,
        height: 48,
      ),
      _TargetSpec(
        col: 0,
        row: 1,
        outPath: 'assets/images/world/prop_rock.png',
        width: 48,
        height: 48,
      ),
      _TargetSpec(
        col: 1,
        row: 1,
        outPath: 'assets/images/world/prop_gate_wood.png',
        width: 48,
        height: 48,
      ),
      _TargetSpec(
        col: 2,
        row: 1,
        outPath: 'assets/images/world/prop_gate_stone.png',
        width: 48,
        height: 48,
      ),
    ],
  ),
  _SheetSpec(
    fileName: 'key_enemies_sheet.png',
    cols: 3,
    rows: 3,
    targets: <_TargetSpec>[
      _TargetSpec(
        col: 0,
        row: 0,
        outPath: 'assets/images/enemies/enemy_ran_luc_suoi.png',
        width: 32,
        height: 32,
      ),
      _TargetSpec(
        col: 1,
        row: 0,
        outPath: 'assets/images/enemies/enemy_soi_hoang_ven_suoi.png',
        width: 32,
        height: 32,
      ),
      _TargetSpec(
        col: 2,
        row: 0,
        outPath: 'assets/images/enemies/enemy_lon_rung_doc_nha.png',
        width: 32,
        height: 32,
      ),
      _TargetSpec(
        col: 0,
        row: 1,
        outPath: 'assets/images/enemies/enemy_boss_hac_phong_trai_chu.png',
        width: 32,
        height: 32,
      ),
      _TargetSpec(
        col: 1,
        row: 1,
        outPath: 'assets/images/enemies/enemy_son_tac_dao_thu.png',
        width: 32,
        height: 32,
      ),
      _TargetSpec(
        col: 2,
        row: 1,
        outPath: 'assets/images/enemies/enemy_manh_ho_son_trai.png',
        width: 32,
        height: 32,
      ),
      _TargetSpec(
        col: 0,
        row: 2,
        outPath: 'assets/images/enemies/enemy_cam_ve_hoang_do.png',
        width: 32,
        height: 32,
      ),
      _TargetSpec(
        col: 1,
        row: 2,
        outPath: 'assets/images/enemies/enemy_boss_huyet_lang_vuong.png',
        width: 32,
        height: 32,
      ),
      _TargetSpec(
        col: 2,
        row: 2,
        outPath: 'assets/images/enemies/enemy_boss_ho_gioi_co_vo_gia.png',
        width: 32,
        height: 32,
      ),
    ],
  ),
  _SheetSpec(
    fileName: 'key_resources_sheet.png',
    cols: 4,
    rows: 2,
    trimRatio: 0.02,
    targets: <_TargetSpec>[
      _TargetSpec(
        col: 0,
        row: 0,
        outPath: 'assets/images/resources/item_mat_go_thong.png',
        width: 32,
        height: 32,
      ),
      _TargetSpec(
        col: 1,
        row: 0,
        outPath: 'assets/images/resources/item_mat_go_lim.png',
        width: 32,
        height: 32,
      ),
      _TargetSpec(
        col: 2,
        row: 0,
        outPath: 'assets/images/resources/item_mat_go_thiet_moc.png',
        width: 32,
        height: 32,
      ),
      _TargetSpec(
        col: 3,
        row: 0,
        outPath: 'assets/images/resources/item_mat_go_huyen_moc.png',
        width: 32,
        height: 32,
      ),
      _TargetSpec(
        col: 0,
        row: 1,
        outPath: 'assets/images/resources/item_mat_co_chi_huyet.png',
        width: 32,
        height: 32,
      ),
      _TargetSpec(
        col: 1,
        row: 1,
        outPath: 'assets/images/resources/item_mat_sat_tho.png',
        width: 32,
        height: 32,
      ),
      _TargetSpec(
        col: 2,
        row: 1,
        outPath: 'assets/images/resources/item_mat_ca_suoi.png',
        width: 32,
        height: 32,
      ),
      _TargetSpec(
        col: 3,
        row: 1,
        outPath: 'assets/images/resources/item_mat_nhan_sam_rung.png',
        width: 32,
        height: 32,
      ),
    ],
  ),
];

void main(List<String> args) {
  final rawDirIdx = args.indexOf('--raw-dir');
  if (rawDirIdx == -1 || rawDirIdx + 1 >= args.length) {
    stderr.writeln('Usage: dart run tool/normalize_pixel_sprites.dart --raw-dir <dir> [--preview <path>]');
    exitCode = 1;
    return;
  }
  final rawDir = args[rawDirIdx + 1];
  final previewIdx = args.indexOf('--preview');
  final previewPath = (previewIdx != -1 && previewIdx + 1 < args.length)
      ? args[previewIdx + 1]
      : null;

  final normalized = <String, _Img>{};
  var totalBytes = 0;

  for (final spec in _specs) {
    final sheetFile = File('$rawDir${Platform.pathSeparator}${spec.fileName}');
    if (!sheetFile.existsSync()) {
      stderr.writeln('Missing raw sheet: ${sheetFile.path}');
      exitCode = 1;
      return;
    }
    final sheetImg = _decodePng(sheetFile.readAsBytesSync());
    final cellW = sheetImg.width / spec.cols;
    final cellH = sheetImg.height / spec.rows;

    for (final t in spec.targets) {
      final trimX = (cellW * spec.trimRatio).round();
      final trimY = (cellH * spec.trimRatio).round();
      final x0 = (t.col * cellW).round() + trimX;
      final y0 = (t.row * cellH).round() + trimY;
      final x1 = math.min(sheetImg.width, ((t.col + 1) * cellW).round() - trimX);
      final y1 = math.min(sheetImg.height, ((t.row + 1) * cellH).round() - trimY);

      final cell = _cropCell(sheetImg, x0, y0, x1 - x0, y1 - y0);
      _chromaKeyAndDespill(cell);
      final outImg = _tightFitDownscale(
        cell,
        targetW: t.width,
        targetH: t.height,
      );

      final pngBytes = _encodePng(outImg);
      final outFile = File(t.outPath);
      outFile.parent.createSync(recursive: true);
      outFile.writeAsBytesSync(pngBytes);
      totalBytes += pngBytes.length;
      normalized[t.outPath] = outImg;
      stdout.writeln('Normalized ${t.outPath} (${t.width}x${t.height}, ${pngBytes.length} B)');
    }
  }

  stdout.writeln(
    'Done: ${normalized.length} sprites written (${(totalBytes / 1024).toStringAsFixed(1)} KB total).',
  );

  if (previewPath != null) {
    _writePreviewSheet(normalized, previewPath);
    stdout.writeln('Wrote Visual QA contact sheet to $previewPath');
  }
}

_Img _cropCell(_Img src, int x0, int y0, int w, int h) {
  final out = _Img(w, h);
  for (var y = 0; y < h; y++) {
    final sy = y0 + y;
    for (var x = 0; x < w; x++) {
      final sx = x0 + x;
      final si = src.idx(sx, sy);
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
  final distSq = dr * dr + dg * dg + db * db;
  if (distSq <= 78 * 78) return true;
  // Robust magenta dominance for JPEG compression halos around outlines
  final minRB = math.min(r, b);
  return minRB > 135 && g < 115 && (minRB - g) > 58;
}

void _chromaKeyAndDespill(_Img cell) {
  final w = cell.width;
  final h = cell.height;
  // Average 4 corner pixels as background reference
  final corners = <(int, int)>[
    (0, 0),
    (w - 1, 0),
    (0, h - 1),
    (w - 1, h - 1),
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

  // Border flood-fill removing exterior magenta background cleanly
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

  // Also clear isolated interior magenta holes (e.g. between bamboo stalks or weapon arms)
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final i = cell.idx(x, y);
      if (cell.pixels[i + 3] == 0) continue;
      final r = cell.pixels[i];
      final g = cell.pixels[i + 1];
      final b = cell.pixels[i + 2];
      final minRB = math.min(r, b);
      if (minRB > 165 && g < 95 && (minRB - g) > 85) {
        cell.pixels[i + 3] = 0;
      }
    }
  }

  // 2-pass magenta despill & fringe erosion on opaque pixels bordering transparency
  for (var pass = 0; pass < 2; pass++) {
    final toClear = <int>[];
    for (var y = 1; y < h - 1; y++) {
      for (var x = 1; x < w - 1; x++) {
        final p = y * w + x;
        final i = p * 4;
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
        if (minRB > g + 22 && minRB > 70) {
          if (pass == 0 && (minRB - g) > 42) {
            toClear.add(i + 3);
          } else {
            // Pull purple/pink fringe down into neutral dark ink
            final target = g;
            cell.pixels[i] = ((r + target) * 0.42).round().clamp(0, 255);
            cell.pixels[i + 2] = ((b + target) * 0.42).round().clamp(0, 255);
            cell.pixels[i + 1] = (g * 0.85).round().clamp(0, 255);
          }
        }
      }
    }
    for (final alphaIdx in toClear) {
      cell.pixels[alphaIdx] = 0;
    }
  }
}

_Img _tightFitDownscale(
  _Img cell, {
  required int targetW,
  required int targetH,
}) {
  const bottomMargin = 1;
  var minX = cell.width;
  var maxX = -1;
  var minY = cell.height;
  var maxY = -1;
  for (var y = 0; y < cell.height; y++) {
    for (var x = 0; x < cell.width; x++) {
      if (cell.pixels[cell.idx(x, y) + 3] > 0) {
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
        if (y < minY) minY = y;
        if (y > maxY) maxY = y;
      }
    }
  }

  final out = _Img(targetW, targetH);
  if (maxX < minX || maxY < minY) {
    return out;
  }

  final srcW = maxX - minX + 1;
  final srcH = maxY - minY + 1;
  final padSide = 1;
  final padTop = 1;
  final availW = math.max(1, targetW - padSide * 2);
  final availH = math.max(1, targetH - padTop - bottomMargin);
  final scale = math.min(availW / srcW, availH / srcH);
  final fitW = math.max(1, (srcW * scale).round());
  final fitH = math.max(1, (srcH * scale).round());
  final ox = ((targetW - fitW) / 2.0).round();
  final oy = targetH - bottomMargin - fitH;

  // Area-averaged downscale weighted by alpha, keeping sharp pixel edges with binary alpha
  for (var dy = 0; dy < fitH; dy++) {
    final sy0 = minY + (dy * srcH) / fitH;
    final sy1 = minY + ((dy + 1) * srcH) / fitH;
    final iy0 = sy0.floor().clamp(0, cell.height - 1);
    final iy1 = math.max(iy0 + 1, sy1.ceil().clamp(1, cell.height));
    for (var dx = 0; dx < fitW; dx++) {
      final sx0 = minX + (dx * srcW) / fitW;
      final sx1 = minX + ((dx + 1) * srcW) / fitW;
      final ix0 = sx0.floor().clamp(0, cell.width - 1);
      final ix1 = math.max(ix0 + 1, sx1.ceil().clamp(1, cell.width));

      var sumR = 0.0, sumG = 0.0, sumB = 0.0;
      var opaqueCount = 0;
      var totalCount = 0;
      for (var sy = iy0; sy < iy1; sy++) {
        for (var sx = ix0; sx < ix1; sx++) {
          final si = cell.idx(sx, sy);
          totalCount++;
          if (cell.pixels[si + 3] > 0) {
            opaqueCount++;
            sumR += cell.pixels[si];
            sumG += cell.pixels[si + 1];
            sumB += cell.pixels[si + 2];
          }
        }
      }
      if (totalCount == 0 || opaqueCount / totalCount < 0.36) {
        continue;
      }
      // Quantize gently to crisp retro steps while keeping full hue richness
      int quant(double v) => ((v / opaqueCount) / 8.0).round().clamp(0, 31) * 8;
      final r = quant(sumR).clamp(0, 255);
      final g = quant(sumG).clamp(0, 255);
      final b = quant(sumB).clamp(0, 255);
      out.setPixel(ox + dx, oy + dy, r, g, b, 255);
    }
  }

  return out;
}

void _writePreviewSheet(Map<String, _Img> sprites, String previewPath) {
  const scale = 3;
  const cols = 6;
  const cellW = 160;
  const cellH = 164;
  final rows = (sprites.length / cols).ceil();
  final sheet = _Img(cols * cellW + 16, rows * cellH + 16);
  sheet.fillRect(0, 0, sheet.width, sheet.height, 0x12, 0x14, 0x17, 255);

  var idx = 0;
  for (final entry in sprites.entries) {
    final col = idx % cols;
    final row = idx ~/ cols;
    final bx = 8 + col * cellW;
    final by = 8 + row * cellH;
    // Left half dark ink, right half muted village green to expose any halos
    sheet.fillRect(bx + 2, by + 2, cellW ~/ 2 - 2, cellH - 4, 0x18, 0x1B, 0x20, 255);
    sheet.fillRect(bx + cellW ~/ 2, by + 2, cellW ~/ 2 - 2, cellH - 4, 0x7A, 0x94, 0x4A, 255);

    final img = entry.value;
    final ox = bx + (cellW - img.width * scale) ~/ 2;
    final oy = by + (cellH - img.height * scale) ~/ 2;
    sheet.blitScaled(img, ox, oy, scale);
    idx++;
  }

  File(previewPath)
    ..parent.createSync(recursive: true)
    ..writeAsBytesSync(_encodePng(sheet));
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
