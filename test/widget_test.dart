import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/app_theme.dart';
import 'package:miles_to_immortality/main.dart';
import 'package:miles_to_immortality/presentation/screens/splash_permission_screen.dart';

void main() {
  testWidgets(
    'MilesToImmortalityApp boots into SplashPermissionScreen with dark ink theme',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MilesToImmortalityApp(),
        ),
      );

      final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(materialApp.theme?.scaffoldBackgroundColor, AppColors.inkBackground);
      expect(find.byType(Scaffold), findsOneWidget);
      expect(find.byType(SplashPermissionScreen), findsOneWidget);
    },
  );
}
