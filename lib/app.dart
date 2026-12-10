import 'package:material_ui/material_ui.dart';

import 'event_bus/event_bus_layer.dart';
import 'view/shell/main_shell.dart';
import 'view/theme/app_theme.dart';

/// PetDose 루트 위젯
class PetDoseApp extends StatelessWidget {
  const PetDoseApp({
    super.key,
    required this.controller,
  });

  final AppStateController controller;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PetDose',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(),
      builder: (context, child) {
        if (child == null) return const SizedBox.shrink();
        return LayoutBuilder(
          builder: (context, constraints) {
            // 폰(<= 560px)은 풀스크린, PC/태블릿은 깔끔한 모바일 앱 비율로 중앙 정렬
            if (constraints.maxWidth <= 560) {
              return child;
            }
            return ColoredBox(
              color: const Color(0xFFECEFF3),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: DecoratedBox(
                    decoration: const BoxDecoration(
                      border: Border.symmetric(
                        vertical: BorderSide(color: AppColors.border),
                      ),
                    ),
                    child: child,
                  ),
                ),
              ),
            );
          },
        );
      },
      home: MainShell(controller: controller),
    );
  }
}
