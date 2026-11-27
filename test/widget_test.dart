// 轻压 App 的冒烟测试 + 关键逻辑回归测试。
//
// 回归用例对应代码评审发现的三个问题：
//   1. 输出格式与后缀不符 → sourceExt / extOfPath
//   2. 目标值切换单位被悄悄改掉 → formatTargetFor
//   3. 视频已达标时格式标注 → extOfPath
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:lightpress/compressor.dart';
import 'package:lightpress/main.dart';
import 'package:lightpress/state.dart';
import 'package:lightpress/theme.dart';
import 'package:lightpress/video_compressor.dart';

void main() {
  group('图片输出格式', () {
    test('PNG 达标且选「原样」：后缀与内容都必须是 PNG', () async {
      final dir = await Directory.systemTemp.createTemp('lp_test_');
      final f = File('${dir.path}/sample.png');
      // 最小合法 1x1 PNG
      await f.writeAsBytes(base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg=='));

      final r = await PhotoCompressor.compress(
        inputPath: f.path,
        targetKB: 1000, // 远大于原图，必然走"已达标"分支
        width: 1,
        height: 1,
        outFormat: OutFormat.keep,
      );

      // 修复前这里会是 'jpg'（用了 outFormat.ext），但字节其实是 PNG
      expect(r.actualExt, 'png', reason: '选原样时不能把 PNG 标成 jpg');
      expect(r.bytes.length, await f.length(), reason: '达标时应原样复用字节');

      await dir.delete(recursive: true);
    });

    test('sourceExt 只认可直接复用的通用格式', () {
      expect(PhotoCompressor.sourceExt('/a/b.jpg'), 'jpg');
      expect(PhotoCompressor.sourceExt('/a/b.JPEG'), 'jpg');
      expect(PhotoCompressor.sourceExt('/a/b.png'), 'png');
      expect(PhotoCompressor.sourceExt('/a/b.WEBP'), 'webp');
      // HEIC / BMP 无法原样交付，必须转码
      expect(PhotoCompressor.sourceExt('/a/b.heic'), isNull);
      expect(PhotoCompressor.sourceExt('/a/b.bmp'), isNull);
    });
  });

  group('目标大小单位换算', () {
    test('30KB 切到 MB 不会显示成 0.0、也不会回落到默认值', () {
      const bytes = 30 * 1024;
      final shown = PhotoStore.formatTargetFor(bytes, PhotoUnit.mb);
      expect(shown, '0.03');
      // 解析回来应接近原来的 30KB（允许舍入误差）
      final back = (double.parse(shown) * PhotoUnit.mb.bytesPerUnit).round();
      expect((back - bytes).abs(), lessThan(1024));
    });

    test('整数目标显示不带多余小数', () {
      expect(PhotoStore.formatTargetFor(200 * 1024, PhotoUnit.kb), '200');
      expect(PhotoStore.formatTargetFor(1024 * 1024, PhotoUnit.mb), '1');
      expect(PhotoStore.formatTargetFor(1024 * 1024 * 3, PhotoUnit.mb), '3');
    });

    test('视频目标换算（MB / GB）', () {
      expect(VideoStore.formatTargetFor(50 * 1024 * 1024, SizeUnit.mb), '50');
      expect(VideoStore.formatTargetFor(1024 * 1024 * 1024, SizeUnit.gb), '1');
      // 50MB 切到 GB 应显示 0.05 而不是 50
      expect(VideoStore.formatTargetFor(50 * 1024 * 1024, SizeUnit.gb), '0.05');
    });
  });

  group('视频输出扩展名', () {
    test('按原文件容器如实标注', () {
      expect(VideoCompressor.extOfPath('/a/b.mov'), 'mov');
      expect(VideoCompressor.extOfPath('/a/b.MP4'), 'mp4');
      expect(VideoCompressor.extOfPath('/a/b.3gp'), '3gp');
      // 无扩展名 / 未知扩展名统一按 mp4（转码输出）
      expect(VideoCompressor.extOfPath('/a/noext'), 'mp4');
      expect(VideoCompressor.extOfPath('/a/b.xyz'), 'mp4');
    });
  });

  group('临时文件安全边界', () {
    test('VideoOutcome 默认 isTemp=false：原样复用的原视频不会被清理', () {
      const out = VideoOutcome(
        outputPath: '/storage/emulated/0/DCIM/Camera/original.mp4',
        originalBytes: 1000,
        outputBytes: 1000,
      );
      expect(out.isTemp, isFalse);
    });

    test('转码产物明确标记 isTemp=true：保存后可被清理', () {
      const out = VideoOutcome(
        outputPath: '/tmp/lightpress/x.mp4',
        originalBytes: 1000,
        outputBytes: 500,
        isTemp: true,
      );
      expect(out.isTemp, isTrue);
    });
  });


  group('暗色主题配色', () {
    test('默认（浅色）品牌色为 #0ABAB5', () {
      expect(tiffany.value, 0xFF0ABAB5);
      expect(ink.value, 0xFF1C1C1E);
    });

    test('强制深色时强调色 #3F6F6B、背景 #121A19、提示色 #6EC1B4', () async {
      await theme.setMode(AppThemeMode.dark);
      expect(tiffany.value, 0xFF3F6F6B);
      expect(appBg.value, 0xFF121A19);
      expect(hintColor.value, 0xFF6EC1B4);
      expect(ink.value, 0xFFE8F0EF);
      await theme.setMode(AppThemeMode.system);
    });
  });

  testWidgets('首页渲染冒烟测试', (WidgetTester tester) async {
    await tester.pumpWidget(const LightPressApp());
    expect(find.text('照片压缩'), findsOneWidget);
  });
}
