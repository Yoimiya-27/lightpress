import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'state.dart';
import 'theme.dart';
import 'video_compressor.dart';
import 'widgets.dart';

/// 视频压缩页：纯视图，支持多选批量，状态与任务在 [VideoStore]。
class VideoTab extends StatelessWidget {
  const VideoTab({super.key});

  VideoStore get _s => VideoStore.instance;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _s,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.fromLTRB(22, 10, 22, 26),
        children: [
          _sectionHeader('视频压缩', '把视频压小一点，方便保存和分享。支持一次选多个批量处理。'),
          const SizedBox(height: 24),
          // 压缩/保存中锁定参数，避免改参数清掉已完成的结果
          IgnorePointer(
            ignoring: _s.busy,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _modeSwitch(),
                const SizedBox(height: 14),
                if (_s.mode == VideoMode.target) _targetSection() else _presetSection(),
                const SizedBox(height: 16),
                _formatSection(),
              ],
            ),
          ),
          const SizedBox(height: 24),
          _dropArea(),
          if (_s.items.isNotEmpty) ...[
            const SizedBox(height: 22),
            _listHeader(),
            const SizedBox(height: 10),
            ...List.generate(_s.items.length, (i) => _itemCard(context, _s.items[i], i)),
            const SizedBox(height: 20),
            _compressButton(),
            if (_s.busy && !_s.saving) ...[
              const SizedBox(height: 10),
              _cancelButton(),
            ],
          ],
          const SizedBox(height: 26),
          const PrivacyNote(text: '视频不会离开你的手机'),
        ],
      ),
    );
  }

  Widget _sectionHeader(String title, String subtitle) {
    return Stack(
      children: [
        Padding(
          padding: const EdgeInsets.only(right: 76, bottom: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 29,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.6,
                  height: 1.25,
                  color: ink,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                subtitle,
                style: TextStyle(fontSize: 14, color: ink2, height: 1.5),
              ),
            ],
          ),
        ),
        const Positioned(right: 2, top: 6, child: VideoMark(size: 64)),
      ],
    );
  }

  Widget _listHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Text('视频', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        Row(
          children: [
            Text('${_s.items.length} 个', style: TextStyle(fontSize: 11, color: ink3)),
            const SizedBox(width: 10),
            GestureDetector(
              onTap: _s.busy ? null : _s.clearAll,
              child: Text('清空', style: TextStyle(fontSize: 11, color: ink3)),
            ),
          ],
        ),
      ],
    );
  }

  Widget _modeSwitch() {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: appBg,
        borderRadius: BorderRadius.circular(11),
      ),
      child: Row(
        children: [
          _modeButton('按档位', VideoMode.preset),
          _modeButton('按大小', VideoMode.target),
        ],
      ),
    );
  }

  Widget _modeButton(String label, VideoMode mode) {
    final active = _s.mode == mode;
    return Expanded(
      child: GestureDetector(
        onTap: () => _s.setMode(mode),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: active ? surface : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            boxShadow: active
                ? [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 6, offset: const Offset(0, 1))]
                : null,
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              fontWeight: active ? FontWeight.w600 : FontWeight.w500,
              color: active ? tiffanyDeep : ink2,
            ),
          ),
        ),
      ),
    );
  }

  Widget _targetSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('目标大小', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            Text(
              _s.items.isEmpty ? '选视频后自动选单位' : '最大 ${VideoCompressor.formatBytes(_s.maxBytes)}',
              style: TextStyle(fontSize: 11, color: ink3),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          height: 50,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFFE3E3E3)),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Expanded(
                child: _TargetInput(
                  value: _s.targetText,
                  hint: '默认 50 ${_s.unit.label}',
                  onChanged: _s.updateTargetText,
                ),
              ),
              Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: surfaceAlt,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: SizeUnit.values.map(_unitChip).toList(),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '灰色单位表示当前视频压不到，点按可查看原因',
          style: TextStyle(fontSize: 11, color: ink3),
        ),
      ],
    );
  }

  Widget _unitChip(SizeUnit unit) {
    final active = _s.unit == unit;
    final reachable = _s.items.isEmpty ||
        VideoCompressor.isUnitReachable(originalBytes: _s.maxBytes, unit: unit);
    return GestureDetector(
      onTap: () => _s.setUnit(unit),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: !reachable
              ? const Color(0xFFECECEE)
              : active
                  ? tiffany
                  : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Text(
          unit.label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: !reachable ? ink3 : active ? surface : ink2,
          ),
        ),
      ),
    );
  }

  Widget _presetSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('压缩档位', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        const SizedBox(height: 10),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 9,
            crossAxisSpacing: 9,
            childAspectRatio: 3.4,
          ),
          itemCount: kVideoPresets.length,
          itemBuilder: (context, i) {
            final preset = kVideoPresets[i];
            final active = _s.presetIndex == i;
            return GestureDetector(
              onTap: () => _s.setPreset(i),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                decoration: BoxDecoration(
                  color: active ? tiffanySoft : surfaceAlt2,
                  border: Border.all(
                    color: active ? tiffany : const Color(0xFFEEEEEE),
                    width: active ? 1.4 : 1,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      preset.label,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: active ? tiffanyDeep : ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      preset.hint,
                      style: TextStyle(fontSize: 10, color: active ? tiffanyDeep : ink3),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _formatSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('输出格式', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            Text('不选则原样', style: TextStyle(fontSize: 11, color: ink3)),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(spacing: 7, children: VideoOutFormat.values.map(_formatChip).toList()),
        Padding(
          padding: EdgeInsets.only(top: 8, left: 2),
          child: Text(
            '转码后统一为 MP4 容器；已达标且选「原样」时保留原格式',
            style: TextStyle(fontSize: 11, color: hintColor, height: 1.4),
          ),
        ),
      ],
    );
  }

  Widget _formatChip(VideoOutFormat f) {
    final active = _s.outFormat == f;
    return GestureDetector(
      onTap: () => _s.setFormat(f),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: active ? tiffanySoft : surfaceAlt,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          f.label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: active ? FontWeight.w600 : FontWeight.w400,
            color: active ? tiffanyDeep : ink2,
          ),
        ),
      ),
    );
  }

  Widget _dropArea() {
    return GestureDetector(
      onTap: _s.busy ? null : _s.addVideos,
      child: DashedRoundedBorder(
        child: Container(
          height: 150,
          decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const VideoMark(size: 52),
              const SizedBox(height: 10),
              Text(
                _s.items.isEmpty ? '点击选择视频（可多选）' : '继续添加视频',
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              Text(
                '含多个视频 · 自动跳过重复 · 不覆盖已选',
                style: TextStyle(fontSize: 12, color: ink3),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _itemCard(BuildContext context, VideoItem item, int index) {
    return Stack(
      children: [
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.fromLTRB(13, 13, 42, 13),
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFFE9E9E9)),
            borderRadius: BorderRadius.circular(15),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: 92,
                  height: 62,
                  child: item.thumb != null
                      ? Image.memory(item.thumb!, fit: BoxFit.cover)
                      : Container(
                          color: const Color(0xFF111111),
                          child: const Center(
                            child: Icon(Icons.movie_outlined, color: Colors.white54, size: 24),
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text('第 ${index + 1} 个', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                        if (item.durationText.isNotEmpty) ...[
                          const SizedBox(width: 7),
                          Text(item.durationText, style: TextStyle(fontSize: 11, color: ink3)),
                        ],
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (item.outcome == null)
                      Text(
                        VideoCompressor.formatBytes(item.originalBytes),
                        style: TextStyle(fontSize: 11, color: ink2),
                      )
                    else
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                VideoCompressor.formatBytes(item.outcome!.originalBytes),
                                style: TextStyle(fontSize: 11, color: ink3, decoration: TextDecoration.lineThrough),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                VideoCompressor.formatBytes(item.outcome!.outputBytes),
                                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: tiffanyDeep),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                                          Text(
                        // 显示实际输出格式（转码固定 MP4；已达标复用原文件时按原容器）
                        '${item.outcome!.ext.toUpperCase()} · 缩小 ${item.outcome!.savedPercent}%'
                        '${item.customName == null ? '' : ' · ${item.customName}.${item.outcome!.ext}'}',
                            style: TextStyle(fontSize: 10, color: ink3),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    if (item.outcome != null) ...[
                      const SizedBox(height: 7),
                      GestureDetector(
                        onTap: () => _editName(context, item, item.outcome!.ext),
                        child: Text('重命名', style: TextStyle(fontSize: 11, color: hintColor)),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        // 删除按钮：卡片右上角，浅灰 × 无底色
        Positioned(
          right: 6,
          top: 6,
          child: GestureDetector(
            onTap: _s.busy ? null : () => _s.removeAt(index),
            child: Padding(
              padding: EdgeInsets.all(4),
              child: Icon(Icons.close, size: 18, color: ink3),
            ),
          ),
        ),
      ],
    );
  }

  Widget _compressButton() {
    final hasResults = _s.hasResults;
    return SizedBox(
      height: 52,
      child: ElevatedButton(
        onPressed: _s.busy || _s.saving ? null : (hasResults ? _s.saveAll : _s.compress),
        style: ElevatedButton.styleFrom(
          backgroundColor: tiffany,
          disabledBackgroundColor: tiffany.withOpacity(0.6),
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        child: _s.busy
            ? Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    '压缩中 ${_s.progress.round()}%',
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                ],
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  DownloadMark(size: 18),
                  const SizedBox(width: 9),
                  Text(
                    hasResults ? '保存 ${_s.saveableCount} 个到相册' : '开始压缩（${_s.items.length} 个）',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
      ),
    );
  }

  /// 压缩进行时才出现的强制取消按钮（平时不可见）。
  Widget _cancelButton() {
    return SizedBox(
      height: 40,
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: _s.cancel,
        icon: const Icon(Icons.close, size: 16),
        label: const Text('取消压缩', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        style: OutlinedButton.styleFrom(
          foregroundColor: hintColor,
          side: BorderSide(color: hintColor, width: 1.2),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }

  void _editName(BuildContext context, VideoItem item, String ext) {
    final controller = TextEditingController(text: item.customName ?? '');
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('文件名', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(
            hintText: '留空则自动生成',
            hintStyle: TextStyle(color: ink3),
            suffixText: '.$ext',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('取消', style: TextStyle(color: ink2)),
          ),
          TextButton(
            onPressed: () {
              final text = controller.text.trim();
              _s.setCustomName(item, text.isEmpty ? null : text);
              Navigator.pop(ctx);
            },
            child: Text('确定', style: TextStyle(color: tiffanyDeep)),
          ),
        ],
      ),
    );
  }
}

/// 目标值输入框：自己持有 controller，避免 AnimatedBuilder 重建时光标跳动。
class _TargetInput extends StatefulWidget {
  const _TargetInput({required this.value, required this.hint, required this.onChanged});
  final String value;
  final String hint;
  final ValueChanged<String> onChanged;

  @override
  State<_TargetInput> createState() => _TargetInputState();
}

class _TargetInputState extends State<_TargetInput> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.value);
  }

  @override
  void didUpdateWidget(covariant _TargetInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != _controller.text) {
      _controller.value = _controller.value.copyWith(
        text: widget.value,
        selection: TextSelection.collapsed(offset: widget.value.length),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      // 允许小数（MB/GB 目标是 0.03、0.5 这类值），但只允许一个小数点
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*$'))],
      onChanged: widget.onChanged,
      style: TextStyle(fontSize: 17, color: ink),
      decoration: InputDecoration(
        hintText: widget.hint,
        hintStyle: TextStyle(color: ink3),
        border: InputBorder.none,
        isDense: true,
      ),
    );
  }
}
