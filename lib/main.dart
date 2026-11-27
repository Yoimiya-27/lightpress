import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';

import 'home_page.dart';
import 'notice.dart';
import 'state.dart';
import 'theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await theme.load();
  // 处理从相册/其他 App 分享进来的图片
  _initShareReceiver();
  runApp(const LightPressApp());
}

Future<void> _initShareReceiver() async {
  try {
    void handle(List<SharedMediaFile> files) {
      final images = files
          .where((f) => f.type == SharedMediaType.image && f.path.isNotEmpty)
          .map((f) => XFile(f.path))
          .toList();
      if (images.isEmpty) return;
      PhotoStore.instance.addFiles(images);
      externalTabRequest.value = 0;
    }
    // App 已启动、从分享进入时走流
    ReceiveSharingIntent.instance.getMediaStream().listen(handle, onError: (_) {});
    // App 未启动、点分享启动时取初始 intent
    final initial = await ReceiveSharingIntent.instance.getInitialMedia();
    if (initial.isNotEmpty) handle(initial);
  } catch (_) {}
}

class LightPressApp extends StatelessWidget {
  const LightPressApp({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: theme,
      builder: (context, _) => MaterialApp(
        title: '轻压',
        debugShowCheckedModeBanner: false,
        navigatorKey: appNavigatorKey,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: theme.flutterThemeMode,
        // key 随主题变化：强制整棵页面树重建，让所有颜色 getter 重新读取。
        // 压缩任务在全局 Store 中，页面重建不影响正在进行的任务。
        home: HomePage(key: ValueKey(theme.isDark)),
        builder: (context, child) {
          // 跟随系统模式下，同步系统深浅色到控制器，让自定义颜色常量也跟着变
          if (theme.mode == AppThemeMode.system) {
            theme.updateSystemBrightness(MediaQuery.of(context).platformBrightness);
          }
          return child ?? const SizedBox.shrink();
        },
      ),
    );
  }
}
