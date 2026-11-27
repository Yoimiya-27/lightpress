import 'dart:io';

import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'notice.dart';
import 'photo_tab.dart';
import 'privacy_page.dart';
import 'progress.dart';
import 'temp_files.dart';
import 'theme.dart';
import 'video_tab.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _tab = 0;
  final PageController _pageController = PageController();

  static const _tabs = [
    (icon: Icons.photo_outlined, label: '图片'),
    (icon: Icons.videocam_outlined, label: '视频'),
  ];

  @override
  void initState() {
    super.initState();
    // 从相册分享图片进来时，自动切到图片页
    externalTabRequest.addListener(_onExternalTab);
  }

  void _onExternalTab() {
    if (mounted && externalTabRequest.value == 0) _switchTab(0);
  }

  @override
  void dispose() {
    externalTabRequest.removeListener(_onExternalTab);
    _pageController.dispose();
    super.dispose();
  }

  void _switchTab(int i) {
    setState(() => _tab = i);
    _pageController.animateToPage(
      i,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: surface,
      body: SafeArea(
        child: Column(
          children: [
            _navBar(),
            _tabBar(),
            _progressBar(),
            Expanded(
              child: PageView(
                controller: _pageController,
                onPageChanged: (i) => setState(() => _tab = i),
                physics: const NeverScrollableScrollPhysics(),
                // IndexedStack + KeepAlive 让两页状态常驻，切 tab 不销毁
                children: const [
                  _KeepAlive(child: PhotoTab()),
                  _KeepAlive(child: VideoTab()),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _navBar() {
    return SizedBox(
      height: 46,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 22),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const SizedBox(width: 40),
            const Text(
              '轻压',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.3,
              ),
            ),
            SizedBox(
              width: 40,
              child: IconButton(
                padding: EdgeInsets.zero,
                alignment: Alignment.centerRight,
                icon: Icon(Icons.more_horiz, size: 22, color: ink),
                tooltip: '关于',
                onPressed: _showAbout,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tabBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 4, 22, 6),
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: appBg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: List.generate(_tabs.length, (i) {
            final active = _tab == i;
            final t = _tabs[i];
            return Expanded(
              child: GestureDetector(
                onTap: () => _switchTab(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  decoration: BoxDecoration(
                    color: active ? surface : Colors.transparent,
                    borderRadius: BorderRadius.circular(9),
                    boxShadow: active
                        ? [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.06),
                              blurRadius: 8,
                              offset: const Offset(0, 1),
                            ),
                          ]
                        : null,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(t.icon, size: 16, color: active ? tiffanyDeep : ink3),
                      const SizedBox(width: 6),
                      Text(
                        t.label,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                          color: active ? tiffanyDeep : ink2,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }

  /// 进度条区：图片、视频各一条独立进度，可同时显示，互不干扰。
  Widget _progressBar() {
    return Column(
      children: [
        _progressLane(TaskProgress.instance.photo),
        _progressLane(TaskProgress.instance.video),
      ],
    );
  }

  Widget _progressLane(ProgressLane lane) {
    return AnimatedBuilder(
      animation: lane,
      builder: (context, _) {
        if (!lane.active) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(22, 2, 22, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${lane.label}压缩中 ${(lane.value * 100).round()}%',
                    style: TextStyle(fontSize: 11, color: tiffanyDeep, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(
                  value: lane.value,
                  minHeight: 4,
                  backgroundColor: const Color(0xFFEAEAEA),
                  valueColor: AlwaysStoppedAnimation<Color>(tiffany),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showAbout() {
    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          Future<int> cacheBytes() => TempFiles.sizeBytes();

          return FutureBuilder<int>(
            future: cacheBytes(),
            builder: (context, snap) {
              final bytes = snap.data ?? 0;
              final cacheText = bytes >= 1024 * 1024
                  ? '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB'
                  : '${(bytes / 1024).round()} KB';
              return AlertDialog(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                title: const Text(
                  '轻压',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                ),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FutureBuilder<PackageInfo>(
                        future: PackageInfo.fromPlatform(),
                        builder: (context, infoSnap) {
                          final ver = infoSnap.data?.version ?? '';
                          return Text(
                            '图片压缩（含 GIF）、视频压缩，全部在手机本地完成，文件不会上传。'
                            '\n\n版本 ${ver.isEmpty ? '' : ver}',
                            style: TextStyle(
                                fontSize: 13, color: ink2, height: 1.6),
                          );
                        },
                      ),
                      const SizedBox(height: 14),
                      Text('外观', style: TextStyle(fontSize: 12, color: ink2)),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          for (final m in AppThemeMode.values)
                            GestureDetector(
                              onTap: () async {
                                await theme.setMode(m);
                                if (context.mounted) setState(() {});
                              },
                              child: Container(
                                margin: const EdgeInsets.only(right: 8),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 7),
                                decoration: BoxDecoration(
                                  color: theme.mode == m ? tiffanySoft : surfaceAlt,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: theme.mode == m ? tiffany : divider,
                                    width: 1,
                                  ),
                                ),
                                child: Text(
                                  m == AppThemeMode.system
                                      ? '跟随系统'
                                      : m == AppThemeMode.light
                                          ? '浅色'
                                          : '深色',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: theme.mode == m ? tiffanyDeep : ink2,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text('临时缓存：$cacheText',
                          style: TextStyle(fontSize: 12, color: ink3)),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          TextButton(
                            onPressed: () async {
                              final n = await TempFiles.clearAll();
                              if (context.mounted) setState(() {});
                              Notice.info(n > 0 ? '已清理 $n 个临时文件' : '缓存已是空的');
                            },
                            child: Text('清理缓存',
                                style: TextStyle(color: tiffanyDeep, fontSize: 12)),
                          ),
                          const SizedBox(width: 8),
                          TextButton(
                            onPressed: () {
                              Navigator.pop(context);
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) => const PrivacyPage()),
                              );
                            },
                            child: Text('查看隐私政策',
                                style: TextStyle(color: tiffanyDeep, fontSize: 12)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text('好的', style: TextStyle(color: tiffanyDeep)),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

/// 让 PageView 的子页面保持存活，切 tab 不销毁状态。
class _KeepAlive extends StatefulWidget {
  const _KeepAlive({required this.child});
  final Widget child;

  @override
  State<_KeepAlive> createState() => _KeepAliveState();
}

class _KeepAliveState extends State<_KeepAlive>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
