class WeekDateUtils {
  /// Returns the Monday of the 7-day work week (Mon–Sun) containing [ref].
  static DateTime activeWorkWeekMonday(DateTime ref) {
    final d = DateTime(ref.year, ref.month, ref.day);
    return d.subtract(Duration(days: d.weekday - 1));
  }

  static String toIsoDate(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  static String toYearMonth(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    return '$y-$m';
  }

  static DateTime parseIsoDate(String iso) {
    final trimmed = iso.trim();
    final parsed = DateTime.tryParse(trimmed);
    if (parsed != null) {
      final local = parsed.isUtc ? parsed.toLocal() : parsed;
      return DateTime(local.year, local.month, local.day);
    }
    final normalized = trimmed.replaceAll('/', '-');
    final parts = normalized.split('-');
    if (parts.length != 3) return activeWorkWeekMonday(DateTime.now());
    final dayPart = parts[2].split('T').first.split(' ').first;
    return DateTime(
      int.tryParse(parts[0]) ?? DateTime.now().year,
      int.tryParse(parts[1]) ?? DateTime.now().month,
      int.tryParse(dayPart) ?? DateTime.now().day,
    );
  }

  static DateTime dateForWeekDay(String weekStartIso, int dayIndex) {
    return parseIsoDate(weekStartIso).add(Duration(days: dayIndex));
  }

  static String isoDateForWeekDay(String weekStartIso, int dayIndex) {
    return toIsoDate(dateForWeekDay(weekStartIso, dayIndex));
  }

  static String shortMonthDay(DateTime d) {
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$m/$day';
  }

  static String shiftWeek(String weekStartIso, int deltaWeeks) {
    return toIsoDate(parseIsoDate(weekStartIso).add(Duration(days: deltaWeeks * 7)));
  }

  static String formatWeekRange(String weekStartIso) {
    final mon = parseIsoDate(weekStartIso);
    final sun = mon.add(const Duration(days: 6));
    return '${mon.year}/${shortMonthDay(mon)} (週一) ～ ${shortMonthDay(sun)} (週日)';
  }

  static String relativeWeekBadge(String weekStartIso, DateTime now) {
    final baseMon = activeWorkWeekMonday(now);
    final targetMon = parseIsoDate(weekStartIso);
    final diffDays = targetMon.difference(baseMon).inDays;
    final diffWeeks = (diffDays / 7).round();
    if (diffWeeks == 0) return '本週';
    if (diffWeeks == 1) return '下週';
    if (diffWeeks == 2) return '下下週';
    if (diffWeeks == -1) return '上週';
    if (diffWeeks < -1) return '${-diffWeeks} 週前';
    return '$diffWeeks 週後';
  }
}

class HistoryRecord {
  const HistoryRecord({
    required this.dateIso,
    required this.weekStartIso,
    required this.weekdayLabel,
    required this.officerId,
    required this.officerNo,
    required this.officerName,
    required this.areaId,
    required this.areaCode,
    required this.areaName,
    required this.distanceKm,
    required this.scooterId,
    required this.plateNumber,
    required this.modelLabel,
    required this.estimatedDailyKm,
    required this.actualKm,
    required this.endBatteryBars,
    this.isOwnScooter = false,
  });

  final String dateIso; // YYYY-MM-DD
  final String weekStartIso; // Monday YYYY-MM-DD
  final String weekdayLabel;
  final String officerId;
  final String officerNo;
  final String officerName;
  final String areaId;
  final String areaCode;
  final String areaName;
  final double distanceKm;
  final String scooterId; // '' if own scooter
  final String plateNumber; // '自備電動車' if own scooter
  final String modelLabel;
  final double estimatedDailyKm;
  final double actualKm;
  final int endBatteryBars;
  final bool isOwnScooter;

  String get yearMonth => dateIso.length >= 7 ? dateIso.substring(0, 7) : '';

  Map<String, dynamic> toMap() => {
        'date': dateIso,
        'weekStart': weekStartIso,
        'weekday': weekdayLabel,
        'officerId': officerId,
        'officerNo': officerNo,
        'officerName': officerName,
        'areaId': areaId,
        'areaCode': areaCode,
        'areaName': areaName,
        'distanceKm': distanceKm,
        'scooterId': scooterId,
        'plateNumber': plateNumber,
        'model': modelLabel,
        'estimatedDailyKm': estimatedDailyKm,
        'actualKm': actualKm,
        'endBatteryBars': endBatteryBars,
        'isOwnScooter': isOwnScooter,
      };

  static HistoryRecord fromMap(Map<String, dynamic> m) {
    double asDouble(dynamic v) =>
        v is num ? v.toDouble() : (double.tryParse(v?.toString() ?? '') ?? 0.0);
    int asInt(dynamic v) =>
        v is num ? v.round() : (int.tryParse(v?.toString() ?? '') ?? 0);
    bool asBool(dynamic v) {
      if (v is bool) return v;
      final s = (v?.toString() ?? '').toLowerCase().trim();
      return s == 'true' || s == '1' || s == 'yes';
    }

    return HistoryRecord(
      dateIso: m['date']?.toString() ?? '',
      weekStartIso: m['weekStart']?.toString() ?? '',
      weekdayLabel: m['weekday']?.toString() ?? '',
      officerId: m['officerId']?.toString() ?? '',
      officerNo: m['officerNo']?.toString() ?? '',
      officerName: m['officerName']?.toString() ?? '',
      areaId: m['areaId']?.toString() ?? '',
      areaCode: m['areaCode']?.toString() ?? '',
      areaName: m['areaName']?.toString() ?? '',
      distanceKm: asDouble(m['distanceKm']),
      scooterId: m['scooterId']?.toString() ?? '',
      plateNumber: m['plateNumber']?.toString() ?? '',
      modelLabel: m['model']?.toString() ?? '',
      estimatedDailyKm: asDouble(m['estimatedDailyKm']),
      actualKm: asDouble(m['actualKm']),
      endBatteryBars: asInt(m['endBatteryBars']),
      isOwnScooter: asBool(m['isOwnScooter']),
    );
  }
}
