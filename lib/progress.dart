import 'package:flutter/foundation.dart';

/// 单条任务进度（图片、视频各一条，互不干扰）。
class ProgressLane extends ChangeNotifier {
  bool _active = false;
  double _value = 0; // 0-1
  String _label = '';

  bool get active => _active;
  double get value => _value;
  String get label => _label;

  void start(String label) {
    _active = true;
    _value = 0;
    _label = label;
    notifyListeners();
  }

  void update(double value) {
    _value = value.clamp(0.0, 1.0);
    if (!_active) _active = true;
    notifyListeners();
  }

  void finish() {
    _active = false;
    _value = 0;
    _label = '';
    notifyListeners();
  }
}

/// 进度中心：图片、视频各持一条独立进度，可同时压缩而互不覆盖。
class TaskProgress {
  static final TaskProgress instance = TaskProgress._();
  TaskProgress._();

  final ProgressLane photo = ProgressLane();
  final ProgressLane video = ProgressLane();
}
