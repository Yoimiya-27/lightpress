import 'package:flutter/material.dart';

import 'theme.dart';

/// 全局 navigator key，让后台任务（Store）在没有页面 context 时也能弹提示。
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

/// 从外部（相册分享）导入图片时，通知首页切到图片页（0=图片，1=视频）。
final ValueNotifier<int> externalTabRequest = ValueNotifier<int>(0);

/// 统一提示组件。
/// - 提示类（info）：亮色深墨绿 / 暗色浅青绿 #6EC1B4，说明/引导用
/// - 警告类（warn）：粉 #EE83A2 底色，无法达成/需注意时用
///
/// 不依赖 BuildContext，任何地方（含后台 Store）都能调用。
class Notice {
  static void info(String message) =>
      _show(message, hintColor, hintOnColor, Icons.info_outline);

  static void warn(String message) =>
      _show(message, warnColor, warnOnColor, Icons.report_problem_outlined);

  static void _show(
    String message,
    Color background,
    Color foreground,
    IconData icon,
  ) {
    final context = appNavigatorKey.currentContext;
    if (context == null) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(icon, color: foreground, size: 17),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                message,
                style: TextStyle(color: foreground, fontSize: 13, height: 1.4),
              ),
            ),
          ],
        ),
        backgroundColor: background,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
        // 居中胶囊，落在上传区附近（屏幕中下部），显眼但不挡底部
        margin: EdgeInsets.fromLTRB(48, 0, 48, 200),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
      ),
    );
  }
}
