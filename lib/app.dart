import 'package:material_ui/material_ui.dart';

import 'data/models/models.dart';
import 'event_bus/event_bus_layer.dart';
import 'view/shell/main_shell.dart';
import 'view/theme/app_theme.dart';

/// PetDose 루트 위젯 (야간 다크모드 · 시니어 큰 글씨 접근성 동적 반영)
class PetDoseApp extends StatelessWidget {
  const PetDoseApp({
    super.key,
    required this.controller,
  });

  final AppStateController controller;

  ThemeMode _resolveThemeMode(AppThemePreference preference) {
    switch (preference) {
      case AppThemePreference.system:
        return ThemeMode.system;
      case AppThemePreference.light:
        return ThemeMode.light;
      case AppThemePreference.dark:
        return ThemeMode.dark;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        return MaterialApp(
          title: 'PetDose',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(),
          darkTheme: AppTheme.buildDark(),
          themeMode: _resolveThemeMode(controller.themePreference),
          builder: (context, child) {
            if (child == null) return const SizedBox.shrink();
            final mediaQuery = MediaQuery.of(context);
            final effectiveScaler = controller.largeTextMode
                ? TextScaler.linear(
                    (mediaQuery.textScaler.scale(1.0) * 1.16).clamp(1.16, 1.45),
                  )
                : mediaQuery.textScaler.clamp(
                    minScaleFactor: 0.9,
                    maxScaleFactor: 1.35,
                  );

            final scaledChild = MediaQuery(
              data: mediaQuery.copyWith(textScaler: effectiveScaler),
              child: child,
            );

            final isDark = Theme.of(context).brightness == Brightness.dark;
            return LayoutBuilder(
              builder: (context, constraints) {
                // 폰(<= 560px)은 풀스크린, PC/태블릿은 깔끔한 모바일 앱 비율로 중앙 정렬
                if (constraints.maxWidth <= 560) {
                  return scaledChild;
                }
                return ColoredBox(
                  color: isDark
                      ? const Color(0xFF090D12)
                      : const Color(0xFFECEFF3),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 460),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          border: Border.symmetric(
                            vertical: BorderSide(
                              color: isDark
                                  ? AppColors.darkBorder
                                  : AppColors.border,
                            ),
                          ),
                        ),
                        child: scaledChild,
                      ),
                    ),
                  ),
                );
              },
            );
          },
          home: MainShell(controller: controller),
        );
      },
    );
  }
}
