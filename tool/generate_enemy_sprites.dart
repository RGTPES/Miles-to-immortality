import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

// Pure-Dart 32x32 pixel art generator for all 18 Region 1 enemies/Bosses + fallback.
// Style: Thủy Mặc Cổ Phong (mortal martial arts aesthetic, zero Xianxia glow/auras).
// Optional: --preview <path> writes a 3x nearest-neighbor contact sheet.

const int _size = 32;

final _Rgba _ink = _Rgba.hex(0xFF121417);
final _Rgba _shadow = const _Rgba(12, 14, 18, 120);
final _Rgba _skin = _Rgba.hex(0xFFD5A982);
final _Rgba _skinDark = _Rgba.hex(0xFF9F724F);
final _Rgba _parchment = _Rgba.hex(0xFFEAE0D5);
final _Rgba _bronze = _Rgba.hex(0xFF8C734B);
final _Rgba _bronzeHi = _Rgba.hex(0xFFC2A36B);
final _Rgba _gold = _Rgba.hex(0xFFE9C46A);
final _Rgba _cinnabar = _Rgba.hex(0xFFC84B31);
final _Rgba _cinnabarDark = _Rgba.hex(0xFF7D2919);
final _Rgba _jade = _Rgba.hex(0xFF3AAFA9);
final _Rgba _steel = _Rgba.hex(0xFF8C969E);
final _Rgba _steelDark = _Rgba.hex(0xFF4D555C);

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

  void ellipse(double cx, double cy, double rx, double ry, _Rgba c) {
    for (var py = (cy - ry - 1).floor(); py <= (cy + ry + 1).ceil(); py++) {
      for (var px = (cx - rx - 1).floor(); px <= (cx + rx + 1).ceil(); px++) {
        final dx = (px + 0.5 - cx) / rx;
        final dy = (py + 0.5 - cy) / ry;
        if (dx * dx + dy * dy <= 1.0) {
          set(px, py, c);
        }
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
        final hasNeighbor = copy[((y - 1) * width + x) * 4 + 3] > 200 ||
            copy[((y + 1) * width + x) * 4 + 3] > 200 ||
            copy[(y * width + (x - 1)) * 4 + 3] > 200 ||
            copy[(y * width + (x + 1)) * 4 + 3] > 200;
        if (hasNeighbor) set(x, y, border);
      }
    }
  }

  void groundShadow({double rx = 10}) {
    ellipse(16, 28, rx, 2.5, _shadow);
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
}

_Canvas _serpent({
  required _Rgba body,
  required _Rgba belly,
  required _Rgba eye,
  bool isBoss = false,
}) {
  final c = _Canvas(_size, _size);
  final s = isBoss ? 1.18 : 0.92;
  // Coiled tail base
  c.ellipse(16, 24, 9 * s, 3.8 * s, body);
  c.ellipse(16, 22, 6.5 * s, 3 * s, body);
  c.ellipse(17, 23, 4.5 * s, 1.8 * s, belly);
  // S-curved neck
  c.rect(isBoss ? 10 : 12, isBoss ? 12 : 14, isBoss ? 6 : 4, 10, body);
  c.rect(isBoss ? 13 : 14, isBoss ? 11 : 14, 2, 9, belly);
  // Head
  c.ellipse(isBoss ? 15 : 16, isBoss ? 10 : 13, 5.5 * s, 4 * s, body);
  c.rect(isBoss ? 20 : 20, isBoss ? 10 : 13, 4, 1, _cinnabar); // tongue
  c.set(isBoss ? 24 : 24, isBoss ? 9 : 12, _cinnabar);
  c.set(isBoss ? 24 : 24, isBoss ? 11 : 14, _cinnabar);
  // Eyes & crest for boss
  c.rect(isBoss ? 16 : 17, isBoss ? 8 : 11, 2, 2, eye);
  if (isBoss) {
    c.rect(12, 4, 2, 3, _gold);
    c.rect(15, 3, 2, 4, _cinnabar);
    c.rect(18, 4, 2, 3, _gold);
  }
  c.outline(_ink);
  c.groundShadow(rx: isBoss ? 12 : 9);
  return c;
}

_Canvas _quadruped({
  required _Rgba coat,
  required _Rgba dark,
  required _Rgba belly,
  required _Rgba eye,
  bool stripes = false,
  bool spots = false,
  bool tusks = false,
  bool isBoss = false,
}) {
  final c = _Canvas(_size, _size);
  // Tail
  c.line(8, 17, 4, isBoss ? 10 : 12, dark);
  c.set(4, isBoss ? 9 : 11, coat);
  // Legs
  c.rect(9, 21, 3, 7, dark);
  c.rect(13, 22, 3, 6, coat);
  c.rect(19, 21, 3, 7, dark);
  c.rect(22, 22, 3, 6, coat);
  // Body
  c.ellipse(16, 19, isBoss ? 9.5 : 8.2, isBoss ? 5.8 : 4.8, coat);
  c.ellipse(16, 22, 6.2, 2.2, belly);
  // Head
  final hx = isBoss ? 23.0 : 22.0;
  final hy = isBoss ? 13.0 : 15.0;
  c.ellipse(hx, hy, isBoss ? 5.8 : 4.8, isBoss ? 5.2 : 4.2, coat);
  // Ears
  c.rect((hx - 3).round(), (hy - 6).round(), 2, 3, dark);
  c.rect((hx + 1).round(), (hy - 6).round(), 2, 3, dark);
  // Snout + eye
  c.rect((hx + 3).round(), (hy + 1).round(), 3, 2, dark);
  c.rect((hx + 1).round(), (hy - 1).round(), 2, 2, eye);
  if (tusks) {
    c.line((hx + 4).round(), (hy + 2).round(), (hx + 6).round(), (hy - 1).round(), _parchment);
  }
  if (stripes) {
    c.rect(12, 15, 2, 5, dark);
    c.rect(16, 15, 2, 5, dark);
    c.rect(20, 16, 2, 4, dark);
  }
  if (spots) {
    c.rect(12, 16, 2, 2, dark);
    c.rect(17, 17, 2, 2, dark);
    c.rect(14, 20, 2, 2, dark);
  }
  if (isBoss) {
    // Mane / crown spikes
    c.rect(17, 9, 4, 4, dark);
    c.rect(19, 6, 2, 3, _cinnabar);
    c.rect(22, 6, 2, 2, _gold);
  }
  c.outline(_ink);
  c.groundShadow(rx: isBoss ? 12 : 10);
  return c;
}

_Canvas _warrior({
  required _Rgba armor,
  required _Rgba trim,
  required _Rgba hair,
  required _Rgba weapon,
  required _Rgba eye,
  bool hat = false,
  bool cape = false,
  bool helm = false,
  bool beard = false,
  bool heavyBlade = false,
  bool spear = false,
  bool twinRing = false,
  bool isBoss = false,
}) {
  final c = _Canvas(_size, _size);
  if (cape) {
    c.rect(8, 12, 16, 15, trim);
    c.rect(7, 16, 18, 11, trim);
  }
  // Boots & legs (clearly readable on dark backgrounds)
  c.rect(12, 22, 3, 5, armor);
  c.rect(17, 22, 3, 5, armor);
  c.rect(11, 26, 4, 2, _bronze);
  c.rect(17, 26, 4, 2, _bronze);
  // Torso
  c.rect(11, 13, 10, 9, armor);
  c.rect(11, 19, 10, 2, trim); // belt
  c.rect(15, 13, 2, 6, trim); // sash
  // Shoulders
  c.rect(9, 13, 3, 4, isBoss ? trim : armor);
  c.rect(20, 13, 3, 4, isBoss ? trim : armor);
  // Head (eyes positioned cleanly below hairline)
  c.ellipse(16, 9.5, 4.2, 4.0, _skin);
  c.rect(14, 10, 1, 1, eye);
  c.rect(17, 10, 1, 1, eye);
  if (beard) {
    c.rect(13, 12, 6, 2, hair);
    c.rect(15, 14, 2, 2, hair);
  }
  // Hair / Helm / Hat (stops above eyes at y<=8)
  if (helm) {
    c.ellipse(16, 6.0, 4.8, 2.6, armor);
    c.rect(12, 7, 8, 2, trim);
    c.rect(15, 2, 2, 3, isBoss ? _gold : _cinnabar);
  } else if (hat) {
    c.rect(8, 6, 16, 2, _bronze);
    c.rect(11, 4, 10, 2, _bronzeHi);
  } else {
    c.ellipse(16, 5.8, 4.6, 2.4, hair);
    c.rect(14, 2, 4, 2, hair); // topknot
    c.rect(13, 7, 6, 1, trim);
  }
  // Weapon on right hand
  if (spear) {
    c.line(23, 27, 25, 4, _bronze);
    c.rect(24, 2, 3, 4, weapon);
  } else if (heavyBlade) {
    c.line(22, 18, 26, 5, weapon);
    c.line(23, 18, 27, 6, weapon);
    c.rect(21, 18, 4, 2, _bronzeHi);
  } else if (twinRing) {
    c.line(8, 19, 5, 9, weapon);
    c.line(23, 19, 26, 9, weapon);
  } else {
    c.line(22, 19, 27, 9, weapon);
    c.rect(21, 18, 3, 2, _bronze);
  }
  // Boss subtle bronze crest mark above shoulders (pure martial badge, no Xianxia aura)
  if (isBoss) {
    c.rect(10, 12, 2, 2, _gold);
    c.rect(20, 12, 2, 2, _gold);
  }
  c.outline(_ink);
  c.groundShadow(rx: isBoss ? 10 : 8);
  return c;
}

Map<String, _Canvas> _buildAll() => <String, _Canvas>{
      'enemy_ran_luc_suoi': _serpent(
        body: _Rgba.hex(0xFF4D8A4E),
        belly: _Rgba.hex(0xFF9AC97E),
        eye: _gold,
      ),
      'enemy_soi_hoang_ven_suoi': _quadruped(
        coat: _Rgba.hex(0xFF6B6E73),
        dark: _Rgba.hex(0xFF3E4147),
        belly: _parchment,
        eye: _gold,
      ),
      'enemy_boss_mang_xa_suoi': _serpent(
        body: _Rgba.hex(0xFF285C54),
        belly: _jade,
        eye: _cinnabar,
        isBoss: true,
      ),
      'enemy_lon_rung_doc_nha': _quadruped(
        coat: _Rgba.hex(0xFF5D4638),
        dark: _Rgba.hex(0xFF36261E),
        belly: _Rgba.hex(0xFF8C715B),
        eye: _cinnabar,
        tusks: true,
      ),
      'enemy_bao_rung_ngoai_vi': _quadruped(
        coat: _Rgba.hex(0xFFC49245),
        dark: _Rgba.hex(0xFF3A2918),
        belly: _parchment,
        eye: _jade,
        spots: true,
      ),
      'enemy_boss_huyet_lang_vuong': _quadruped(
        coat: _Rgba.hex(0xFF5B3636),
        dark: _cinnabarDark,
        belly: _Rgba.hex(0xFFB38F86),
        eye: _cinnabar,
        isBoss: true,
      ),
      'enemy_thiet_sa_bang_do': _warrior(
        armor: _Rgba.hex(0xFF4A4E52),
        trim: _bronze,
        hair: _ink,
        weapon: _steel,
        eye: _ink,
        hat: true,
      ),
      'enemy_boss_thiet_sa_dau_muc': _warrior(
        armor: _Rgba.hex(0xFF32363A),
        trim: _cinnabar,
        hair: _ink,
        weapon: _steel,
        eye: _cinnabar,
        cape: true,
        heavyBlade: true,
        isBoss: true,
      ),
      'enemy_son_tac_dao_thu': _warrior(
        armor: _Rgba.hex(0xFF5E4735),
        trim: _cinnabarDark,
        hair: _Rgba.hex(0xFF2B231E),
        weapon: _steel,
        eye: _ink,
      ),
      'enemy_manh_ho_son_trai': _quadruped(
        coat: _Rgba.hex(0xFFC97B30),
        dark: _Rgba.hex(0xFF2D211A),
        belly: _parchment,
        eye: _gold,
        stripes: true,
      ),
      'enemy_boss_hac_phong_trai_chu': _warrior(
        armor: _Rgba.hex(0xFF2E2929),
        trim: _cinnabar,
        hair: _ink,
        weapon: _steel,
        eye: _gold,
        cape: true,
        beard: true,
        heavyBlade: true,
        isBoss: true,
      ),
      'enemy_lac_nhat_ho_ve': _warrior(
        armor: _Rgba.hex(0xFF574437),
        trim: _bronzeHi,
        hair: _ink,
        weapon: _steel,
        eye: _ink,
        helm: true,
        spear: true,
      ),
      'enemy_boss_lac_nhat_phu_chu': _warrior(
        armor: _Rgba.hex(0xFF7D2E20),
        trim: _gold,
        hair: _Rgba.hex(0xFF332E2D),
        weapon: _steel,
        eye: _gold,
        cape: true,
        beard: true,
        heavyBlade: true,
        isBoss: true,
      ),
      'enemy_cam_ve_hoang_do': _warrior(
        armor: _Rgba.hex(0xFF384A52),
        trim: _gold,
        hair: _ink,
        weapon: _steel,
        eye: _ink,
        helm: true,
        spear: true,
      ),
      'enemy_boss_thien_khai_tong_su': _warrior(
        armor: _Rgba.hex(0xFF283740),
        trim: _gold,
        hair: _Rgba.hex(0xFF9C9892),
        weapon: _jade,
        eye: _gold,
        cape: true,
        beard: true,
        twinRing: true,
        isBoss: true,
      ),
      'enemy_thu_lang_co_ve': _warrior(
        armor: _steelDark,
        trim: _bronze,
        hair: _steelDark,
        weapon: _steel,
        eye: _jade,
        helm: true,
        spear: true,
      ),
      'enemy_boss_hoang_lang_dai_tong_su': _warrior(
        armor: _Rgba.hex(0xFF262A2E),
        trim: _jade,
        hair: _parchment,
        weapon: _steel,
        eye: _jade,
        cape: true,
        helm: true,
        heavyBlade: true,
        isBoss: true,
      ),
      'enemy_boss_ho_gioi_co_vo_gia': _warrior(
        armor: _Rgba.hex(0xFF1F2429),
        trim: _gold,
        hair: _parchment,
        weapon: _gold,
        eye: _jade,
        cape: true,
        beard: true,
        twinRing: true,
        isBoss: true,
      ),
      'enemy_default': _warrior(
        armor: _steelDark,
        trim: _bronze,
        hair: _ink,
        weapon: _steel,
        eye: _skinDark,
      ),
    };

void main(List<String> args) {
  final outDir = Directory('assets/images/enemies')..createSync(recursive: true);
  final sprites = _buildAll();

  var totalBytes = 0;
  for (final entry in sprites.entries) {
    final png = _encodePng(entry.value);
    File('${outDir.path}/${entry.key}.png').writeAsBytesSync(png);
    totalBytes += png.length;
  }

  stdout.writeln(
    'Generated ${sprites.length} enemy PNG sprites (${(totalBytes / 1024).toStringAsFixed(1)} KB total).',
  );

  final previewIdx = args.indexOf('--preview');
  if (previewIdx != -1 && previewIdx + 1 < args.length) {
    const cols = 6;
    const cell = 36;
    const scale = 3;
    final rows = (sprites.length / cols).ceil();
    final sheet = _Canvas(cols * cell * scale + 16, rows * cell * scale + 16);
    sheet.rect(0, 0, sheet.width, sheet.height, _ink);
    var idx = 0;
    for (final s in sprites.values) {
      final col = idx % cols;
      final row = idx ~/ cols;
      sheet.blit(s, 8 + col * cell * scale, 8 + row * cell * scale, scale: scale);
      idx++;
    }
    File(args[previewIdx + 1])
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync(_encodePng(sheet));
    stdout.writeln('Wrote preview to ${args[previewIdx + 1]}');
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
      if ((crc & 1) != 0) {
        crc = (crc >> 1) ^ 0xEDB88320;
      } else {
        crc >>= 1;
      }
    }
  }
  return crc ^ 0xFFFFFFFF;
}
