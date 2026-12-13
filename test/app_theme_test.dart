import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learn_law/core/app_theme.dart';
import 'package:learn_law/features/legal_cases/presentation/widgets/roadmap_list_tile.dart';
import 'package:learn_law/features/legal_cases/presentation/widgets/step_palette.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppThemeController.initialize();
    AppThemeController.isLight.value = false;
  });
  tearDown(() => AppThemeController.isLight.value = false);

  test('restores and persists both theme selections', () async {
    SharedPreferences.setMockInitialValues({'is_light_theme': true});
    await AppThemeController.initialize();
    expect(AppThemeController.isLight.value, isTrue);

    await AppThemeController.toggle();
    expect(AppThemeController.isLight.value, isFalse);
    await AppThemeController.initialize();
    expect(AppThemeController.isLight.value, isFalse);

    await AppThemeController.toggle();
    expect(AppThemeController.isLight.value, isTrue);
    await AppThemeController.initialize();
    expect(AppThemeController.isLight.value, isTrue);
  });

  test('light theme keeps supporting text readable on its surfaces', () {
    AppThemeController.isLight.value = true;

    expect(
      _contrastRatio(AppColors.textMuted, AppColors.lightBackground),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      _contrastRatio(AppColors.textSecondary, AppColors.lightSurface),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      AppColors.lightRaisedSurface.computeLuminance(),
      lessThan(AppColors.lightBackground.computeLuminance()),
    );
  });

  test('light legal palette accents remain readable on light surfaces', () {
    AppThemeController.isLight.value = true;

    final palette = [
      ...AppColors.lightAccentColors,
      AppColors.success,
      AppColors.warning,
      AppColors.danger,
    ];
    for (final color in palette) {
      expect(
        _contrastRatio(color, AppColors.lightSurface),
        greaterThanOrEqualTo(4.5),
      );
    }
  });

  test('folder colors follow the same palette in both themes', () {
    AppThemeController.isLight.value = true;
    final lightFolderColors = List.generate(
      AppColors.lightAccentColors.length,
      AppColors.folderAccent,
    );
    expect(lightFolderColors, AppColors.lightAccentColors);

    AppThemeController.isLight.value = false;
    final darkFolderColors = List.generate(
      AppColors.darkFolderAccents.length,
      AppColors.folderAccent,
    );
    expect(darkFolderColors, AppColors.darkFolderAccents);
    for (var index = 0; index < lightFolderColors.length; index++) {
      expect(darkFolderColors[index], isNot(lightFolderColors[index]));
    }
    for (final color in darkFolderColors) {
      expect(
        _contrastRatio(color, AppColors.darkSurface),
        greaterThanOrEqualTo(3),
      );
      expect(_contrastRatio(Colors.white, color), greaterThanOrEqualTo(3));
    }
    expect(AppColors.background, AppColors.darkBackground);
    expect(AppColors.surface, AppColors.darkSurface);
  });

  test('roadmap steps use paired folder colors with readable dark accents', () {
    for (var index = 0; index < 5; index++) {
      final accent = StepPalette.of(index + 1);
      expect(accent.color, AppColors.darkFolderAccents[index]);
      expect(
        _contrastRatio(Colors.white, accent.color),
        greaterThanOrEqualTo(3),
      );
      expect(
        _contrastRatio(accent.badgeText, accent.badgeBg),
        greaterThanOrEqualTo(4.5),
      );
    }

    AppThemeController.isLight.value = true;
    for (var index = 0; index < 5; index++) {
      expect(
        StepPalette.of(index + 1, isLight: true).color,
        AppColors.lightAccentColors[index],
      );
    }
  });

  testWidgets('app bar toggle keeps accent icons clear in light theme', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppColors.theme,
        builder: (context, child) => ValueListenableBuilder<bool>(
          valueListenable: AppThemeController.isLight,
          builder: (context, _, _) => Theme(
            data: AppColors.theme,
            child: child ?? const SizedBox.shrink(),
          ),
        ),
        home: Scaffold(
          appBar: AppBar(actions: const [ThemeToggleButton()]),
          body: rebuildWithAppTheme(
            (context) => RoadmapListTile(
              title: 'قضايا الأسرة',
              index: 0,
              icon: Icons.folder_open_rounded,
              onTap: _noop,
            ),
          ),
        ),
      ),
    );

    expect(
      Theme.of(tester.element(find.byType(Scaffold))).brightness,
      Brightness.dark,
    );
    expect(AppColors.background, AppColors.darkBackground);
    final accentIcon = find.descendant(
      of: find.byKey(const ValueKey('roadmap-list-icon-0')),
      matching: find.byIcon(Icons.folder_open_rounded),
    );
    final accentIconColor = tester.widget<Icon>(accentIcon).color;

    await tester.tap(find.byType(ThemeToggleButton));
    await tester.pumpAndSettle();

    expect(AppThemeController.isLight.value, isTrue);
    expect(
      Theme.of(tester.element(find.byType(Scaffold))).brightness,
      Brightness.light,
    );
    expect(AppColors.background, AppColors.lightBackground);
    final lightAccentIconColor = tester.widget<Icon>(accentIcon).color!;
    expect(lightAccentIconColor, isNot(accentIconColor));
    expect(
      _contrastRatio(lightAccentIconColor, AppColors.lightSurface),
      greaterThanOrEqualTo(3),
    );
    expect(find.byIcon(Icons.dark_mode_rounded), findsOneWidget);
  });

  testWidgets('changing theme preserves the active route', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppColors.theme,
        builder: (context, child) => ValueListenableBuilder<bool>(
          valueListenable: AppThemeController.isLight,
          builder: (context, _, _) => Theme(
            data: AppColors.theme,
            child: child ?? const SizedBox.shrink(),
          ),
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => Scaffold(
                      key: const ValueKey('detail-page'),
                      appBar: AppBar(actions: const [ThemeToggleButton()]),
                    ),
                  ),
                ),
                child: const Text('Open detail'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open detail'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('detail-page')), findsOneWidget);

    await tester.tap(find.byType(ThemeToggleButton));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('detail-page')), findsOneWidget);
    expect(
      Navigator.of(
        tester.element(find.byKey(const ValueKey('detail-page'))),
      ).canPop(),
      isTrue,
    );
    expect(
      Theme.of(
        tester.element(find.byKey(const ValueKey('detail-page'))),
      ).brightness,
      Brightness.light,
    );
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
