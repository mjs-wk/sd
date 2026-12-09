import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/dispatch_models.dart';
import '../models/history_models.dart';
import '../models/officer.dart';
import '../models/patrol_area.dart';
import '../models/scooter.dart';

class CloudSyncConfig {
  const CloudSyncConfig({
    this.scriptUrl = '',
    this.accessToken = 'scooter2026',
  });

  final String scriptUrl;
  final String accessToken;

  bool get isConfigured => scriptUrl.trim().startsWith('http');
}

class SyncPayload {
  const SyncPayload({
    required this.scooters,
    required this.officers,
    required this.areas,
    required this.rostersByWeek,
    required this.ruleConfig,
    required this.selectedWeekStartIso,
    required this.selectedDayIndex,
    required this.historyRecords,
  });

  final List<Scooter> scooters;
  final List<Officer> officers;
  final List<PatrolArea> areas;
  final Map<String, Map<int, Map<String, String?>>> rostersByWeek;
  final DispatchRuleConfig ruleConfig;
  final String selectedWeekStartIso;
  final int selectedDayIndex;
  final List<HistoryRecord> historyRecords;
}

class CloudSyncResult {
  const CloudSyncResult({
    required this.ok,
    required this.message,
    this.empty = false,
    this.conflict = false,
    this.serverVersion,
    this.serverUpdatedAt,
    this.payload,
  });

  final bool ok;
  final String message;
  final bool empty;
  final bool conflict;
  final int? serverVersion;
  final String? serverUpdatedAt;
  final SyncPayload? payload;
}

class CloudSyncService {
  static const String _kLocalStateKey = 'scooter_dispatch_state_v5';
  static const String _kCloudUrlKey = 'scooter_dispatch_cloud_url';
  static const String _kCloudTokenKey = 'scooter_dispatch_cloud_token';
  static const String _kCloudVersionKey = 'scooter_dispatch_cloud_version';
  static const String _kCloudUpdatedAtKey = 'scooter_dispatch_cloud_updated_at';

  static Future<({int version, String updatedAt})> loadCloudVersion() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return (
        version: prefs.getInt(_kCloudVersionKey) ?? 0,
        updatedAt: prefs.getString(_kCloudUpdatedAtKey) ?? '',
      );
    } catch (_) {
      return (version: 0, updatedAt: '');
    }
  }

  static Future<void> saveCloudVersion(int version, String updatedAt) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_kCloudVersionKey, version);
      await prefs.setString(_kCloudUpdatedAtKey, updatedAt);
    } catch (_) {}
  }

  static Future<CloudSyncConfig> loadCloudConfig() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return CloudSyncConfig(
        scriptUrl: prefs.getString(_kCloudUrlKey) ?? '',
        accessToken: prefs.getString(_kCloudTokenKey) ?? 'scooter2026',
      );
    } catch (_) {
      return const CloudSyncConfig();
    }
  }

  static Future<void> saveCloudConfig(CloudSyncConfig config) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kCloudUrlKey, config.scriptUrl.trim());
      await prefs.setString(_kCloudTokenKey, config.accessToken.trim());
    } catch (_) {}
  }

  static Future<void> saveLocal(SyncPayload payload) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStr = jsonEncode(_encodeData(payload));
      await prefs.setString(_kLocalStateKey, jsonStr);
    } catch (_) {}
  }

  static Future<SyncPayload?> loadLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kLocalStateKey);
      if (raw == null || raw.isEmpty) return null;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return _decodeData(map);
    } catch (_) {
      return null;
    }
  }

  static Future<void> clearLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_kLocalStateKey);
    } catch (_) {}
  }

  static Future<CloudSyncResult> pullFromGoogleSheets(CloudSyncConfig config) async {
    if (!config.isConfigured) {
      return const CloudSyncResult(
        ok: false,
        message: '請先於「雲端設定」填入 Google Apps Script 網址',
      );
    }

    try {
      final baseUri = Uri.parse(config.scriptUrl.trim());
      final uri = baseUri.replace(
        queryParameters: {
          ...baseUri.queryParameters,
          'token': config.accessToken.trim(),
        },
      );

      final response = await http.get(uri).timeout(const Duration(seconds: 25));
      if (response.statusCode != 200) {
        return CloudSyncResult(
          ok: false,
          message: '連線失敗（HTTP ${response.statusCode}），請確認部署權限為「所有人」',
        );
      }

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      if (decoded['ok'] != true) {
        return CloudSyncResult(
          ok: false,
          message: decoded['error']?.toString() ?? '讀取失敗',
        );
      }

      if (decoded['empty'] == true) {
        return CloudSyncResult(
          ok: true,
          empty: true,
          serverVersion: 0,
          message: decoded['message']?.toString() ?? '試算表尚無資料',
        );
      }

      final data = decoded['data'] as Map<String, dynamic>;
      final payload = _decodeData(data);
      final serverVer = decoded['version'] is num
          ? (decoded['version'] as num).round()
          : int.tryParse(decoded['version']?.toString() ?? '') ?? 1;
      final serverTime = decoded['updatedAt']?.toString() ?? '';
      return CloudSyncResult(
        ok: true,
        serverVersion: serverVer,
        serverUpdatedAt: serverTime,
        message:
            '已從 Google 試算表載入最新版（v$serverVer · ${payload.rostersByWeek.length} 週排班、${payload.historyRecords.length} 筆歷史）',
        payload: payload,
      );
    } catch (e) {
      return CloudSyncResult(
        ok: false,
        message: '讀取發生錯誤：$e',
      );
    }
  }

  static Future<CloudSyncResult> pushToGoogleSheets({
    required CloudSyncConfig config,
    required SyncPayload payload,
    required List<Map<String, dynamic>> exportedAssignments,
    required int expectedVersion,
    bool force = false,
  }) async {
    if (!config.isConfigured) {
      return const CloudSyncResult(
        ok: false,
        message: '請先於「雲端設定」填入 Google Apps Script 網址',
      );
    }

    try {
      final uri = Uri.parse(config.scriptUrl.trim());
      final bodyMap = {
        'token': config.accessToken.trim(),
        'expectedVersion': expectedVersion,
        'force': force,
        'data': {
          ..._encodeData(payload),
          'assignments': exportedAssignments,
        },
      };

      final response = await http
          .post(
            uri,
            headers: const {'Content-Type': 'text/plain;charset=utf-8'},
            body: jsonEncode(bodyMap),
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode != 200 && response.statusCode != 302) {
        return CloudSyncResult(
          ok: false,
          message: '寫入失敗（HTTP ${response.statusCode}）',
        );
      }

      if (response.body.trim().startsWith('{')) {
        final decoded = jsonDecode(response.body) as Map<String, dynamic>;
        if (decoded['ok'] != true) {
          final isConflict = decoded['conflict'] == true;
          final sVer = decoded['serverVersion'] is num
              ? (decoded['serverVersion'] as num).round()
              : int.tryParse(decoded['serverVersion']?.toString() ?? '');
          return CloudSyncResult(
            ok: false,
            conflict: isConflict,
            serverVersion: sVer,
            serverUpdatedAt: decoded['serverUpdatedAt']?.toString(),
            message: decoded['error']?.toString() ?? '寫入被拒絕',
          );
        }

        final nextVer = decoded['version'] is num
            ? (decoded['version'] as num).round()
            : int.tryParse(decoded['version']?.toString() ?? '') ??
                (expectedVersion + 1);
        final updatedAt = decoded['updatedAt']?.toString() ?? '';
        return CloudSyncResult(
          ok: true,
          serverVersion: nextVer,
          serverUpdatedAt: updatedAt,
          message: decoded['message']?.toString() ??
              '已成功同步寫回 Google 試算表（版本 v$nextVer）',
        );
      }

      return CloudSyncResult(
        ok: true,
        serverVersion: expectedVersion + 1,
        message: '已成功同步寫回 Google 試算表（含多週排班與歷史紀錄分頁）',
      );
    } catch (e) {
      return CloudSyncResult(
        ok: false,
        message: '同步寫入失敗：$e',
      );
    }
  }

  static Map<String, dynamic> _encodeData(SyncPayload payload) {
    final officerNames = {for (final o in payload.officers) o.id: o.name};
    final rosterRows = <Map<String, dynamic>>[];

    final sortedWeeks = payload.rostersByWeek.keys.toList()..sort();
    for (final weekStart in sortedWeeks) {
      final weekMap = payload.rostersByWeek[weekStart] ?? {};
      for (final o in payload.officers) {
        final row = <String, dynamic>{
          'weekStart': weekStart,
          'officerId': o.id,
          'officerName': officerNames[o.id] ?? '',
        };
        for (var d = 0; d < 7; d++) {
          row['day$d'] = weekMap[d]?[o.id] ?? '';
        }
        rosterRows.add(row);
      }
    }

    return {
      'scooters': payload.scooters
          .map(
            (s) => {
              'id': s.id,
              'plateNumber': s.plateNumber,
              'modelType': s.modelType.name,
              'batteryBars': s.batteryBars,
              'monthlyMileageKm': s.monthlyMileageKm,
              'monthlyQuotaKm': s.monthlyQuotaKm,
              'totalOdometerKm': s.totalOdometerKm,
              'status': s.status.name,
              'note': s.note,
            },
          )
          .toList(),
      'officers': payload.officers
          .map(
            (o) => {
              'id': o.id,
              'employeeNo': o.employeeNo,
              'name': o.name,
              'mileageFactor': o.mileageFactor,
              'defaultAreaId': o.defaultAreaId,
              'isActive': o.isActive,
              'usesOwnScooter': o.usesOwnScooter,
            },
          )
          .toList(),
      'areas': payload.areas
          .map(
            (a) => {
              'id': a.id,
              'code': a.code,
              'name': a.name,
              'district': a.district,
              'distanceFromCompanyKm': a.distanceFromCompanyKm,
              'basePatrolKm': a.basePatrolKm,
              'routes': a.routes.join('、'),
            },
          )
          .toList(),
      'roster': rosterRows,
      'config': {
        'monthlyQuotaKm': payload.ruleConfig.monthlyQuotaKm,
        'workingDaysPerMonth': payload.ruleConfig.workingDaysPerMonth,
        'currentWorkingDayOfMonth': payload.ruleConfig.currentWorkingDayOfMonth,
        'restrictedLowBatteryThreshold':
            payload.ruleConfig.restrictedLowBatteryThreshold,
        'restrictedLowBatteryMaxDistanceKm':
            payload.ruleConfig.restrictedLowBatteryMaxDistanceKm,
        'selectedWeekStartIso': payload.selectedWeekStartIso,
        'selectedDayIndex': payload.selectedDayIndex,
      },
      'history': payload.historyRecords.map((h) => h.toMap()).toList(),
    };
  }

  static SyncPayload _decodeData(Map<String, dynamic> map) {
    double asDouble(dynamic v, double fallback) {
      if (v is num) return v.toDouble();
      return double.tryParse(v?.toString() ?? '') ?? fallback;
    }

    int asInt(dynamic v, int fallback) {
      if (v is num) return v.round();
      return int.tryParse(v?.toString() ?? '') ?? fallback;
    }

    bool asBool(dynamic v, bool fallback) {
      if (v is bool) return v;
      final s = (v?.toString() ?? '').toLowerCase().trim();
      if (s == 'true' || s == '1' || s == 'yes') return true;
      if (s == 'false' || s == '0' || s == 'no') return false;
      return fallback;
    }

    final defaultWeekIso =
        WeekDateUtils.toIsoDate(WeekDateUtils.activeWorkWeekMonday(DateTime.now()));

    final scootersRaw = (map['scooters'] as List<dynamic>? ?? []);
    final scooters = scootersRaw.map((e) {
      final m = Map<String, dynamic>.from(e as Map);
      final modelStr = m['modelType']?.toString() ?? '';
      final model = switch (modelStr) {
        'modelE' || 'E' || 'E 車型' || 'EZ1' || 'EZ1 車型' || 'standardA' =>
          ScooterModelType.modelE,
        'modelHong' || '宏' || '宏 車型' || 'standardB' => ScooterModelType.modelHong,
        'modelGo' || 'GO' || 'GO 新車型' || 'restrictedNew' => ScooterModelType.modelGo,
        'modelHua' || '華' || '華 車型' || '華 舊型車' || '中華' || '中華 舊車型' =>
          ScooterModelType.modelHua,
        _ => ScooterModelType.modelE,
      };
      final statusStr = m['status']?.toString() ?? '';
      final status = statusStr == ScooterStatus.maintenance.name || statusStr == '維修中'
          ? ScooterStatus.maintenance
          : ScooterStatus.available;
      return Scooter(
        id: m['id']?.toString() ?? '',
        plateNumber: m['plateNumber']?.toString() ?? '',
        modelType: model,
        batteryBars: asInt(m['batteryBars'], 5).clamp(1, 5),
        monthlyMileageKm: asDouble(m['monthlyMileageKm'], 0),
        monthlyQuotaKm: asDouble(m['monthlyQuotaKm'], 1600),
        totalOdometerKm: asDouble(m['totalOdometerKm'], 0),
        status: status,
        note: m['note']?.toString() ?? '',
      );
    }).toList();

    final areasRaw = (map['areas'] as List<dynamic>? ?? []);
    final areas = areasRaw.map((e) {
      final m = Map<String, dynamic>.from(e as Map);
      final code = m['code']?.toString() ?? '';
      final name = m['name']?.toString() ?? '';
      return PatrolArea(
        id: m['id']?.toString() ?? '',
        code: code,
        name: name,
        district: PatrolArea.normalizeZone(
          m['district']?.toString() ?? '',
          areaCode: code,
          areaName: name,
        ),
        distanceFromCompanyKm: asDouble(m['distanceFromCompanyKm'], 1.0),
        basePatrolKm: asDouble(m['basePatrolKm'], 30.0),
        routes: PatrolArea.parseRoutes(m['routes']),
      );
    }).toList();

    final officersRaw = (map['officers'] as List<dynamic>? ?? []);
    final officers = officersRaw.map((e) {
      final m = Map<String, dynamic>.from(e as Map);
      return Officer(
        id: m['id']?.toString() ?? '',
        employeeNo: m['employeeNo']?.toString() ?? '',
        name: m['name']?.toString() ?? '',
        mileageFactor: asDouble(m['mileageFactor'], 1.0),
        defaultAreaId:
            m['defaultAreaId']?.toString() ?? (areas.isNotEmpty ? areas.first.id : ''),
        isActive: asBool(m['isActive'], true),
        usesOwnScooter: asBool(m['usesOwnScooter'], false),
      );
    }).toList();

    final rostersByWeek = <String, Map<int, Map<String, String?>>>{};
    final rosterRaw = (map['roster'] as List<dynamic>? ?? []);
    for (final e in rosterRaw) {
      final m = Map<String, dynamic>.from(e as Map);
      final oid = m['officerId']?.toString() ?? '';
      if (oid.isEmpty) continue;
      final weekRaw = m['weekStart']?.toString().trim() ?? '';
      final weekKey = weekRaw.isEmpty ? defaultWeekIso : weekRaw;
      rostersByWeek[weekKey] ??= {for (var d = 0; d < 7; d++) d: {}};
      for (var d = 0; d < 7; d++) {
        final rawArea = m['day$d']?.toString().trim() ?? '';
        rostersByWeek[weekKey]![d]![oid] = rawArea.isEmpty ? null : rawArea;
      }
    }

    final cfgMap = Map<String, dynamic>.from(map['config'] as Map? ?? {});
    final ruleConfig = const DispatchRuleConfig().copyWith(
      monthlyQuotaKm: asDouble(cfgMap['monthlyQuotaKm'], 1600.0),
      workingDaysPerMonth: asInt(cfgMap['workingDaysPerMonth'], 30),
      currentWorkingDayOfMonth: asInt(cfgMap['currentWorkingDayOfMonth'], 13),
      restrictedLowBatteryThreshold: asInt(cfgMap['restrictedLowBatteryThreshold'], 3),
      restrictedLowBatteryMaxDistanceKm:
          asDouble(cfgMap['restrictedLowBatteryMaxDistanceKm'], 3.5),
    );
    final selectedWeekRaw = cfgMap['selectedWeekStartIso']?.toString().trim() ?? '';
    final selectedWeekStartIso =
        selectedWeekRaw.isEmpty ? defaultWeekIso : selectedWeekRaw;
    final selectedDayIndex = asInt(cfgMap['selectedDayIndex'], 0).clamp(0, 6);

    final historyRaw = (map['history'] as List<dynamic>? ?? []);
    final historyRecords = historyRaw
        .map((e) => HistoryRecord.fromMap(Map<String, dynamic>.from(e as Map)))
        .where((h) => h.dateIso.isNotEmpty)
        .toList();

    return SyncPayload(
      scooters: scooters,
      officers: officers,
      areas: areas,
      rostersByWeek: rostersByWeek,
      ruleConfig: ruleConfig,
      selectedWeekStartIso: selectedWeekStartIso,
      selectedDayIndex: selectedDayIndex,
      historyRecords: historyRecords,
    );
  }
}
