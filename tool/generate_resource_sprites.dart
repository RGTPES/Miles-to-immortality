import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

// Pure-Dart 32x32 pixel sprite generator for all 20 Region 1 gatherable materials + default fallback.
// Visual hierarchy:
// - 7 herbs: distinct leaf/flower/root silhouettes
// - 5 ores: escalating rock + metallic/crystal veins
// - 4 fish: distinct body color & fin shapes
// - 4 tiered Mortal-Realm woods: clearly progressing from bright pine -> chestnut lim -> iron-banded thiết mộc -> deep ebony huyền mộc

const int _size = 32;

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
}

class _Canvas {
  _Canvas(this.width, this.height) : pixels = Uint8List(width * height * 4);

  final int width;
  final int height;
  final Uint8List pixels;

  void set(int x, int y, _Rgba c) {
    if (x < 0 || y < 0 || x >= width || y >= height || c.a <= 0) return;
    final i = (y * width + x) * 4;
    pixels[i] = c.r;
    pixels[i + 1] = c.g;
    pixels[i + 2] = c.b;
    pixels[i + 3] = c.a;
  }

  void rect(int x, int y, int w, int h, _Rgba c) {
    for (var py = y; py < y + h; py++) {
      for (var px = x; px < x + w; px++) {
        set(px, py, c);
      }
    }
  }

  void circle(int cx, int cy, int r, _Rgba c) {
    for (var py = cy - r; py <= cy + r; py++) {
      for (var px = cx - r; px <= cx + r; px++) {
        final dx = px - cx;
        final dy = py - cy;
        if (dx * dx + dy * dy <= r * r) set(px, py, c);
      }
    }
  }

  void ellipse(int cx, int cy, int rx, int ry, _Rgba c) {
    for (var py = cy - ry; py <= cy + ry; py++) {
      for (var px = cx - rx; px <= cx + rx; px++) {
        final nx = (px - cx) / rx;
        final ny = (py - cy) / ry;
        if (nx * nx + ny * ny <= 1.0) set(px, py, c);
      }
    }
  }

  void line(int x0, int y0, int x1, int y1, _Rgba c) {
    var dx = (x1 - x0).abs();
    var sx = x0 < x1 ? 1 : -1;
    var dy = -(y1 - y0).abs();
    var sy = y0 < y1 ? 1 : -1;
    var err = dx + dy;
    var x = x0;
    var y = y0;
    while (true) {
      set(x, y, c);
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

  void outline(_Rgba border) {
    final copy = Uint8List.fromList(pixels);
    for (var y = 1; y < height - 1; y++) {
      for (var x = 1; x < width - 1; x++) {
        final i = (y * width + x) * 4;
        if (copy[i + 3] != 0) continue;
        final hit = copy[((y - 1) * width + x) * 4 + 3] > 200 ||
            copy[((y + 1) * width + x) * 4 + 3] > 200 ||
            copy[(y * width + (x - 1)) * 4 + 3] > 200 ||
            copy[(y * width + (x + 1)) * 4 + 3] > 200;
        if (hit) set(x, y, border);
      }
    }
  }

  void blit(_Canvas src, int ox, int oy, {int scale = 1}) {
    for (var y = 0; y < src.height; y++) {
      for (var x = 0; x < src.width; x++) {
        final i = (y * src.width + x) * 4;
        if (src.pixels[i + 3] == 0) continue;
        final c = _Rgba(src.pixels[i], src.pixels[i + 1], src.pixels[i + 2], src.pixels[i + 3]);
        for (var sy = 0; sy < scale; sy++) {
          for (var sx = 0; sx < scale; sx++) {
            set(ox + x * scale + sx, oy + y * scale + sy, c);
          }
        }
      }
    }
  }
}

// --- HERBS ---
_Canvas _coChiHuyet() {
  final c = _Canvas(_size, _size);
  final dark = _Rgba.hex(0xFF336638);
  final mid = _Rgba.hex(0xFF53A354);
  final hi = _Rgba.hex(0xFF8CD97A);
  // Clump of healing grass blades + tiny crimson tips
  c.rect(14, 10, 3, 16, mid);
  c.rect(15, 8, 2, 18, hi);
  c.line(14, 24, 7, 13, dark);
  c.line(14, 23, 8, 12, mid);
  c.line(17, 24, 24, 14, dark);
  c.line(17, 23, 23, 13, mid);
  c.line(12, 25, 10, 18, hi);
  c.line(19, 25, 22, 18, hi);
  c.circle(15, 8, 2, _cinnabar);
  c.set(7, 12, _cinnabarHi);
  c.set(24, 13, _cinnabarHi);
  c.ellipse(16, 26, 7, 2, _Rgba.hex(0xFF4F3E2A));
  c.outline(_ink);
  return c;
}

_Canvas _reHoangTinh() {
  final c = _Canvas(_size, _size);
  final rootDark = _Rgba.hex(0xFF8D6A2E);
  final root = _Rgba.hex(0xFFD0A34E);
  final rootHi = _Rgba.hex(0xFFEED082);
  // Plump golden-brown tuber root + 2 green sprouts
  c.ellipse(15, 21, 6, 4, root);
  c.ellipse(19, 19, 4, 3, rootHi);
  c.ellipse(11, 22, 3, 3, rootDark);
  c.line(11, 24, 7, 28, rootDark);
  c.line(16, 24, 14, 28, rootDark);
  c.line(21, 22, 25, 27, rootDark);
  c.rect(15, 9, 2, 9, _Rgba.hex(0xFF457D46));
  c.ellipse(11, 10, 4, 2, _Rgba.hex(0xFF5CA859));
  c.ellipse(20, 9, 4, 2, _Rgba.hex(0xFF7FD176));
  c.outline(_ink);
  return c;
}

_Canvas _xichHuyetHoa() {
  final c = _Canvas(_size, _size);
  // Vivid crimson wildflower
  c.rect(15, 14, 2, 14, _Rgba.hex(0xFF396B3D));
  c.ellipse(11, 21, 4, 2, _Rgba.hex(0xFF4E8F4E));
  c.ellipse(21, 20, 4, 2, _Rgba.hex(0xFF4E8F4E));
  c.circle(16, 8, 4, _cinnabar);
  c.circle(10, 12, 4, _cinnabarDark);
  c.circle(22, 12, 4, _cinnabar);
  c.circle(13, 15, 3, _cinnabarDark);
  c.circle(19, 15, 3, _cinnabar);
  c.circle(16, 11, 3, _cinnabarHi);
  c.circle(16, 11, 1, _gold);
  c.outline(_ink);
  return c;
}

_Canvas _nhanSamRung() {
  final c = _Canvas(_size, _size);
  // Classic ginseng body + forked legs + red berry crown
  c.ellipse(16, 17, 4, 5, _parchmentDim);
  c.ellipse(15, 16, 2, 3, _parchment);
  c.line(13, 21, 9, 28, _bronzeHi);
  c.line(14, 21, 11, 28, _parchmentDim);
  c.line(18, 21, 23, 28, _bronzeHi);
  c.line(19, 21, 21, 28, _parchmentDim);
  c.line(12, 16, 7, 20, _bronzeHi);
  c.line(20, 16, 25, 20, _bronzeHi);
  c.rect(15, 8, 2, 5, _Rgba.hex(0xFF417543));
  c.ellipse(10, 9, 4, 2, _Rgba.hex(0xFF5CA65A));
  c.ellipse(22, 9, 4, 2, _Rgba.hex(0xFF5CA65A));
  c.circle(16, 6, 2, _cinnabarHi);
  c.outline(_ink);
  return c;
}

_Canvas _hoCotThao() {
  final c = _Canvas(_size, _size);
  // Rigid bone-white stems with amber-green serrated spikes
  c.line(16, 27, 16, 6, _parchmentDim);
  c.line(16, 24, 9, 10, _parchment);
  c.line(16, 24, 23, 10, _parchment);
  for (final y in <int>[8, 12, 16, 20]) {
    c.rect(13, y, 6, 2, _Rgba.hex(0xFF8FB07C));
  }
  c.circle(9, 9, 2, _gold);
  c.circle(23, 9, 2, _gold);
  c.circle(16, 6, 2, _parchment);
  c.ellipse(16, 27, 6, 2, _bronzeDark);
  c.outline(_ink);
  return c;
}

_Canvas _haThuO() {
  final c = _Canvas(_size, _size);
  // Dark earthy century tuber with winding vine and leafy crest
  c.ellipse(16, 20, 7, 6, _Rgba.hex(0xFF5A3B2B));
  c.ellipse(14, 18, 4, 4, _Rgba.hex(0xFF7B543F));
  c.ellipse(18, 22, 4, 3, _Rgba.hex(0xFF432A1F));
  c.rect(12, 19, 3, 2, _bronzeHi);
  c.line(16, 14, 11, 9, _jadeDark);
  c.line(11, 9, 20, 6, _jade);
  c.circle(10, 9, 3, _Rgba.hex(0xFF47875B));
  c.circle(21, 7, 3, _Rgba.hex(0xFF5EAB72));
  c.circle(16, 10, 2, _cinnabar);
  c.outline(_ink);
  return c;
}

_Canvas _thatDiepLau() {
  final c = _Canvas(_size, _size);
  // Rare 7-leaf radial medicinal herb with pale gold center
  c.rect(15, 16, 2, 12, _jadeDark);
  const leaves = <List<int>>[
    <int>[16, 8],
    <int>[22, 10],
    <int>[24, 15],
    <int>[20, 20],
    <int>[12, 20],
    <int>[8, 15],
    <int>[10, 10],
  ];
  for (final l in leaves) {
    c.circle(l[0], l[1], 3, _jade);
    c.set(l[0], l[1] - 1, _jadeHi);
  }
  c.circle(16, 14, 4, _cinnabarDark);
  c.circle(16, 14, 2, _gold);
  c.outline(_ink);
  return c;
}

// --- ORES ---
_Canvas _makeOre(_Rgba rockDark, _Rgba rock, _Rgba rockHi, _Rgba vein, _Rgba glint) {
  final c = _Canvas(_size, _size);
  c.ellipse(16, 20, 11, 7, rockDark);
  c.ellipse(15, 16, 9, 7, rock);
  c.circle(12, 13, 5, rockHi);
  c.circle(21, 16, 5, rock);
  c.ellipse(18, 22, 6, 4, rockDark);
  // Sharp ore crystal/metallic facets
  c.rect(10, 12, 4, 4, vein);
  c.rect(11, 12, 2, 2, glint);
  c.rect(17, 15, 5, 4, vein);
  c.rect(18, 16, 2, 2, glint);
  c.rect(14, 20, 4, 3, vein);
  c.set(22, 13, glint);
  c.outline(_ink);
  return c;
}

// --- FISH ---
_Canvas _makeFish(_Rgba bodyDark, _Rgba body, _Rgba belly, _Rgba fin) {
  final c = _Canvas(_size, _size);
  // Curved fish silhouette angled slightly upward
  c.ellipse(15, 16, 9, 5, body);
  c.ellipse(15, 18, 7, 2, belly);
  c.rect(10, 12, 10, 2, bodyDark);
  // Tail fin
  c.line(23, 16, 28, 10, fin);
  c.line(23, 16, 28, 22, fin);
  c.rect(24, 13, 3, 6, bodyDark);
  // Dorsal & pectoral fins
  c.rect(12, 8, 6, 4, fin);
  c.rect(14, 17, 4, 3, fin);
  // Eye & gill
  c.circle(9, 15, 2, _ink);
  c.set(9, 14, _parchment);
  c.line(12, 13, 12, 19, bodyDark);
  c.outline(_ink);
  return c;
}

_Canvas _luonDam() {
  final c = _Canvas(_size, _size);
  final dark = _Rgba.hex(0xFF423A24);
  final mid = _Rgba.hex(0xFF6B5D38);
  final belly = _Rgba.hex(0xFFC2A36B);
  // Sinuous marsh eel coiled in an S shape
  for (var x = 6; x <= 25; x++) {
    final t = (x - 6) / 19.0;
    final y = (16 + math.sin(t * math.pi * 2) * 4.2).round();
    c.circle(x, y, x < 10 ? 3 : (x > 22 ? 1 : 2), mid);
    c.set(x, y - 1, dark);
    c.set(x, y + 1, belly);
  }
  c.set(8, 16, _ink);
  c.set(8, 15, _gold);
  c.outline(_ink);
  return c;
}

// --- TIERED WOODS ---
_Canvas _makeWood({
  required _Rgba barkDark,
  required _Rgba bark,
  required _Rgba barkHi,
  required _Rgba cutOuter,
  required _Rgba cutInner,
  _Rgba? leafAccent,
  _Rgba? bandColor,
  _Rgba? axeBlade,
}) {
  final c = _Canvas(_size, _size);
  // Stacked log pile / angled felled trunk with clear ring cross-section
  // Back log (clean cylinder aligned to cut face)
  c.rect(10, 9, 12, 7, bark);
  c.rect(10, 9, 12, 2, barkHi);
  c.rect(10, 14, 12, 2, barkDark);
  c.ellipse(10, 12, 2, 3, barkDark);
  c.ellipse(22, 12, 3, 4, cutOuter);
  c.ellipse(22, 12, 1, 2, cutInner);
  // Front thick log
  c.rect(5, 16, 17, 9, bark);
  c.rect(5, 16, 17, 2, barkHi);
  c.rect(5, 22, 17, 3, barkDark);
  c.ellipse(22, 20, 4, 5, cutOuter);
  c.ellipse(22, 20, 2, 3, cutInner);
  // Side end cap
  c.ellipse(6, 20, 2, 4, barkDark);

  if (bandColor != null) {
    c.rect(11, 15, 2, 11, bandColor);
    c.rect(17, 15, 2, 11, bandColor);
  }
  if (leafAccent != null) {
    c.circle(9, 10, 3, leafAccent);
    c.circle(13, 8, 2, leafAccent);
    c.set(12, 7, _Rgba.hex(0xFF8FD985));
  }
  if (axeBlade != null) {
    // Woodcutter hatchet lodged cleanly in log top
    c.line(15, 16, 9, 6, _bronzeHi);
    c.rect(12, 11, 5, 5, axeBlade);
    c.rect(13, 12, 2, 2, _parchment);
  }
  c.outline(_ink);
  return c;
}

Map<String, _Canvas> _buildAllResources() => <String, _Canvas>{
      // Herbs (7)
      'item_mat_co_chi_huyet': _coChiHuyet(),
      'item_mat_re_hoang_tinh': _reHoangTinh(),
      'item_mat_xich_huyet_hoa': _xichHuyetHoa(),
      'item_mat_nhan_sam_rung': _nhanSamRung(),
      'item_mat_ho_cot_thao': _hoCotThao(),
      'item_mat_ha_thu_o': _haThuO(),
      'item_mat_that_diep_lau': _thatDiepLau(),
      // Ores (5)
      'item_mat_sat_tho': _makeOre(
        _Rgba.hex(0xFF42464A),
        _Rgba.hex(0xFF6A6F75),
        _Rgba.hex(0xFF8F969C),
        _Rgba.hex(0xFF9E7052),
        _Rgba.hex(0xFFD6A07C),
      ),
      'item_mat_hac_thiet': _makeOre(
        _Rgba.hex(0xFF23272B),
        _Rgba.hex(0xFF3E444A),
        _Rgba.hex(0xFF5D666E),
        _Rgba.hex(0xFF262A30),
        _Rgba.hex(0xFFA0AEB8),
      ),
      'item_mat_dong_den': _makeOre(
        _Rgba.hex(0xFF3B2D22),
        _Rgba.hex(0xFF5E4735),
        _Rgba.hex(0xFF82654C),
        _bronze,
        _gold,
      ),
      'item_mat_tinh_thiet': _makeOre(
        _Rgba.hex(0xFF34454E),
        _Rgba.hex(0xFF556E7A),
        _Rgba.hex(0xFF7D9BA8),
        _jade,
        _jadeHi,
      ),
      'item_mat_huyen_cuong': _makeOre(
        _Rgba.hex(0xFF1A1E24),
        _Rgba.hex(0xFF2E3540),
        _Rgba.hex(0xFF4E5869),
        _gold,
        _parchment,
      ),
      // Fish (4)
      'item_mat_ca_suoi': _makeFish(
        _Rgba.hex(0xFF2A6273),
        _Rgba.hex(0xFF4A9AB0),
        _parchment,
        _jadeHi,
      ),
      'item_mat_luon_dam': _luonDam(),
      'item_mat_ngan_ngu': _makeFish(
        _Rgba.hex(0xFF6B7B85),
        _Rgba.hex(0xFFB3C4CF),
        _parchment,
        _jadeHi,
      ),
      'item_mat_huyet_ly_ngu': _makeFish(
        _cinnabarDark,
        _cinnabar,
        _gold,
        _cinnabarHi,
      ),
      // Woods (4 clear tiers)
      'item_mat_go_thong': _makeWood(
        barkDark: _Rgba.hex(0xFF5E4229),
        bark: _Rgba.hex(0xFF8C643E),
        barkHi: _Rgba.hex(0xFFB58657),
        cutOuter: _Rgba.hex(0xFFD9B782),
        cutInner: _Rgba.hex(0xFFA67B48),
        leafAccent: _Rgba.hex(0xFF49854D),
      ),
      'item_mat_go_lim': _makeWood(
        barkDark: _Rgba.hex(0xFF3E2417),
        bark: _Rgba.hex(0xFF663B25),
        barkHi: _Rgba.hex(0xFF8C5336),
        cutOuter: _Rgba.hex(0xFFC2905B),
        cutInner: _Rgba.hex(0xFF7D4E2B),
        axeBlade: _Rgba.hex(0xFF9AA3AB),
      ),
      'item_mat_go_thiet_moc': _makeWood(
        barkDark: _Rgba.hex(0xFF2C2B2D),
        bark: _Rgba.hex(0xFF4D4745),
        barkHi: _Rgba.hex(0xFF706763),
        cutOuter: _bronzeHi,
        cutInner: _bronzeDark,
        bandColor: _Rgba.hex(0xFF8D99A1),
      ),
      'item_mat_go_huyen_moc': _makeWood(
        barkDark: _Rgba.hex(0xFF1A171C),
        bark: _Rgba.hex(0xFF302A36),
        barkHi: _Rgba.hex(0xFF504559),
        cutOuter: _gold,
        cutInner: _cinnabarDark,
        bandColor: _bronzeHi,
      ),
      // Fallback
      'resource_default': _makeOre(
        _bronzeDark,
        _bronze,
        _bronzeHi,
        _jade,
        _parchment,
      ),
    };

void main(List<String> args) {
  final outDir = Directory('assets/images/resources')..createSync(recursive: true);
  final resources = _buildAllResources();

  var totalBytes = 0;
  for (final entry in resources.entries) {
    final png = _encodePng(entry.value);
    File('${outDir.path}/${entry.key}.png').writeAsBytesSync(png);
    totalBytes += png.length;
  }

  stdout.writeln(
    'Generated ${resources.length} resource PNG assets (${(totalBytes / 1024).toStringAsFixed(1)} KB total).',
  );

  final previewIdx = args.indexOf('--preview');
  if (previewIdx != -1 && previewIdx + 1 < args.length) {
    final cols = 7;
    final rows = (resources.length / cols).ceil();
    final cell = _size * 2 + 8;
    final sheet = _Canvas(cols * cell + 8, rows * cell + 8);
    sheet.rect(0, 0, sheet.width, sheet.height, _ink);
    var i = 0;
    for (final c in resources.values) {
      final col = i % cols;
      final row = i ~/ cols;
      sheet.blit(c, 8 + col * cell, 8 + row * cell, scale: 2);
      i++;
    }
    File(args[previewIdx + 1])
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync(_encodePng(sheet));
    stdout.writeln('Wrote resource preview contact sheet to ${args[previewIdx + 1]}');
  }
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
      crc = (crc & 1) != 0 ? (crc >> 1) ^ 0xEDB88320 : crc >> 1;
    }
  }
  return crc ^ 0xFFFFFFFF;
}
