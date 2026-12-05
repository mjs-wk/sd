import 'dart:math' as math;

import '../models/dispatch_models.dart';
import '../models/officer.dart';
import '../models/patrol_area.dart';
import '../models/scooter.dart';

class DispatchSlot {
  const DispatchSlot({
    required this.officer,
    required this.area,
    required this.estimatedDailyKm,
  });

  final Officer officer;
  final PatrolArea area;
  final double estimatedDailyKm;
}

class DispatchResult {
  const DispatchResult({
    required this.assignments,
    required this.unassignedOfficerIds,
  });

  final List<DispatchAssignment> assignments;
  final List<String> unassignedOfficerIds;
}

class DispatchEngine {
  static const double _hardViolationPenalty = 1e9;
  static const double _overQuotaBasePenalty = 2e6;

  /// Evaluates warnings and human-readable match explanation for pairing [slot] with [scooter].
  static DispatchAssignment buildAssignment({
    required DispatchSlot slot,
    required Scooter scooter,
    required DispatchRuleConfig config,
    required double fleetAvgProjectedKm,
    bool isLocked = false,
  }) {
    final projectedKm =
        double.parse((scooter.monthlyMileageKm + slot.estimatedDailyKm).toStringAsFixed(1));
    final warnings = <String>[];

    if (scooter.status != ScooterStatus.available) {
      warnings.add('車輛目前處於維修／不可用狀態');
    }

    if (scooter.modelType.isSwapRestricted &&
        scooter.batteryBars <= config.restrictedLowBatteryThreshold &&
        slot.area.distanceFromCompanyKm > config.restrictedLowBatteryMaxDistanceKm) {
      warnings.add(
        'GO 新車型僅剩 ${scooter.batteryBars} 格電（10:00 前無法換電），路段距公司 ${slot.area.distanceFromCompanyKm.toStringAsFixed(1)} km 超出 ${config.restrictedLowBatteryMaxDistanceKm.toStringAsFixed(1)} km 上限',
      );
    }

    if (projectedKm > config.monthlyQuotaKm) {
      final over = (projectedKm - config.monthlyQuotaKm).toStringAsFixed(1);
      warnings.add('預計本月累計 ${projectedKm.toStringAsFixed(1)} km，超出月配額 $over km');
    }

    final reasons = <String>[];
    if (scooter.modelType.isSwapRestricted) {
      if (scooter.batteryBars <= config.restrictedLowBatteryThreshold) {
        if (slot.area.distanceFromCompanyKm <= config.restrictedLowBatteryMaxDistanceKm) {
          reasons.add(
            'GO ${scooter.batteryBars} 格 → 近距 ${slot.area.distanceFromCompanyKm.toStringAsFixed(1)}km',
          );
        } else {
          reasons.add('GO 低電被迫配遠距（近區不足）');
        }
      } else {
        reasons.add('GO 高電 ${scooter.batteryBars} 格可勝任');
      }
    } else if (scooter.modelType.isCompanyBattery) {
      reasons.add('中華 舊車型（公司充飽 · 免外站）');
    } else {
      reasons.add('${scooter.modelType.shortLabel} 車型隨時可換電');
    }

    final diffFromAvg = projectedKm - fleetAvgProjectedKm;
    if (scooter.monthlyMileageKm < fleetAvgProjectedKm - 60 &&
        slot.estimatedDailyKm >= 38) {
      reasons.add('低里程車補跑高里程班次');
    } else if (scooter.monthlyMileageKm > fleetAvgProjectedKm + 60 &&
        slot.estimatedDailyKm <= 34) {
      reasons.add('高里程車配低里程班次控額');
    } else if (diffFromAvg.abs() <= 80) {
      reasons.add('月里程均衡');
    }

    return DispatchAssignment(
      officerId: slot.officer.id,
      areaId: slot.area.id,
      scooterId: scooter.id,
      estimatedDailyKm: slot.estimatedDailyKm,
      projectedMonthlyKm: projectedKm,
      matchReason: reasons.join(' · '),
      warnings: warnings,
      isLocked: isLocked,
    );
  }

  /// Runs global minimum-cost matching (Hungarian algorithm) respecting locked assignments,
  /// battery distance constraints for Model C, and monthly 1600 km balancing.
  static DispatchResult optimize({
    required List<DispatchSlot> slots,
    required List<Scooter> availableScooters,
    required DispatchRuleConfig config,
    List<DispatchAssignment> lockedAssignments = const [],
  }) {
    final lockedOfficerIds = <String>{};
    final lockedScooterIds = <String>{};
    final slotByOfficer = {for (final s in slots) s.officer.id: s};
    final scooterById = {for (final v in availableScooters) v.id: v};

    final avgScooterKm = availableScooters.isEmpty
        ? 0.0
        : availableScooters.fold<double>(0, (s, v) => s + v.monthlyMileageKm) /
            availableScooters.length;
    final avgSlotKm = slots.isEmpty
        ? 0.0
        : slots.fold<double>(0, (s, sl) => s + sl.estimatedDailyKm) / slots.length;
    final targetMeanProjectedKm = avgScooterKm + avgSlotKm;

    final finalAssignments = <DispatchAssignment>[];

    // Preserve valid locked assignments first.
    for (final locked in lockedAssignments) {
      final slot = slotByOfficer[locked.officerId];
      final scooter = scooterById[locked.scooterId];
      if (slot != null && scooter != null && !lockedScooterIds.contains(scooter.id)) {
        lockedOfficerIds.add(slot.officer.id);
        lockedScooterIds.add(scooter.id);
        finalAssignments.add(
          buildAssignment(
            slot: slot,
            scooter: scooter,
            config: config,
            fleetAvgProjectedKm: targetMeanProjectedKm,
            isLocked: true,
          ),
        );
      }
    }

    final freeSlots =
        slots.where((s) => !lockedOfficerIds.contains(s.officer.id)).toList();
    final freeScooters =
        availableScooters.where((v) => !lockedScooterIds.contains(v.id)).toList();

    if (freeSlots.isEmpty || freeScooters.isEmpty) {
      final unassigned = freeSlots.map((s) => s.officer.id).toList();
      return DispatchResult(
        assignments: finalAssignments,
        unassignedOfficerIds: unassigned,
      );
    }

    // Build cost matrix: rows = freeSlots, cols = freeScooters.
    final numRows = freeSlots.length;
    final numCols = freeScooters.length;
    final n = math.max(numRows, numCols);
    final cost = List.generate(n, (_) => List<double>.filled(n, 0.0));

    for (var i = 0; i < numRows; i++) {
      final slot = freeSlots[i];
      for (var j = 0; j < numCols; j++) {
        final scooter = freeScooters[j];
        cost[i][j] = _pairCost(
          slot: slot,
          scooter: scooter,
          config: config,
          targetMeanProjectedKm: targetMeanProjectedKm,
        );
      }
      // Dummy columns if more officers than scooters (high cost to prefer real scooters).
      for (var j = numCols; j < n; j++) {
        cost[i][j] = 1e11;
      }
    }

    final rowToCol = _hungarian(cost);
    final unassignedOfficerIds = <String>[];

    for (var i = 0; i < numRows; i++) {
      final col = rowToCol[i];
      if (col >= 0 && col < numCols) {
        finalAssignments.add(
          buildAssignment(
            slot: freeSlots[i],
            scooter: freeScooters[col],
            config: config,
            fleetAvgProjectedKm: targetMeanProjectedKm,
          ),
        );
      } else {
        unassignedOfficerIds.add(freeSlots[i].officer.id);
      }
    }

    // Sort by area code for predictable, easy-to-read dispatch list.
    final areaOrder = {for (var i = 0; i < slots.length; i++) slots[i].officer.id: i};
    finalAssignments.sort(
      (a, b) => (areaOrder[a.officerId] ?? 0).compareTo(areaOrder[b.officerId] ?? 0),
    );

    return DispatchResult(
      assignments: finalAssignments,
      unassignedOfficerIds: unassignedOfficerIds,
    );
  }

  static double _pairCost({
    required DispatchSlot slot,
    required Scooter scooter,
    required DispatchRuleConfig config,
    required double targetMeanProjectedKm,
  }) {
    var totalCost = 0.0;
    final dist = slot.area.distanceFromCompanyKm;

    // 1. Hard constraint: Restricted Model C with low battery (<= threshold) cannot go far.
    if (scooter.modelType.isSwapRestricted &&
        scooter.batteryBars <= config.restrictedLowBatteryThreshold) {
      if (dist > config.restrictedLowBatteryMaxDistanceKm) {
        totalCost += _hardViolationPenalty + (dist - config.restrictedLowBatteryMaxDistanceKm) * 1e6;
      } else {
        // Among valid near areas, prefer closer ones for lower battery (especially <= 2 bars).
        final urgency = (config.restrictedLowBatteryThreshold + 1 - scooter.batteryBars) * 400.0;
        totalCost += dist * urgency;
      }
    } else if (scooter.modelType.isSwapRestricted && scooter.batteryBars >= 4) {
      // Slightly prefer assigning high-battery Model C to mid/far areas so low-battery Model C
      // gets priority on nearby areas without fighting normal scooters.
      totalCost += (config.maxServiceDistanceKm - dist) * 5.0;
    }

    // 2. Monthly 1600 km quota overflow protection.
    final projectedKm = scooter.monthlyMileageKm + slot.estimatedDailyKm;
    if (projectedKm > config.monthlyQuotaKm) {
      final over = projectedKm - config.monthlyQuotaKm;
      totalCost += _overQuotaBasePenalty + over * over * 500.0;
    }

    // 3. Fleet-wide monthly mileage equalization:
    // Minimizing squared deviation matches low-mileage scooters with high-mileage (officer x area)
    // and high-mileage scooters with low-mileage tasks.
    final deviation = projectedKm - targetMeanProjectedKm;
    totalCost += deviation * deviation;

    // 4. Mild bonus for approaching ideal monthly pacing.
    final pacingDev = projectedKm - config.idealMonthlyPacingKm;
    totalCost += pacingDev * pacingDev * 0.15;

    return totalCost;
  }

  /// Classic O(N^3) Hungarian algorithm (1-indexed potentials).
  /// Returns array where result[row] = assigned column (0-indexed).
  static List<int> _hungarian(List<List<double>> a) {
    final n = a.length;
    final u = List<double>.filled(n + 1, 0.0);
    final v = List<double>.filled(n + 1, 0.0);
    final p = List<int>.filled(n + 1, 0);
    final way = List<int>.filled(n + 1, 0);

    for (var i = 1; i <= n; i++) {
      p[0] = i;
      var j0 = 0;
      final minv = List<double>.filled(n + 1, double.infinity);
      final used = List<bool>.filled(n + 1, false);

      do {
        used[j0] = true;
        final i0 = p[j0];
        var delta = double.infinity;
        var j1 = 0;

        for (var j = 1; j <= n; j++) {
          if (!used[j]) {
            final cur = a[i0 - 1][j - 1] - u[i0] - v[j];
            if (cur < minv[j]) {
              minv[j] = cur;
              way[j] = j0;
            }
            if (minv[j] < delta) {
              delta = minv[j];
              j1 = j;
            }
          }
        }

        for (var j = 0; j <= n; j++) {
          if (used[j]) {
            u[p[j]] += delta;
            v[j] -= delta;
          } else {
            minv[j] -= delta;
          }
        }
        j0 = j1;
      } while (p[j0] != 0);

      do {
        final j1 = way[j0];
        p[j0] = p[j1];
        j0 = j1;
      } while (j0 != 0);
    }

    final result = List<int>.filled(n, -1);
    for (var j = 1; j <= n; j++) {
      if (p[j] > 0) {
        result[p[j] - 1] = j - 1;
      }
    }
    return result;
  }
}
