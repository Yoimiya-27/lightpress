import 'dart:async';

import 'package:flutter/material.dart';

import 'notice.dart';
import 'theme.dart';

/// 全局居中完成提示：不依赖当前页面/tab，压缩完成后在屏幕中央弹出卡片，
/// 几秒后自动消失。以后新增的任何界面都能直接调用。
class Completion {
  static OverlayEntry? _entry;
  static Timer? _timer;

  /// [title] 主标题，如"图片压缩完成"
  /// [subtitle] 副标题，如"3 张已压缩，可保存"
  /// [tone] true=成功(蒂芙尼绿)，false=提醒(墨绿)
  static void show({
    required String title,
    String? subtitle,
    bool success = true,
  }) {
    final overlay = appNavigatorKey.currentState?.overlay;
    if (overlay == null) return;

    _timer?.cancel();
    _entry?.remove();

    final color = success ? tiffany : hintColor;
    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (context) => _CompletionCard(
        title: title,
        subtitle: subtitle,
        color: color,
        success: success,
        onDismiss: () {
          entry.remove();
          if (_entry == entry) {
            _entry = null;
            _timer?.cancel();
          }
        },
      ),
    );
    _entry = entry;
    overlay.insert(entry);
    _timer = Timer(const Duration(seconds: 2), () {
      if (_entry == entry) {
        entry.remove();
        _entry = null;
      }
    });
  }
}

class _CompletionCard extends StatefulWidget {
  const _CompletionCard({
    required this.title,
    this.subtitle,
    required this.color,
    required this.success,
    required this.onDismiss,
  });

  final String title;
  final String? subtitle;
  final Color color;
  final bool success;
  final VoidCallback onDismiss;

  @override
  State<_CompletionCard> createState() => _CompletionCardState();
}

class _CompletionCardState extends State<_CompletionCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late final Animation<double> _scale;
  late final Animation<double> _fade;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _scale = CurvedAnimation(parent: _c, curve: Curves.easeOutBack);
    _fade = CurvedAnimation(parent: _c, curve: Curves.easeOut);
    _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: Material(
        color: Colors.transparent,
        child: Center(
          child: FadeTransition(
            opacity: _fade,
            child: ScaleTransition(
              scale: _scale,
              child: GestureDetector(
                onTap: widget.onDismiss,
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 48),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 26,
                    vertical: 24,
                  ),
                  decoration: BoxDecoration(
                    color: surface,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.14),
                        blurRadius: 30,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: widget.color.withOpacity(0.12),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          widget.success ? Icons.check_rounded : Icons.info_outline_rounded,
                          color: widget.color,
                          size: 32,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        widget.title,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: ink,
                        ),
                      ),
                      if (widget.subtitle != null) ...[
                        const SizedBox(height: 7),
                        Text(
                          widget.subtitle!,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            color: ink2,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
