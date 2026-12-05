import 'dart:math' as math;

import '../models/officer.dart';
import '../models/patrol_area.dart';
import '../models/scooter.dart';

class SeedDataBundle {
  const SeedDataBundle({
    required this.areas,
    required this.scooters,
    required this.officers,
    required this.weeklyRoster,
  });

  final List<PatrolArea> areas;
  final List<Scooter> scooters;
  final List<Officer> officers;

  /// dayIndex (0=週一 .. 5=週六) -> { officerId: areaId (null = 休假) }
  final Map<int, Map<String, String?>> weeklyRoster;
}

class MockDataSeed {
  static const List<String> weekdayLabels = [
    '週一',
    '週二',
    '週三',
    '週四',
    '週五',
    '週六',
  ];

  static SeedDataBundle generate() {
    final areas = _generateAreas();
    final scooters = _generateScooters();
    final officers = _generateOfficers(areas);
    final roster = _generateWeeklyRoster(officers, areas);

    return SeedDataBundle(
      areas: areas,
      scooters: scooters,
      officers: officers,
      weeklyRoster: roster,
    );
  }

  /// 50 Taipei patrol sections radiating from 和平西路二段26號 (0.3 km) up to 敦煌路 (8.5 km).
  static List<PatrolArea> _generateAreas() {
    const rawAreas = <(String name, String district, double distKm, double baseKm)>[
      ('和平西路二段北側', '中正區', 0.3, 24),
      ('和平西路二段南側', '中正區', 0.4, 26),
      ('植物園博愛路周邊', '中正區', 0.6, 25),
      ('南海路建中周邊', '中正區', 0.8, 27),
      ('泉州街牯嶺街口', '中正區', 0.9, 24),
      ('中華路二段南機場', '中正區', 1.0, 30),
      ('莒光路萬華車站前', '萬華區', 1.2, 29),
      ('艋舺大道東段', '萬華區', 1.3, 28),
      ('三元街西藏路', '中正區', 1.4, 26),
      ('南昌路二段古亭', '中正區', 1.5, 31),
      ('重慶南路三段', '中正區', 1.6, 28),
      ('廣州街龍山寺周邊', '萬華區', 1.8, 32),
      ('和平西路三段', '萬華區', 1.9, 30),
      ('愛國西路小南門', '中正區', 2.0, 27),
      ('康定路祖師廟', '萬華區', 2.2, 31),
      ('西園路一段', '萬華區', 2.3, 29),
      ('羅斯福路二段', '中正區', 2.4, 33),
      ('延平南路中山堂', '中正區', 2.5, 28),
      ('寶慶路衡陽路', '中正區', 2.7, 30),
      ('漢中街西門商圈', '萬華區', 2.8, 35),
      ('成都路昆明街', '萬華區', 3.0, 34),
      ('重慶南路一段', '中正區', 3.1, 31),
      ('公園路襄陽路', '中正區', 3.2, 29),
      ('西園路二段東園', '萬華區', 3.4, 36),
      ('忠孝西路台北車站', '中正區', 3.5, 38),
      ('市民大道一段', '中正區', 3.8, 34),
      ('環河南路二段', '萬華區', 4.0, 37),
      ('長安西路太原路', '大同區', 4.2, 35),
      ('鄭州路後車站', '大同區', 4.4, 33),
      ('南京西路圓環', '大同區', 4.6, 36),
      ('承德路一段華陰街', '大同區', 4.7, 35),
      ('塔城街迪化街南', '大同區', 4.9, 34),
      ('天水路延平北路一段', '大同區', 5.1, 32),
      ('民生西路寧夏夜市', '大同區', 5.3, 38),
      ('重慶北路二段', '大同區', 5.5, 37),
      ('承德路二段雙連', '大同區', 5.7, 36),
      ('歸綏街延平北路二段', '大同區', 5.9, 35),
      ('錦西街民權西路', '大同區', 6.1, 39),
      ('涼州街迪化街北', '大同區', 6.3, 36),
      ('昌吉街大同區公所', '大同區', 6.5, 38),
      ('延平北路三段', '大同區', 6.8, 40),
      ('民族西路大龍峒', '大同區', 7.0, 39),
      ('重慶北路三段', '大同區', 7.2, 42),
      ('承德路三段圓山', '大同區', 7.4, 41),
      ('庫倫街保安宮周邊', '大同區', 7.6, 37),
      ('酒泉街大龍街', '大同區', 7.8, 38),
      ('哈密街孔廟周邊', '大同區', 8.0, 39),
      ('延平北路四段', '大同區', 8.2, 43),
      ('敦煌路東段', '大同區', 8.4, 42),
      ('敦煌路西段（最遠）', '大同區', 8.5, 44),
    ];

    return List.generate(rawAreas.length, (i) {
      final item = rawAreas[i];
      final numStr = (i + 1).toString().padLeft(2, '0');
      return PatrolArea(
        id: 'area_$numStr',
        code: 'A$numStr',
        name: item.$1,
        district: item.$2,
        distanceFromCompanyKm: item.$3,
        basePatrolKm: item.$4,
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
        final plateNum = (k + 1).toString().padLeft(2, '0');
        final plate = '${spec.$2}-$plateNum';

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

  /// Generates a 6-day weekly roster (Mon..Sat).
  static Map<int, Map<String, String?>> _generateWeeklyRoster(
    List<Officer> officers,
    List<PatrolArea> areas,
  ) {
    final roster = <int, Map<String, String?>>{};
    for (var day = 0; day < 6; day++) {
      final dayMap = <String, String?>{};
      final shiftOffset = day == 0
          ? 0
          : day == 1
              ? 0
              : day == 2
                  ? 3
                  : day == 3
                      ? 3
                      : day == 4
                          ? 7
                          : 10;
      for (var i = 0; i < officers.length; i++) {
        final area = areas[(i + shiftOffset) % areas.length];
        dayMap[officers[i].id] = area.id;
      }
      roster[day] = dayMap;
    }
    return roster;
  }
}
