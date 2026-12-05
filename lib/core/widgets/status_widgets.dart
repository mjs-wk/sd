import 'package:flutter/material.dart';

import '../models/patrol_area.dart';
import '../models/scooter.dart';

class ModelBadge extends StatelessWidget {
  const ModelBadge({
    super.key,
    required this.modelType,
    this.compact = false,
  });

  final ScooterModelType modelType;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg, IconData icon) = switch (modelType) {
      ScooterModelType.modelE => (
          const Color(0xFFE8F1FD),
          const Color(0xFF1D4ED8),
          Icons.bolt,
        ),
      ScooterModelType.modelHong => (
          const Color(0xFFF3E8FF),
          const Color(0xFF7E22CE),
          Icons.bolt,
        ),
      ScooterModelType.modelGo => (
          const Color(0xFFFFF3E0),
          const Color(0xFFC2410C),
          Icons.schedule,
        ),
      ScooterModelType.modelHua => (
          const Color(0xFFE6F7F2),
          const Color(0xFF0F766E),
          Icons.battery_charging_full,
        ),
    };

    final text = compact
        ? modelType.shortLabel
        : switch (modelType) {
            ScooterModelType.modelGo => '${modelType.shortLabel} · 10-16點換電',
            ScooterModelType.modelHua => '${modelType.shortLabel} · 公司充電',
            ScooterModelType.modelE ||
            ScooterModelType.modelHong =>
              '${modelType.shortLabel} · 隨時換電',
          };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: fg),
          const SizedBox(width: 3),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class CompanyBatteryTag extends StatelessWidget {
  const CompanyBatteryTag({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 8, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFE6F7F2),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.battery_charging_full,
            size: 13,
            color: Color(0xFF0F766E),
          ),
          const SizedBox(width: 3),
          Flexible(
            child: Text(
              compact ? '公司充飽' : '公司充飽 · 免統計電量',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Color(0xFF0F766E),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class BatteryBarsIndicator extends StatelessWidget {
  const BatteryBarsIndicator({
    super.key,
    required this.bars,
    this.isRestrictedModel = false,
    this.lowThreshold = 3,
    this.onChanged,
  });

  final int bars;
  final bool isRestrictedModel;
  final int lowThreshold;
  final ValueChanged<int>? onChanged;

  @override
  Widget build(BuildContext context) {
    final Color activeColor;
    if (bars <= 2) {
      activeColor = const Color(0xFFDC2626);
    } else if (bars <= lowThreshold && isRestrictedModel) {
      activeColor = const Color(0xFFD97706);
    } else if (bars == 3) {
      activeColor = const Color(0xFFCA8A04);
    } else {
      activeColor = const Color(0xFF16A34A);
    }

    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 1; i <= 5; i++)
            GestureDetector(
              onTap: onChanged == null ? null : () => onChanged!(i),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 1.2),
                child: Container(
                  width: onChanged != null ? 13 : 10,
                  height: onChanged != null ? 16 : 13,
                  decoration: BoxDecoration(
                    color: i <= bars ? activeColor : Colors.grey.shade200,
                    borderRadius: BorderRadius.circular(3),
                    border: Border.all(
                      color: i <= bars ? activeColor : Colors.grey.shade300,
                      width: 0.8,
                    ),
                  ),
                ),
              ),
            ),
          const SizedBox(width: 4),
          Text(
            '$bars/5格',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: activeColor,
            ),
          ),
        ],
      ),
    );
  }
}

class DistanceBadge extends StatelessWidget {
  const DistanceBadge({
    super.key,
    required this.area,
    this.restrictedMaxKm = 3.5,
  });

  final PatrolArea area;
  final double restrictedMaxKm;

  @override
  Widget build(BuildContext context) {
    final bool isNear = area.distanceFromCompanyKm <= restrictedMaxKm;
    final bool isFar = area.distanceFromCompanyKm > 6.0;
    final (Color bg, Color fg) = isFar
        ? (const Color(0xFFFEE2E2), const Color(0xFFB91C1C))
        : isNear
            ? (const Color(0xFFDCFCE7), const Color(0xFF15803D))
            : (const Color(0xFFFEF3C7), const Color(0xFFB45309));

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        '${area.distanceTier.label} ${area.distanceFromCompanyKm.toStringAsFixed(1)}km',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: fg,
        ),
      ),
    );
  }
}

class MileageProgressBar extends StatelessWidget {
  const MileageProgressBar({
    super.key,
    required this.currentKm,
    this.projectedKm,
    required this.quotaKm,
  });

  final double currentKm;
  final double? projectedKm;
  final double quotaKm;

  @override
  Widget build(BuildContext context) {
    final target = projectedKm ?? currentKm;
    final ratio = quotaKm <= 0 ? 0.0 : (target / quotaKm).clamp(0.0, 1.0);
    final Color barColor = target > quotaKm
        ? const Color(0xFFDC2626)
        : target > quotaKm * 0.85
            ? const Color(0xFFD97706)
            : const Color(0xFF2563EB);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                projectedKm == null
                    ? '本月 ${currentKm.toStringAsFixed(0)}/${quotaKm.toStringAsFixed(0)} km'
                    : '${currentKm.toStringAsFixed(0)}→${projectedKm!.toStringAsFixed(0)}/${quotaKm.toStringAsFixed(0)}km',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: target > quotaKm
                      ? const Color(0xFFDC2626)
                      : Colors.grey.shade700,
                ),
              ),
            ),
            const SizedBox(width: 4),
            Text(
              '剩${(quotaKm - target).toStringAsFixed(0)}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: target > quotaKm
                    ? const Color(0xFFDC2626)
                    : Colors.grey.shade600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 6,
            backgroundColor: Colors.grey.shade200,
            valueColor: AlwaysStoppedAnimation<Color>(barColor),
          ),
        ),
      ],
    );
  }
}

class SelectablePill extends StatelessWidget {
  const SelectablePill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected ? scheme.primaryContainer : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(999),
        side: BorderSide(
          color: selected ? scheme.primary : Colors.grey.shade300,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 15,
                  color: selected ? scheme.onPrimaryContainer : Colors.grey.shade700,
                ),
                const SizedBox(width: 5),
              ] else if (selected) ...[
                Icon(Icons.check, size: 14, color: scheme.onPrimaryContainer),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? scheme.onPrimaryContainer : Colors.grey.shade800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

