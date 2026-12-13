import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learn_law/core/app_theme.dart';
import 'package:learn_law/features/legal_cases/presentation/widgets/subcategory_list_tile.dart';

void main() {
  testWidgets('light mode keeps the category badge clearly readable', (
    tester,
  ) async {
    final previousTheme = AppThemeController.isLight.value;
    addTearDown(() => AppThemeController.isLight.value = previousTheme);
    AppThemeController.isLight.value = true;

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SubcategoryListTile(
            title: 'قضايا الأسرة',
            index: 0,
            onTap: _noop,
          ),
        ),
      ),
    );

    final label = tester.widget<Text>(find.text('القسم 01'));
    final badge = tester.widget<Container>(
      find
          .ancestor(of: find.text('القسم 01'), matching: find.byType(Container))
          .first,
    );
    final badgeColor = (badge.decoration! as BoxDecoration).color!;
    final badgeBackground = Color.alphaBlend(badgeColor, AppColors.surface);

    expect(
      _contrastRatio(label.style!.color!, badgeBackground),
      greaterThanOrEqualTo(4.5),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('renders screenshot-style category card and handles taps', (
    tester,
  ) async {
    var tapped = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SubcategoryListTile(
            title: 'دعوى الطلاق وإنهاء العلاقة الزوجية',
            index: 0,
            onTap: () => tapped = true,
          ),
        ),
      ),
    );

    expect(find.text('القسم 01'), findsOneWidget);
    expect(find.text('دعوى الطلاق وإنهاء العلاقة الزوجية'), findsOneWidget);
    expect(find.text('استكشف الدعاوى'), findsOneWidget);
    expect(find.byIcon(Icons.folder_outlined), findsOneWidget);
    expect(find.byIcon(Icons.chevron_left_rounded), findsOneWidget);
    final tile = tester.widget<Container>(
      find.byKey(const ValueKey('subcategory-list-tile-0')),
    );
    expect((tile.decoration! as BoxDecoration).borderRadius, BorderRadius.zero);
    final tileMaterial = find.descendant(
      of: find.byKey(const ValueKey('subcategory-list-tile-0')),
      matching: find.byType(Material),
    );
    expect(
      tester.widget<Material>(tileMaterial).borderRadius,
      BorderRadius.zero,
    );
    expect(
      tester
          .getSize(find.byKey(const ValueKey('subcategory-list-tile-0')))
          .height,
      lessThanOrEqualTo(110),
    );

    await tester.tap(find.byKey(const ValueKey('subcategory-list-tile-0')));
    expect(tapped, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('keeps long titles readable on a narrow screen', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SubcategoryListTile(
            title: 'دعوى المتعة والحقوق المالية بعد الطلاق',
            index: 4,
            onTap: () {},
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('القسم 05'), findsOneWidget);
  });
}

double _contrastRatio(Color first, Color second) {
  final firstLuminance = first.computeLuminance();
  final secondLuminance = second.computeLuminance();
  final lighter = firstLuminance > secondLuminance
      ? firstLuminance
      : secondLuminance;
  final darker = firstLuminance < secondLuminance
      ? firstLuminance
      : secondLuminance;
  return (lighter + 0.05) / (darker + 0.05);
}

void _noop() {}
