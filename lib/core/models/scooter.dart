enum ScooterModelType {
  standardA,
  standardB,
  restrictedNew;

  String get label => switch (this) {
        ScooterModelType.standardA => '常規車型 A',
        ScooterModelType.standardB => '常規車型 B',
        ScooterModelType.restrictedNew => '新購受限車型 C',
      };

  String get shortLabel => switch (this) {
        ScooterModelType.standardA => '常規 A',
        ScooterModelType.standardB => '常規 B',
        ScooterModelType.restrictedNew => '受限 C',
      };

  bool get isSwapRestricted => this == ScooterModelType.restrictedNew;

  String get swapWindowText => isSwapRestricted ? '僅 10:00–16:00 換電' : '全時段隨時換電';
}

enum ScooterStatus {
  available,
  maintenance;

  String get label => switch (this) {
        ScooterStatus.available => '可用',
        ScooterStatus.maintenance => '維修中',
      };
}

class Scooter {
  const Scooter({
    required this.id,
    required this.plateNumber,
    required this.modelType,
    required this.batteryBars,
    required this.monthlyMileageKm,
    this.monthlyQuotaKm = 1600.0,
    required this.totalOdometerKm,
    this.status = ScooterStatus.available,
    this.note = '',
  });

  final String id;
  final String plateNumber;
  final ScooterModelType modelType;

  /// Remaining battery bars at end of previous day (1..5, 5 = full).
  final int batteryBars;

  /// Accumulated mileage in current billing month (km).
  final double monthlyMileageKm;

  /// Monthly mileage cap (default 1600 km).
  final double monthlyQuotaKm;

  /// Total lifetime odometer reading (km).
  final double totalOdometerKm;

  final ScooterStatus status;
  final String note;

  double get remainingQuotaKm => monthlyQuotaKm - monthlyMileageKm;

  double get usageRatio =>
      monthlyQuotaKm <= 0 ? 0 : (monthlyMileageKm / monthlyQuotaKm).clamp(0.0, 1.5);

  Scooter copyWith({
    String? id,
    String? plateNumber,
    ScooterModelType? modelType,
    int? batteryBars,
    double? monthlyMileageKm,
    double? monthlyQuotaKm,
    double? totalOdometerKm,
    ScooterStatus? status,
    String? note,
  }) {
    return Scooter(
      id: id ?? this.id,
      plateNumber: plateNumber ?? this.plateNumber,
      modelType: modelType ?? this.modelType,
      batteryBars: (batteryBars ?? this.batteryBars).clamp(1, 5),
      monthlyMileageKm: monthlyMileageKm ?? this.monthlyMileageKm,
      monthlyQuotaKm: monthlyQuotaKm ?? this.monthlyQuotaKm,
      totalOdometerKm: totalOdometerKm ?? this.totalOdometerKm,
      status: status ?? this.status,
      note: note ?? this.note,
    );
  }
}
