/// Immutable pointy-top axial hexagonal coordinate `(q, r)`.
class HexCoord {
  const HexCoord(this.q, this.r);

  factory HexCoord.fromKey(String key) {
    final parts = key.split(',');
    if (parts.length != 2) {
      throw FormatException('Invalid HexCoord key: $key');
    }
    return HexCoord(
      int.parse(parts[0].trim()),
      int.parse(parts[1].trim()),
    );
  }

  factory HexCoord.fromJson(Map<String, dynamic> json) {
    return HexCoord(
      (json['q'] as num).toInt(),
      (json['r'] as num).toInt(),
    );
  }

  final int q;
  final int r;

  String get key => '$q,$r';

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'q': q,
      'r': r,
    };
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is HexCoord && other.q == q && other.r == r;
  }

  @override
  int get hashCode => Object.hash(q, r);

  @override
  String toString() => 'HexCoord($q, $r)';
}
