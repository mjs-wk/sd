class DispatchRuleConfig {
  const DispatchRuleConfig({
    this.companyAddress = '台北市和平西路二段26號',
    this.departTime = '08:30',
    this.ticketStartTime = '09:00',
    this.restrictedSwapStart = '10:00',
    this.restrictedSwapEnd = '16:00',
    this.maxServiceDistanceKm = 8.5,
    this.monthlyQuotaKm = 1600.0,
    this.workingDaysPerMonth = 26,
    this.currentWorkingDayOfMonth = 13,
    this.restrictedLowBatteryThreshold = 3,
    this.restrictedLowBatteryMaxDistanceKm = 3.5,
  });

  final String companyAddress;
  final String departTime;
  final String ticketStartTime;
  final String restrictedSwapStart;
  final String restrictedSwapEnd;
  final double maxServiceDistanceKm;
  final double monthlyQuotaKm;
  final int workingDaysPerMonth;
  final int currentWorkingDayOfMonth;

  /// Restricted model C with batteryBars <= this threshold cannot go beyond [restrictedLowBatteryMaxDistanceKm].
  final int restrictedLowBatteryThreshold;

  /// Maximum one-way distance (km) from depot allowed for low-battery Model C.
  final double restrictedLowBatteryMaxDistanceKm;

  double get idealMonthlyPacingKm {
    if (workingDaysPerMonth <= 0) return monthlyQuotaKm;
    return monthlyQuotaKm * (currentWorkingDayOfMonth / workingDaysPerMonth);
  }

  DispatchRuleConfig copyWith({
    double? monthlyQuotaKm,
    int? workingDaysPerMonth,
    int? currentWorkingDayOfMonth,
    int? restrictedLowBatteryThreshold,
    double? restrictedLowBatteryMaxDistanceKm,
  }) {
    return DispatchRuleConfig(
      companyAddress: companyAddress,
      departTime: departTime,
      ticketStartTime: ticketStartTime,
      restrictedSwapStart: restrictedSwapStart,
      restrictedSwapEnd: restrictedSwapEnd,
      maxServiceDistanceKm: maxServiceDistanceKm,
      monthlyQuotaKm: monthlyQuotaKm ?? this.monthlyQuotaKm,
      workingDaysPerMonth: workingDaysPerMonth ?? this.workingDaysPerMonth,
      currentWorkingDayOfMonth: (currentWorkingDayOfMonth ?? this.currentWorkingDayOfMonth)
          .clamp(1, workingDaysPerMonth ?? this.workingDaysPerMonth),
      restrictedLowBatteryThreshold:
          (restrictedLowBatteryThreshold ?? this.restrictedLowBatteryThreshold).clamp(1, 5),
      restrictedLowBatteryMaxDistanceKm:
          (restrictedLowBatteryMaxDistanceKm ?? this.restrictedLowBatteryMaxDistanceKm)
              .clamp(1.0, maxServiceDistanceKm),
    );
  }
}

class DispatchAssignment {
  const DispatchAssignment({
    required this.officerId,
    required this.areaId,
    required this.scooterId,
    required this.estimatedDailyKm,
    required this.projectedMonthlyKm,
    required this.matchReason,
    this.warnings = const [],
    this.isLocked = false,
  });

  final String officerId;
  final String areaId;
  final String scooterId;
  final double estimatedDailyKm;
  final double projectedMonthlyKm;
  final String matchReason;
  final List<String> warnings;
  final bool isLocked;

  bool get hasWarning => warnings.isNotEmpty;

  DispatchAssignment copyWith({
    String? scooterId,
    double? estimatedDailyKm,
    double? projectedMonthlyKm,
    String? matchReason,
    List<String>? warnings,
    bool? isLocked,
  }) {
    return DispatchAssignment(
      officerId: officerId,
      areaId: areaId,
      scooterId: scooterId ?? this.scooterId,
      estimatedDailyKm: estimatedDailyKm ?? this.estimatedDailyKm,
      projectedMonthlyKm: projectedMonthlyKm ?? this.projectedMonthlyKm,
      matchReason: matchReason ?? this.matchReason,
      warnings: warnings ?? this.warnings,
      isLocked: isLocked ?? this.isLocked,
    );
  }
}

class EndOfDayRecord {
  const EndOfDayRecord({
    required this.scooterId,
    required this.actualKm,
    required this.remainingBatteryBars,
  });

  final String scooterId;
  final double actualKm;
  final int remainingBatteryBars;
}
