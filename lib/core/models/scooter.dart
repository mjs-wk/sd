enum ScooterModelType {
  modelE,
  modelHong,
  modelGo,
  modelHua;

  String get label => switch (this) {
        ScooterModelType.modelE => 'EZ1 車型',
        ScooterModelType.modelHong => '宏 車型',
        ScooterModelType.modelGo => 'GO 新車型',
        ScooterModelType.modelHua => '中華 舊車型',
      };

  String get shortLabel => switch (this) {
        ScooterModelType.modelE => 'EZ1',
        ScooterModelType.modelHong => '宏',
        ScooterModelType.modelGo => 'GO',
        ScooterModelType.modelHua => '中華',
      };

  bool get isSwapRestricted => this == ScooterModelType.modelGo;

  bool get isCompanyBattery => this == ScooterModelType.modelHua;

  String get swapWindowText => switch (this) {
        ScooterModelType.modelGo => '僅 10:00–16:00 外部換電',
        ScooterModelType.modelHua => '公司充電（免外站／免統計電量）',
        ScooterModelType.modelE || ScooterModelType.modelHong => '全時段外部換電',
      };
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
