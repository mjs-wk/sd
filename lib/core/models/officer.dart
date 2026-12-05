import 'patrol_area.dart';

class Officer {
  const Officer({
    required this.id,
    required this.employeeNo,
    required this.name,
    required this.mileageFactor,
    required this.defaultAreaId,
    this.isActive = true,
    this.usesOwnScooter = false,
  });

  final String id;
  final String employeeNo;
  final String name;

  /// Personal riding mileage multiplier (e.g. 0.80 = low mileage, 1.0 = average, 1.25 = high).
  final double mileageFactor;

  final String defaultAreaId;
  final bool isActive;

  /// True if this officer rides their own personal e-scooter (does not need a company scooter).
  final bool usesOwnScooter;

  String get habitLabel {
    if (mileageFactor <= 0.92) return '省里程';
    if (mileageFactor >= 1.10) return '高里程';
    return '標準里程';
  }

  /// Estimates total daily km for this officer patrolling [area]:
  /// round-trip commute from depot + personal patrol mileage.
  double estimateDailyKm(PatrolArea area) {
    final total = area.distanceFromCompanyKm * 2 + area.basePatrolKm * mileageFactor;
    return double.parse(total.toStringAsFixed(1));
  }

  Officer copyWith({
    String? id,
    String? employeeNo,
    String? name,
    double? mileageFactor,
    String? defaultAreaId,
    bool? isActive,
    bool? usesOwnScooter,
  }) {
    return Officer(
      id: id ?? this.id,
      employeeNo: employeeNo ?? this.employeeNo,
      name: name ?? this.name,
      mileageFactor: (mileageFactor ?? this.mileageFactor).clamp(0.6, 1.6),
      defaultAreaId: defaultAreaId ?? this.defaultAreaId,
      isActive: isActive ?? this.isActive,
      usesOwnScooter: usesOwnScooter ?? this.usesOwnScooter,
    );
  }
}
