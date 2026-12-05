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
  const PatrolArea({
    required this.id,
    required this.code,
    required this.name,
    required this.district,
    required this.distanceFromCompanyKm,
    required this.basePatrolKm,
  });

  final String id;
  final String code;
  final String name;
  final String district;

  /// One-way distance from depot (和平西路二段26號), range ~0.3 to 8.5 km.
  final double distanceFromCompanyKm;

  /// Typical base daily patrol mileage within this area for a standard rider.
  final double basePatrolKm;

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
  }) {
    return PatrolArea(
      id: id ?? this.id,
      code: code ?? this.code,
      name: name ?? this.name,
      district: district ?? this.district,
      distanceFromCompanyKm:
          (distanceFromCompanyKm ?? this.distanceFromCompanyKm).clamp(0.1, 8.5),
      basePatrolKm: (basePatrolKm ?? this.basePatrolKm).clamp(5.0, 120.0),
    );
  }
}
