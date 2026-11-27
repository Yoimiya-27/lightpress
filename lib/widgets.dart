import 'package:flutter/material.dart';

import 'theme.dart';

/// 右上角线稿图标：与 App 图标同母题（两侧箭头挤中间方框），
/// 但用细绿线 + 小星点，与图标呼应而不雷同。
class HeroMark extends StatelessWidget {
  const HeroMark({super.key, this.size = 64});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _HeroMarkPainter()),
    );
  }
}

class _HeroMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 64.0;
    canvas.save();
    canvas.scale(s);

    final teal = Paint()
      ..color = tiffany
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // 中间被挤压的方框：左右两边内凹
    final box = Path()
      ..moveTo(23, 21)
      ..lineTo(41, 21)
      ..quadraticBezierTo(35, 32, 41, 43)
      ..lineTo(23, 43)
      ..quadraticBezierTo(29, 32, 23, 21)
      ..close();
    canvas.drawPath(box, teal);

    // 左箭头
    canvas.drawPath(
      Path()
        ..moveTo(3, 32)
        ..lineTo(17, 32)
        ..moveTo(17, 32)
        ..lineTo(12.5, 27.5)
        ..moveTo(17, 32)
        ..lineTo(12.5, 36.5),
      teal,
    );
    // 右箭头
    canvas.drawPath(
      Path()
        ..moveTo(61, 32)
        ..lineTo(47, 32)
        ..moveTo(47, 32)
        ..lineTo(51.5, 27.5)
        ..moveTo(47, 32)
        ..lineTo(51.5, 36.5),
      teal,
    );

    // 右上角小星点
    final pale = Paint()
      ..color = tiffanyPale
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      Path()
        ..moveTo(54, 12)
        ..lineTo(54, 22)
        ..moveTo(49, 17)
        ..lineTo(59, 17),
      pale,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 上传区里的「照片 + 加号」简笔画。
class PhotoPlusMark extends StatelessWidget {
  const PhotoPlusMark({super.key, this.width = 52, this.height = 46});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(painter: _PhotoPlusPainter()),
    );
  }
}

class _PhotoPlusPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 52.0;
    final sy = size.height / 46.0;
    canvas.save();
    canvas.scale(sx, sy);

    final paint = Paint()
      ..color = tiffany
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    final rect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(3, 7, 46, 34),
      const Radius.circular(7),
    );
    canvas.drawRRect(rect, paint);

    canvas.drawPath(
      Path()
        ..moveTo(15, 7)
        ..lineTo(19, 3)
        ..lineTo(33, 3)
        ..lineTo(37, 7),
      paint..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round,
    );

    canvas.drawCircle(const Offset(26, 23), 7, paint);
    canvas.drawPath(
      Path()
        ..moveTo(26, 18)
        ..lineTo(26, 28)
        ..moveTo(21, 23)
        ..lineTo(31, 23),
      paint..strokeCap = StrokeCap.round,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 虚线圆角边框（上传区）。
class DashedRoundedBorder extends StatelessWidget {
  const DashedRoundedBorder({
    super.key,
    required this.child,
    this.color = const Color(0xFFCFCFCF),
    this.radius = 18,
    this.strokeWidth = 1.5,
  });

  final Widget child;
  final Color color;
  final double radius;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DashedPainter(
        color: color,
        radius: radius,
        strokeWidth: strokeWidth,
      ),
      child: child,
    );
  }
}

class _DashedPainter extends CustomPainter {
  _DashedPainter({
    required this.color,
    required this.radius,
    required this.strokeWidth,
  });

  final Color color;
  final double radius;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    const dash = 6.0;
    const gap = 5.0;
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    final path = Path()..addRRect(rrect);

    // 沿路径按虚线长度逐段截取绘制
    for (final metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final end = (distance + dash).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, end), paint);
        distance += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedPainter old) =>
      old.color != color || old.radius != radius || old.strokeWidth != strokeWidth;
}

/// 下载箭头图标（压缩按钮 / 保存按钮）。
class DownloadMark extends StatelessWidget {
  const DownloadMark({super.key, this.size = 18, this.color = Colors.white});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _DownloadPainter(color: color)),
    );
  }
}

class _DownloadPainter extends CustomPainter {
  _DownloadPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 18.0;
    canvas.save();
    canvas.scale(s);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(
      Path()
        ..moveTo(9, 2)
        ..lineTo(9, 12)
        ..moveTo(5, 8)
        ..lineTo(9, 12)
        ..lineTo(13, 8),
      paint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(3, 15)
        ..lineTo(15, 15),
      paint,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DownloadPainter old) => old.color != color;
}

/// 结果区的绿色对勾圆圈。
class CheckMark extends StatelessWidget {
  const CheckMark({super.key, this.size = 38});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _CheckPainter()),
    );
  }
}

class _CheckPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 38.0;
    canvas.save();
    canvas.scale(s);
    final paint = Paint()
      ..color = tiffany
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawCircle(const Offset(19, 19), 17, paint);
    canvas.drawPath(
      Path()
        ..moveTo(11, 19.5)
        ..lineTo(16.5, 25)
        ..lineTo(27, 13.5),
      paint..strokeWidth = 2.4..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 视频简笔画：圆角框 + 播放三角。
class VideoMark extends StatelessWidget {
  const VideoMark({super.key, this.size = 18, this.color = const Color(0xFF0ABAB5)});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _VideoPainter(color: color)),
    );
  }
}

class _VideoPainter extends CustomPainter {
  _VideoPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 20.0;
    canvas.save();
    canvas.scale(s);
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(2, 4, 16, 12),
        const Radius.circular(3),
      ),
      p,
    );
    canvas.drawPath(
      Path()
        ..moveTo(8.5, 7.5)
        ..lineTo(8.5, 12.5)
        ..lineTo(13, 10)
        ..close(),
      p,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _VideoPainter old) => old.color != color;
}

/// 像素格子简笔画：3x3 方块阵。
class PixelMark extends StatelessWidget {
  const PixelMark({super.key, this.size = 18, this.color = const Color(0xFF0ABAB5)});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _PixelPainter(color: color)),
    );
  }
}

class _PixelPainter extends CustomPainter {
  _PixelPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 18.0;
    canvas.save();
    canvas.scale(s);
    final p = Paint()..color = color;
    const cells = [
      [0, 0], [1, 0], [2, 0],
      [0, 1], [2, 1],
      [0, 2], [1, 2], [2, 2],
    ];
    for (final c in cells) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(c[0] * 6.0, c[1] * 6.0, 5, 5),
          const Radius.circular(1),
        ),
        p,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PixelPainter old) => old.color != color;
}

/// 底部隐私提示（三个 tab 共用）。
class PrivacyNote extends StatelessWidget {
  const PrivacyNote({super.key, this.text = '文件不会离开你的手机'});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const LockMark(size: 13),
        const SizedBox(width: 6),
        Text(text, style: TextStyle(fontSize: 11, color: ink3)),
      ],
    );
  }
}

/// 底部隐私小锁图标。
class LockMark extends StatelessWidget {
  const LockMark({super.key, this.size = 13});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size + 1,
      child: CustomPaint(painter: _LockPainter()),
    );
  }
}

class _LockPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 13.0;
    canvas.save();
    canvas.scale(s);
    final paint = Paint()
      ..color = ink3
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(1, 6, 11, 7),
        const Radius.circular(2),
      ),
      paint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(3.5, 6)
        ..lineTo(3.5, 4)
        ..quadraticBezierTo(3.5, 1.5, 6.5, 1.5)
        ..quadraticBezierTo(9.5, 1.5, 9.5, 4)
        ..lineTo(9.5, 6),
      paint..strokeCap = StrokeCap.round,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
