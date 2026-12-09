enum DistanceTier {
  near,
  medium,
  far;

  String get label => switch (this) {
        DistanceTier.near => '近距',
        DistanceTier.medium => '中距',
        DistanceTier.far => '遠距',
      };
}

class PatrolArea {
  static const List<String> nanxiZones = [
    '西門區',
    '南陽區',
    '古亭區',
    '大同區',
    '大同中山區',
  ];

  /// Maps legacy Taipei administrative district placeholders to 南西場's 5 operational zones.
  static String normalizeZone(String rawZone, {String areaCode = '', String areaName = ''}) {
    final trimmed = rawZone.trim();
    if (nanxiZones.contains(trimmed)) return trimmed;
    if (trimmed == '萬華區') return '西門區';
    if (trimmed == '中山區') return '大同中山區';
    if (trimmed == '中正區' || trimmed.isEmpty) {
      if (areaName.contains('台北車站') ||
          areaName.contains('襄陽') ||
          areaName.contains('公園路') ||
          areaName.contains('重慶南路一段') ||
          areaName.contains('寶慶') ||
          areaName.contains('衡陽') ||
          areaName.contains('市民大道')) {
        return '南陽區';
      }
      if (areaName.contains('中山堂') ||
          areaName.contains('延平南路') ||
          areaName.contains('小南門')) {
        return '西門區';
      }
      return '古亭區';
    }
    return trimmed;
  }

  const PatrolArea({
    required this.id,
    required this.code,
    required this.name,
    required this.district,
    required this.distanceFromCompanyKm,
    required this.basePatrolKm,
    this.routes = const [],
  });

  final String id;
  final String code;
  final String name;
  final String district;

  /// One-way distance from depot (南西場), range ~0.3 to 8.5 km.
  final double distanceFromCompanyKm;

  /// Typical base daily patrol mileage within this area for a standard rider.
  final double basePatrolKm;

  /// Multiple streets / sub-routes bundled inside this single patrol beat (e.g. A01 has 8 roads).
  final List<String> routes;

  int get routeCount => routes.length;

  String get routesSummary => routes.isEmpty ? name : routes.join('、');

  bool matchesQuery(String rawQuery) {
    final q = rawQuery.trim().toLowerCase();
    if (q.isEmpty) return true;
    return code.toLowerCase().contains(q) ||
        name.toLowerCase().contains(q) ||
        district.toLowerCase().contains(q) ||
        routes.any((r) => r.toLowerCase().contains(q));
  }

  /// Parses routes from either a JSON list or a delimited string (e.g. from Google Sheets).
  static List<String> parseRoutes(dynamic raw) {
    if (raw == null) return const [];
    if (raw is List) {
      return raw
          .map((e) => e.toString().trim())
          .where((s) => s.isNotEmpty)
          .toList();
    }
    final str = raw.toString().trim();
    if (str.isEmpty) return const [];
    return str
        .split(RegExp(r'[、,，|\r\n]+'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }

  DistanceTier get distanceTier {
    if (distanceFromCompanyKm <= 3.5) return DistanceTier.near;
    if (distanceFromCompanyKm <= 6.0) return DistanceTier.medium;
    return DistanceTier.far;
  }

  double get baseTotalDayKm => distanceFromCompanyKm * 2 + basePatrolKm;

  PatrolArea copyWith({
    String? id,
    String? code,
    String? name,
    String? district,
    double? distanceFromCompanyKm,
    double? basePatrolKm,
    List<String>? routes,
  }) {
    return PatrolArea(
      id: id ?? this.id,
      code: code ?? this.code,
      name: name ?? this.name,
      district: district ?? this.district,
      distanceFromCompanyKm:
          (distanceFromCompanyKm ?? this.distanceFromCompanyKm).clamp(0.1, 8.5),
      basePatrolKm: (basePatrolKm ?? this.basePatrolKm).clamp(5.0, 120.0),
      routes: routes ?? this.routes,
    );
  }
}
