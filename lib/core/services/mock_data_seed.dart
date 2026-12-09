import 'dart:math' as math;

import '../models/history_models.dart';
import '../models/officer.dart';
import '../models/patrol_area.dart';
import '../models/scooter.dart';

class SeedDataBundle {
  const SeedDataBundle({
    required this.areas,
    required this.scooters,
    required this.officers,
    required this.rostersByWeek,
    required this.initialWeekStartIso,
    required this.historyRecords,
  });

  final List<PatrolArea> areas;
  final List<Scooter> scooters;
  final List<Officer> officers;

  /// weekStartIso ('YYYY-MM-DD' Monday) -> dayIndex (0=週一..5=週六) -> { officerId: areaId? }
  final Map<String, Map<int, Map<String, String?>>> rostersByWeek;
  final String initialWeekStartIso;
  final List<HistoryRecord> historyRecords;
}

class MockDataSeed {
  static const List<String> weekdayLabels = [
    '週一',
    '週二',
    '週三',
    '週四',
    '週五',
    '週六',
    '週日(假日)',
  ];

  static SeedDataBundle generate({DateTime? referenceDate}) {
    final now = referenceDate ?? DateTime.now();
    final thisWeekMon = WeekDateUtils.activeWorkWeekMonday(now);
    final thisWeekIso = WeekDateUtils.toIsoDate(thisWeekMon);
    final prevWeekIso = WeekDateUtils.shiftWeek(thisWeekIso, -1);
    final nextWeekIso = WeekDateUtils.shiftWeek(thisWeekIso, 1);

    final areas = _generateAreas();
    final scooters = _generateScooters();
    final officers = _generateOfficers(areas);

    final rostersByWeek = <String, Map<int, Map<String, String?>>>{
      prevWeekIso: _generateSingleWeekRoster(officers, areas, weekSeedShift: 0),
      thisWeekIso: _generateSingleWeekRoster(officers, areas, weekSeedShift: 2),
      nextWeekIso: _generateSingleWeekRoster(officers, areas, weekSeedShift: 4),
    };

    final history = _generateSampleHistory(
      now: now,
      officers: officers,
      areas: areas,
      scooters: scooters,
    );

    return SeedDataBundle(
      areas: areas,
      scooters: scooters,
      officers: officers,
      rostersByWeek: rostersByWeek,
      initialWeekStartIso: thisWeekIso,
      historyRecords: history,
    );
  }

  /// 50 南西場 patrol sections grouped by 南西場's 5 operational zones:
  /// 西門區、南陽區、古亭區、大同區、大同中山區 (0.3 km up to 敦煌路 8.5 km).
  static List<PatrolArea> _generateAreas() {
    const rawAreas = <(String name, String district, double distKm, double baseKm)>[
      ('和平西路二段北側', '古亭區', 0.3, 24),
      ('和平西路二段南側', '古亭區', 0.4, 26),
      ('植物園博愛路周邊', '古亭區', 0.6, 25),
      ('南海路建中周邊', '古亭區', 0.8, 27),
      ('泉州街牯嶺街口', '古亭區', 0.9, 24),
      ('中華路二段南機場', '古亭區', 1.0, 30),
      ('莒光路萬華車站前', '西門區', 1.2, 29),
      ('艋舺大道東段', '西門區', 1.3, 28),
      ('三元街西藏路', '古亭區', 1.4, 26),
      ('南昌路二段古亭', '古亭區', 1.5, 31),
      ('重慶南路三段', '古亭區', 1.6, 28),
      ('廣州街龍山寺周邊', '西門區', 1.8, 32),
      ('和平西路三段', '西門區', 1.9, 30),
      ('愛國西路小南門', '西門區', 2.0, 27),
      ('康定路祖師廟', '西門區', 2.2, 31),
      ('西園路一段', '西門區', 2.3, 29),
      ('羅斯福路二段', '古亭區', 2.4, 33),
      ('延平南路中山堂', '西門區', 2.5, 28),
      ('寶慶路衡陽路', '南陽區', 2.7, 30),
      ('漢中街西門商圈', '西門區', 2.8, 35),
      ('成都路昆明街', '西門區', 3.0, 34),
      ('重慶南路一段', '南陽區', 3.1, 31),
      ('公園路襄陽路', '南陽區', 3.2, 29),
      ('西園路二段東園', '西門區', 3.4, 36),
      ('忠孝西路台北車站', '南陽區', 3.5, 38),
      ('市民大道一段', '南陽區', 3.8, 34),
      ('環河南路二段', '西門區', 4.0, 37),
      ('長安西路太原路', '南陽區', 4.2, 35),
      ('鄭州路後車站', '南陽區', 4.4, 33),
      ('南京西路圓環', '大同區', 4.6, 36),
      ('承德路一段華陰街', '南陽區', 4.7, 35),
      ('塔城街迪化街南', '大同區', 4.9, 34),
      ('天水路延平北路一段', '大同區', 5.1, 32),
      ('民生西路寧夏夜市', '大同區', 5.3, 38),
      ('重慶北路二段', '大同區', 5.5, 37),
      ('承德路二段雙連', '大同中山區', 5.7, 36),
      ('歸綏街延平北路二段', '大同區', 5.9, 35),
      ('錦西街民權西路', '大同中山區', 6.1, 39),
      ('涼州街迪化街北', '大同區', 6.3, 36),
      ('昌吉街大同區公所', '大同區', 6.5, 38),
      ('延平北路三段', '大同區', 6.8, 40),
      ('民族西路大龍峒', '大同區', 7.0, 39),
      ('重慶北路三段', '大同中山區', 7.2, 42),
      ('承德路三段圓山', '大同中山區', 7.4, 41),
      ('庫倫街保安宮周邊', '大同中山區', 7.6, 37),
      ('酒泉街大龍街', '大同中山區', 7.8, 38),
      ('哈密街孔廟周邊', '大同中山區', 8.0, 39),
      ('延平北路四段', '大同區', 8.2, 43),
      ('敦煌路東段', '大同中山區', 8.4, 42),
      ('敦煌路西段（最遠）', '大同區', 8.5, 44),
    ];

    const sampleRoutesByCode = <String, List<String>>{
      'A01': [
        '和平西路二段北側',
        '博愛路南段',
        '泉州街北段',
        '寧波西街西段',
        '南海路西側',
        '重慶南路二段巷',
        '汀州路一段北',
        '廈門街北側',
      ],
      'A20': [
        '漢中街',
        '成都路',
        '昆明街',
        '峨眉街',
        '武昌街二段',
        '西寧南路',
        '康定路北段',
        '內江街',
      ],
      'A25': [
        '忠孝西路一段',
        '南陽街',
        '許昌街',
        '信陽街',
        '懷寧街',
        '公園路',
        '館前路',
        '青島西路',
      ],
    };

    const zoneSubRoadPool = <String, List<String>>{
      '古亭區': ['和平西路二段', '南海路', '泉州街', '牯嶺街', '南昌路二段', '羅斯福路二段', '三元街', '重慶南路三段', '同安街', '金門街'],
      '西門區': ['漢中街', '成都路', '昆明街', '峨眉街', '康定路', '廣州街', '西園路一段', '莒光路', '艋舺大道', '內江街'],
      '南陽區': ['南陽街', '許昌街', '寶慶路', '衡陽路', '襄陽路', '公園路', '懷寧街', '華陰街', '市民大道一段', '太原路'],
      '大同區': ['南京西路', '迪化街', '民生西路', '寧夏路', '重慶北路二段', '延平北路二段', '歸綏街', '涼州街', '昌吉街', '民族西路'],
      '大同中山區': ['承德路二段', '錦西街', '民權西路', '承德路三段', '庫倫街', '酒泉街', '哈密街', '撫順街', '敦煌路東段', '雙連街'],
    };

    return List.generate(rawAreas.length, (i) {
      final item = rawAreas[i];
      final numStr = (i + 1).toString().padLeft(2, '0');
      final code = 'A$numStr';
      final preset = sampleRoutesByCode[code];
      final List<String> routes;
      if (preset != null) {
        routes = preset;
      } else {
        final pool = zoneSubRoadPool[item.$2] ?? const <String>[];
        final count = 5 + (i % 4); // 5..8 routes per beat
        final built = <String>[item.$1];
        for (var k = 0; k < pool.length && built.length < count; k++) {
          final cand = pool[(i + k) % pool.length];
          if (!built.contains(cand)) built.add(cand);
        }
        routes = built;
      }
      return PatrolArea(
        id: 'area_$numStr',
        code: code,
        name: item.$1,
        district: item.$2,
        distanceFromCompanyKm: item.$3,
        basePatrolKm: item.$4,
        routes: routes,
      );
    });
  }

  /// 54 company scooters:
  /// - E: 13 輛 (全時段外部換電)
  /// - 宏: 10 輛 (全時段外部換電)
  /// - GO: 18 輛 (新車型，僅 10:00–16:00 前可外部換電)
  /// - 華: 13 輛 (舊型車，電池置於公司內充電換電，免跑外部換電站)
  static List<Scooter> _generateScooters() {
    final rng = math.Random(202605);
    final list = <Scooter>[];

    const specs = <(ScooterModelType type, String prefix, int count)>[
      (ScooterModelType.modelE, 'E', 13),
      (ScooterModelType.modelHong, '宏', 10),
      (ScooterModelType.modelGo, 'GO', 18),
      (ScooterModelType.modelHua, '華', 13),
    ];

    const presetGoBars = [
      2, 3, 3, 2, 3, 3, 3, 2, 4, 5, 4, 5, 4, 5, 4, 5, 4, 5,
    ];

    var globalIndex = 0;
    for (final spec in specs) {
      for (var k = 0; k < spec.$3; k++) {
        globalIndex++;
        final idStr = globalIndex.toString().padLeft(2, '0');
        final plate = 'EMA-${1000 + globalIndex}';

        final int battery = switch (spec.$1) {
          ScooterModelType.modelGo => presetGoBars[k % presetGoBars.length],
          ScooterModelType.modelHua => 5, // 公司內充飽電池，出發前直接更換滿電
          _ => 2 + rng.nextInt(4),
        };

        final baseMonthly = 600.0 + ((globalIndex - 1) % 11) * 52.0 + rng.nextInt(80);
        final monthlyKm =
            double.parse(baseMonthly.clamp(520.0, 1240.0).toStringAsFixed(1));
        final totalOdo = double.parse(
          ((spec.$1 == ScooterModelType.modelGo ? 1600 : 11500) +
                  globalIndex * 190 +
                  monthlyKm)
              .toStringAsFixed(1),
        );

        list.add(
          Scooter(
            id: 'scooter_$idStr',
            plateNumber: plate,
            modelType: spec.$1,
            batteryBars: battery,
            monthlyMileageKm: monthlyKm,
            monthlyQuotaKm: 1600.0,
            totalOdometerKm: totalOdo,
          ),
        );
      }
    }

    return list;
  }

  /// 50 officers (including 4 officers riding their own personal e-scooters).
  static List<Officer> _generateOfficers(List<PatrolArea> areas) {
    const surnames = [
      '林', '陳', '張', '李', '王', '黃', '吳', '劉', '蔡', '楊',
      '許', '鄭', '謝', '郭', '洪', '邱', '曾', '廖', '賴', '徐',
      '周', '葉', '蘇', '莊', '江', '呂', '何', '羅', '高', '蕭',
      '潘', '朱', '簡', '鍾', '彭', '游', '詹', '胡', '施', '沈',
      '余', '盧', '梁', '趙', '顏', '柯', '翁', '魏', '孫', '戴',
    ];
    const givenNames = [
      '志明', '雅婷', '家豪', '淑芬', '俊傑', '怡君', '建宏', '美玲', '冠宇', '佳穎',
      '宗翰', '惠雯', '柏翰', '佩珊', '承恩', '靜宜', '宇軒', '婉婷', '子豪', '欣怡',
      '明哲', '雅雯', '偉倫', '思妤', '文傑', '宜庭', '柏廷', '郁婷', '信宏', '詩涵',
      '政宏', '佳蓉', '家瑋', '品妍', '建華', '淑惠', '志偉', '芳瑜', '哲瑋', '玉婷',
      '啟明', '曉琪', '國華', '秀英', '文豪', '嘉欣', '健銘', '婷婷', '智翔', '敏慧',
    ];
    const factors = [
      0.82, 0.86, 0.90, 0.94, 0.98, 1.00, 1.04, 1.08, 1.15, 1.22,
    ];
    // 4 officers riding their own personal electric scooters
    const ownScooterIndices = {3, 13, 23, 33};

    return List.generate(50, (i) {
      final numStr = (i + 1).toString().padLeft(2, '0');
      return Officer(
        id: 'officer_$numStr',
        employeeNo: 'OP-$numStr',
        name: '${surnames[i]}${givenNames[i]}',
        mileageFactor: factors[i % factors.length],
        defaultAreaId: areas[i].id,
        usesOwnScooter: ownScooterIndices.contains(i),
      );
    });
  }

  /// Generates a 7-day weekly roster (Mon–Sat + Sun 假日班) with optional week shift.
  static Map<int, Map<String, String?>> _generateSingleWeekRoster(
    List<Officer> officers,
    List<PatrolArea> areas, {
    int weekSeedShift = 0,
  }) {
    final roster = <int, Map<String, String?>>{};
    for (var day = 0; day < 7; day++) {
      final dayMap = <String, String?>{};
      final shiftOffset = weekSeedShift +
          (day == 0
              ? 0
              : day == 1
                  ? 0
                  : day == 2
                      ? 3
                      : day == 3
                          ? 3
                          : day == 4
                              ? 7
                              : day == 5
                                  ? 10
                                  : 12);
      for (var i = 0; i < officers.length; i++) {
        // Sunday (day == 6) is 假日班: sample ~30 officers on holiday duty, rest off.
        if (day == 6 && (i + weekSeedShift) % 5 >= 3) {
          dayMap[officers[i].id] = null;
        } else {
          final area = areas[(i + shiftOffset) % areas.length];
          dayMap[officers[i].id] = area.id;
        }
      }
      roster[day] = dayMap;
    }
    return roster;
  }

  /// Generates realistic historical records across last week, last month, and two months ago
  /// so management can immediately test multi-month & past-week background lookup.
  static List<HistoryRecord> _generateSampleHistory({
    required DateTime now,
    required List<Officer> officers,
    required List<PatrolArea> areas,
    required List<Scooter> scooters,
  }) {
    final rng = math.Random(20261206);
    final baseMon = WeekDateUtils.activeWorkWeekMonday(now);

    // 6 representative sample workdays across:
    // - 上週 (last week Mon & Fri)
    // - 上個月 (1 month ago: 2 workdays)
    // - 上上個月 (2 months ago: 2 workdays)
    final prevMonth1 = DateTime(now.year, now.month - 1, 10);
    final prevMonth2 = DateTime(now.year, now.month - 1, 20);
    final twoMonthsAgo1 = DateTime(now.year, now.month - 2, 12);
    final twoMonthsAgo2 = DateTime(now.year, now.month - 2, 22);

    DateTime normalizeToWorkday(DateTime d) =>
        d.weekday == DateTime.sunday ? d.add(const Duration(days: 1)) : d;

    final sampleDates = <DateTime>[
      baseMon.subtract(const Duration(days: 3)), // 上週五
      baseMon.subtract(const Duration(days: 7)), // 上週一
      normalizeToWorkday(prevMonth2),
      normalizeToWorkday(prevMonth1),
      normalizeToWorkday(twoMonthsAgo2),
      normalizeToWorkday(twoMonthsAgo1),
    ];

    final records = <HistoryRecord>[];
    for (var dIdx = 0; dIdx < sampleDates.length; dIdx++) {
      final date = sampleDates[dIdx];
      final dateIso = WeekDateUtils.toIsoDate(date);
      final weekStartIso = WeekDateUtils.toIsoDate(
        date.subtract(Duration(days: date.weekday - 1)),
      );
      final weekdayLabel = weekdayLabels[(date.weekday - 1).clamp(0, 6)];

      var scooterCursor = dIdx * 3;
      for (var i = 0; i < officers.length; i++) {
        final officer = officers[i];
        final area = areas[(i + dIdx * 4) % areas.length];
        final estKm = officer.estimateDailyKm(area);
        final jitter = (rng.nextDouble() - 0.5) * 6.0;
        final actualKm =
            double.parse((estKm + jitter).clamp(14.0, 88.0).toStringAsFixed(1));

        if (officer.usesOwnScooter) {
          records.add(
            HistoryRecord(
              dateIso: dateIso,
              weekStartIso: weekStartIso,
              weekdayLabel: weekdayLabel,
              officerId: officer.id,
              officerNo: officer.employeeNo,
              officerName: officer.name,
              areaId: area.id,
              areaCode: area.code,
              areaName: area.name,
              distanceKm: area.distanceFromCompanyKm,
              scooterId: '',
              plateNumber: '自備電動車',
              modelLabel: '自備電動車',
              estimatedDailyKm: estKm,
              actualKm: actualKm,
              endBatteryBars: 0,
              isOwnScooter: true,
            ),
          );
        } else {
          final scooter = scooters[scooterCursor % scooters.length];
          scooterCursor++;
          final endBars =
              scooter.modelType.isCompanyBattery ? 0 : 2 + rng.nextInt(4);
          records.add(
            HistoryRecord(
              dateIso: dateIso,
              weekStartIso: weekStartIso,
              weekdayLabel: weekdayLabel,
              officerId: officer.id,
              officerNo: officer.employeeNo,
              officerName: officer.name,
              areaId: area.id,
              areaCode: area.code,
              areaName: area.name,
              distanceKm: area.distanceFromCompanyKm,
              scooterId: scooter.id,
              plateNumber: scooter.plateNumber,
              modelLabel: scooter.modelType.label,
              estimatedDailyKm: estKm,
              actualKm: actualKm,
              endBatteryBars: endBars,
            ),
          );
        }
      }
    }

    return records;
  }
}
