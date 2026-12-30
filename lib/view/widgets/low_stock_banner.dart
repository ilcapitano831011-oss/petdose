import 'package:material_ui/material_ui.dart';

import '../../core/models/stock_alert.dart';
import '../../data/models/models.dart';
import '../theme/app_theme.dart';

/// 원페이지 최상단 슬림 코랄 레드 재고 경고 바 (3일 치 이하일 때만 노출, 원탭 재고 보충 지원)
class LowStockBanner extends StatelessWidget {
  const LowStockBanner({
    super.key,
    required this.alerts,
    this.onRefillTap,
  });

  final List<StockAlert> alerts;
  final ValueChanged<Medication>? onRefillTap;

  @override
  Widget build(BuildContext context) {
    if (alerts.isEmpty) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: AppColors.coralSoft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.coralBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (int i = 0; i < alerts.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            Row(
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  size: 16,
                  color: AppColors.coralDark,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${alerts[i].medication.name} · ${alerts[i].formattedDaysRemaining} — 재처방/주문 필요',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.coralDark,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (onRefillTap != null) ...[
                  const SizedBox(width: 8),
                  InkWell(
                    key: ValueKey('low_stock_refill_${alerts[i].medication.id}'),
                    onTap: () => onRefillTap!(alerts[i].medication),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.coralBorder),
                      ),
                      child: const Text(
                        '+ 보충',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: AppColors.coralDark,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}
