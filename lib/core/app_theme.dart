import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppThemeController {
  AppThemeController._();

  static const _isLightPreferenceKey = 'is_light_theme';
  static final ValueNotifier<bool> isLight = ValueNotifier(false);
  static SharedPreferences? _preferences;

  static Future<void> initialize() async {
    final preferences = await SharedPreferences.getInstance();
    _preferences = preferences;
    isLight.value = preferences.getBool(_isLightPreferenceKey) ?? false;
  }

  static Future<void> toggle() async {
    final preferences = _preferences ?? await SharedPreferences.getInstance();
    final newValue = !isLight.value;
    isLight.value = newValue;
    try {
      final saved = await preferences.setBool(_isLightPreferenceKey, newValue);
      if (!saved) throw StateError('Could not save the selected app theme.');

      _preferences = preferences;
    } catch (error, stackTrace) {
      if (isLight.value == newValue) isLight.value = !newValue;
      Error.throwWithStackTrace(error, stackTrace);
    }
  }
}

Widget rebuildWithAppTheme(WidgetBuilder builder) {
  return ValueListenableBuilder<bool>(
    valueListenable: AppThemeController.isLight,
    builder: (context, _, _) => builder(context),
  );
}

class AppColors {
  AppColors._();

  static const Color darkBackground = Color(0xFF0B101D);
  static const Color darkSurface = Color(0xFF161F36);
  static const Color darkRaisedSurface = Color(0xFF1E293B);
  static const Color lightBackground = Color(0xFFF4F2ED);
  static const Color lightSurface = Color(0xFFFFFEFA);
  static const Color lightRaisedSurface = Color(0xFFEAE6DD);
  static const Color lightPrimary = Color(0xFF1E3A5F);
  static const Color lightSecondary = Color(0xFF2C6E68);
  static const List<Color> lightAccentColors = [
    lightPrimary,
    lightSecondary,
    Color(0xFF9A6B2F),
    Color(0xFF415A70),
    Color(0xFF315C78),
    Color(0xFF53716A),
  ];
  static const List<Color> darkFolderAccents = [
    Color(0xFF5C80A7),
    Color(0xFF43847C),
    Color(0xFFA17741),
    Color(0xFF6F879A),
    Color(0xFF4F809F),
    Color(0xFF6F8A80),
  ];

  static Color folderAccent(int index) {
    final palette = AppThemeController.isLight.value
        ? lightAccentColors
        : darkFolderAccents;
    return palette[index % palette.length];
  }

  static Color get background =>
      AppThemeController.isLight.value ? lightBackground : darkBackground;
  static Color get surface =>
      AppThemeController.isLight.value ? lightSurface : darkSurface;
  static Color get raisedSurface =>
      AppThemeController.isLight.value ? lightRaisedSurface : darkRaisedSurface;
  static Color get textPrimary =>
      AppThemeController.isLight.value ? const Color(0xFF1C2C3A) : Colors.white;
  static Color get textSecondary => AppThemeController.isLight.value
      ? const Color(0xFF3C4A5A)
      : const Color(0xFFCBD5E1);
  static Color get textMuted => AppThemeController.isLight.value
      ? const Color(0xFF5B6875)
      : const Color(0xFF94A3B8);
  static Color get border => AppThemeController.isLight.value
      ? const Color(0xFFC9C3B6)
      : const Color(0xFF3B4C7A);
  static Color get primary =>
      AppThemeController.isLight.value ? lightPrimary : const Color(0xFF38BDF8);
  static Color get secondary => AppThemeController.isLight.value
      ? lightSecondary
      : const Color(0xFF818CF8);
  static Color get success => AppThemeController.isLight.value
      ? const Color(0xFF2D6A4F)
      : const Color(0xFF10B981);
  static Color get danger => AppThemeController.isLight.value
      ? const Color(0xFF9C3D46)
      : const Color(0xFFEF4444);
  static Color get warning => AppThemeController.isLight.value
      ? const Color(0xFF8A6426)
      : const Color(0xFFF59E0B);
  static Color get appBar => background;
  static Color get star => AppThemeController.isLight.value
      ? const Color(0xFF89949E)
      : const Color(0xFFCBD5E1);

  static ThemeData get theme => ThemeData(
    useMaterial3: true,
    scaffoldBackgroundColor: background,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppThemeController.isLight.value
          ? lightPrimary
          : const Color(0xFF0EA5E9),
      brightness: AppThemeController.isLight.value
          ? Brightness.light
          : Brightness.dark,
      surface: surface,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: appBar,
      foregroundColor: textPrimary,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    textTheme: TextTheme(
      bodyLarge: TextStyle(color: textPrimary),
      bodyMedium: TextStyle(color: textSecondary),
      bodySmall: TextStyle(color: textMuted),
    ),
  );
}

class ThemeToggleButton extends StatelessWidget {
  const ThemeToggleButton({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: AppThemeController.isLight,
      builder: (context, isLight, _) => IconButton(
        tooltip: isLight ? 'الوضع الداكن' : 'الوضع الفاتح',
        onPressed: () async {
          try {
            await AppThemeController.toggle();
          } catch (error, stackTrace) {
            debugPrint('Failed to save app theme: $error\n$stackTrace');
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'تعذر حفظ إعدادات المظهر. حاول مرة أخرى.',
                    textAlign: TextAlign.right,
                  ),
                ),
              );
            }
          }
        },
        icon: Icon(
          isLight ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
        ),
        color: AppColors.primary,
      ),
    );
  }
}
