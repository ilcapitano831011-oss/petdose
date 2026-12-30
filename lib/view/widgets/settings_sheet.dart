import 'package:material_ui/material_ui.dart';

import '../../data/models/models.dart';
import '../../event_bus/event_bus_layer.dart';
import '../theme/app_theme.dart';

/// [View Layer] 앱 환경 설정 시트:
/// - 야간 간병 다크모드 · 시니어 큰 글씨 모드 · 바이탈 카드 표시 ON/OFF
/// - 소셜 계정 백업 연동 (Apple / Google / 카카오)
/// - 샘플 데이터 초기화 / 온보딩 다시 시작 · 이용약관/개인정보처리방침
class SettingsSheet extends StatelessWidget {
  const SettingsSheet({
    super.key,
    required this.controller,
  });

  final AppStateController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final prefs = controller.preferences;

        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.85,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: context.appBorder,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    '화면 · 접근성 · 계정 설정',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: context.appTextPrimary,
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 1. 야간 간병 다크모드
                  Text(
                    '화면 테마 (새벽 투약 시 다크모드 추천)',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: context.appTextPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final mode in AppThemePreference.values)
                        ChoiceChip(
                          key: ValueKey('theme_mode_${mode.value}'),
                          label: Text(mode.labelKo),
                          selected: prefs.themePreference == mode,
                          onSelected: (_) => controller.setThemePreference(mode),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // 2. 시니어 큰 글씨 모드 & 바이탈 카드 표시
                  Material(
                    color: context.appBg,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(color: context.appBorder),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        SwitchListTile(
                          key: const ValueKey('large_text_switch'),
                          title: Text(
                            '시니어 큰 글씨 모드',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: context.appTextPrimary,
                            ),
                          ),
                          subtitle: Text(
                            '약품명과 용량, 완료 버튼을 더 크게 표시해요.',
                            style: TextStyle(
                              fontSize: 12,
                              color: context.appTextSecondary,
                            ),
                          ),
                          value: prefs.largeTextMode,
                          activeThumbColor: AppColors.emerald,
                          onChanged: controller.setLargeTextMode,
                        ),
                        const Divider(height: 1),
                        SwitchListTile(
                          key: const ValueKey('show_vital_switch'),
                          title: Text(
                            '핵심 바이탈 카드 표시',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: context.appTextPrimary,
                            ),
                          ),
                          subtitle: Text(
                            '혈당 · 심장병 호흡수(SRR) · 체중 기록 카드를 홈에 표시해요.',
                            style: TextStyle(
                              fontSize: 12,
                              color: context.appTextSecondary,
                            ),
                          ),
                          value: prefs.showVitalCard,
                          activeThumbColor: AppColors.emerald,
                          onChanged: controller.setShowVitalCard,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 3. 소셜 계정 백업 (익명 계정 유실 방지)
                  Text(
                    '계정 백업 연동 (기기 변경 시 기록 복구)',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: context.appTextPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  if (prefs.linkedProvider != null)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.emeraldSoft,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.emeraldBorder),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.verified_user_rounded,
                            size: 18,
                            color: AppColors.emeraldDark,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${prefs.linkedProvider!.labelKo} 계정과 안전하게 백업 연동됨',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.emeraldDark,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final provider in SocialAuthProvider.values)
                          OutlinedButton(
                            key: ValueKey('link_social_${provider.value}'),
                            onPressed: () =>
                                controller.linkSocialAccount(provider),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: context.appTextPrimary,
                              side: BorderSide(color: context.appBorder),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: Text(
                              '${provider.labelKo} 연동',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                  const SizedBox(height: 16),
                  const Divider(height: 1),
                  const SizedBox(height: 12),

                  // 4. 데이터 & 온보딩 관리
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          key: const ValueKey('reopen_onboarding_button'),
                          onPressed: () {
                            Navigator.of(context).pop();
                            controller.reopenOnboarding();
                          },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: context.appTextPrimary,
                            side: BorderSide(color: context.appBorder),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text(
                            '내 아이 새로 시작',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          key: const ValueKey('load_demo_data_button'),
                          onPressed: () async {
                            Navigator.of(context).pop();
                            await controller.startDemoMode();
                          },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: context.appTextSecondary,
                            side: BorderSide(color: context.appBorder),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text(
                            '샘플 데이터 불러오기',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    '이용약관 · 개인정보처리방침 · 구독은 App Store / Google Play 계정 설정에서 언제든 해지할 수 있습니다.',
                    style: TextStyle(
                      fontSize: 11,
                      color: context.appTextSecondary,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
