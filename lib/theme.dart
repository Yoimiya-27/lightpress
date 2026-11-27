import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 外观模式：跟随系统 / 强制浅色 / 强制深色
enum AppThemeMode { system, light, dark }

/// 主题控制器（全局单例）。偏好存本地，无网络。
class ThemeController extends ChangeNotifier {
  static final ThemeController instance = ThemeController._();
  ThemeController._();

  static const String _key = 'theme_mode';
  AppThemeMode _mode = AppThemeMode.system;
  bool _systemDark = false;

  AppThemeMode get mode => _mode;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final v = prefs.getInt(_key);
      if (v != null && v >= 0 && v <= 2) {
        _mode = AppThemeMode.values[v];
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> setMode(AppThemeMode m) async {
    _mode = m;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_key, m.index);
    } catch (_) {}
  }

  void updateSystemBrightness(Brightness b) {
    final dark = b == Brightness.dark;
    if (_systemDark != dark) {
      _systemDark = dark;
      if (_mode == AppThemeMode.system) notifyListeners();
    }
  }

  bool get isDark => _mode == AppThemeMode.dark ||
      (_mode == AppThemeMode.system && _systemDark);

  ThemeMode get flutterThemeMode => _mode == AppThemeMode.dark
      ? ThemeMode.dark
      : _mode == AppThemeMode.light
          ? ThemeMode.light
          : ThemeMode.system;
}

final ThemeController theme = ThemeController.instance;

bool get isDarkMode => theme.isDark;

// ---------- 主色（亮/暗共用品牌色，暗色下用深墨绿 #3F6F6B 强调） ----------
Color get tiffany => isDarkMode ? const Color(0xFF3F6F6B) : const Color(0xFF0ABAB5);
Color get tiffanyDeep => isDarkMode ? const Color(0xFF6EC1B4) : const Color(0xFF079A96);
Color get tiffanySoft => isDarkMode ? const Color(0xFF2C4742) : const Color(0xFFE6F7F6);
Color get tiffanyPale => isDarkMode ? const Color(0xFF5A9E94) : const Color(0xFF81D8D0);

// ---------- 文字 ----------
Color get ink => isDarkMode ? const Color(0xFFE8F0EF) : const Color(0xFF1C1C1E);
Color get ink2 => isDarkMode ? const Color(0xFF93A8A5) : const Color(0xFF6E6E73);
Color get ink3 => isDarkMode ? const Color(0xFF6F8481) : const Color(0xFFAEAEB2);

// ---------- 背景 / 表面 ----------
Color get appBg => isDarkMode ? const Color(0xFF121A19) : const Color(0xFFF2F2F4);
Color get surface => isDarkMode ? const Color(0xFF1E2B29) : const Color(0xFFFFFFFF);
Color get surfaceAlt => isDarkMode ? const Color(0xFF1E2B29) : const Color(0xFFF4F4F5);
Color get surfaceAlt2 => isDarkMode ? const Color(0xFF1E2B29) : const Color(0xFFF7F7F8);
Color get divider => isDarkMode ? const Color(0xFF2E423F) : const Color(0xFFECECEC);

// ---------- 提示色 ----------
/// 信息类提示：亮色深墨绿，暗色浅青绿 #6EC1B4（配深色文字）
Color get hintColor => isDarkMode ? const Color(0xFF6EC1B4) : const Color(0xFF007D62);
Color get hintOnColor => isDarkMode ? const Color(0xFF12201E) : const Color(0xFFFFFFFF);
/// 警告类提示：粉，两种模式都保留，避免语义混淆
Color get warnColor => const Color(0xFFEE83A2);
Color get warnOnColor => const Color(0xFF1C1C1E);

/// 按钮前景（主色按钮上的文字）
Color get onPrimary => isDarkMode ? const Color(0xFFFFFFFF) : const Color(0xFFFFFFFF);

/// 主题数据（供 MaterialApp 使用）
ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final seed = dark ? const Color(0xFF3F6F6B) : const Color(0xFF0ABAB5);
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: ColorScheme.fromSeed(seedColor: seed, brightness: brightness),
    scaffoldBackgroundColor: dark ? const Color(0xFF121A19) : const Color(0xFFFFFFFF),
    appBarTheme: AppBarTheme(
      backgroundColor: dark ? const Color(0xFF121A19) : const Color(0xFFFFFFFF),
      surfaceTintColor: dark ? const Color(0xFF121A19) : const Color(0xFFFFFFFF),
      elevation: 0,
      iconTheme: IconThemeData(color: dark ? ink : const Color(0xFF1C1C1E)),
      titleTextStyle: TextStyle(
        color: dark ? ink : const Color(0xFF1C1C1E),
        fontSize: 17,
        fontWeight: FontWeight.w600,
      ),
    ),
    dialogBackgroundColor: dark ? const Color(0xFF1E2B29) : const Color(0xFFFFFFFF),
    cardColor: dark ? const Color(0xFF1E2B29) : const Color(0xFFFFFFFF),
    inputDecorationTheme: InputDecorationTheme(
      hintStyle: TextStyle(color: dark ? ink3 : const Color(0xFFAEAEB2)),
    ),
  );
}
