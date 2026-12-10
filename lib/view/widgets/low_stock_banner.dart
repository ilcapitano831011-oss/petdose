import 'package:material_ui/material_ui.dart';

import '../../core/models/stock_alert.dart';
import '../theme/app_theme.dart';

/// 원페이지 최상단 슬림 코랄 레드 재고 경고 바 (3일 치 이하일 때만 노출)
class LowStockBanner extends StatelessWidget {
  const LowStockBanner({
    super.key,
    required this.alerts,
  });

  final List<StockAlert> alerts;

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
            if (i > 0) const SizedBox(height: 6),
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
              ],
            ),
          ],
        ],
      ),
    );
  }
}
