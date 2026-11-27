import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'compressor.dart';
import 'state.dart';
import 'theme.dart';
import 'widgets.dart';

/// 照片压缩页：纯视图，所有状态与任务都在 [PhotoStore]，切 tab 不中断。
class PhotoTab extends StatelessWidget {
  const PhotoTab({super.key});

  PhotoStore get _s => PhotoStore.instance;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _s,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.fromLTRB(22, 10, 22, 26),
        children: [
          _sectionHeader('照片压缩', '把照片调成系统认可的大小，不多一点，也不少一点。支持一次选多张批量处理。'),
          const SizedBox(height: 24),
          // 压缩/保存中锁定参数，避免改参数清掉已完成的结果
          IgnorePointer(
            ignoring: _s.busy,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _modeSwitch(),
                const SizedBox(height: 14),
                if (_s.mode == SizeMode.target) _targetSection() else _qualitySection(),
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
          const PrivacyNote(text: '照片不会离开你的手机'),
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
        const Positioned(right: 2, top: 6, child: HeroMark(size: 64)),
      ],
    );
  }

  Widget _listHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text('照片', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        Row(
          children: [
            Text('${_s.items.length} 张', style: TextStyle(fontSize: 11, color: ink3)),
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
          _modeButton('按大小', SizeMode.target),
          _modeButton('按画质', SizeMode.quality),
        ],
      ),
    );
  }

  Widget _modeButton(String label, SizeMode mode) {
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
            Text('留空默认 ${PhotoStore.defaultKB}KB', style: TextStyle(fontSize: 11, color: ink3)),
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
                  hint: '默认 200',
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
                  children: [
                    _unitChip('KB', PhotoUnit.kb),
                    _unitChip('MB', PhotoUnit.mb),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 7,
          children: [
            _chip('公务员 10KB', 10, PhotoUnit.kb),
            _chip('会计 30KB', 30, PhotoUnit.kb),
            _chip('通用 200KB', 200, PhotoUnit.kb),
            _chip('1 MB', 1, PhotoUnit.mb),
          ],
        ),
      ],
    );
  }

  Widget _unitChip(String label, PhotoUnit unit) {
    final active = _s.unit == unit;
    return GestureDetector(
      onTap: () => _s.setUnit(unit),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: active ? tiffany : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: active ? surface : ink2,
          ),
        ),
      ),
    );
  }

  Widget _chip(String label, int value, PhotoUnit unit) {
    final unitBytes = unit == PhotoUnit.mb ? 1024 : 1;
    final active = _s.unit == unit && _s.targetKB == value * unitBytes;
    return GestureDetector(
      onTap: () => _s.setTargetKB(value * unitBytes, unit),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: active ? tiffanySoft : surfaceAlt,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(fontSize: 11, color: active ? tiffanyDeep : ink2),
        ),
      ),
    );
  }

  Widget _qualitySection() {
    final desc = _s.quality >= 85
        ? '高画质 · 体积较大'
        : _s.quality >= 60
            ? '均衡 · 推荐'
            : '低画质 · 体积更小';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('输出画质', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            Text('${_s.quality} / 100', style: TextStyle(fontSize: 12, color: ink2)),
          ],
        ),
        Slider(
          value: _s.quality.toDouble(),
          min: 1,
          max: 100,
          divisions: 99,
          activeColor: tiffany,
          inactiveColor: const Color(0xFFE3E3E3),
          onChanged: (v) => _s.setQuality(v.round()),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Text(desc, style: TextStyle(fontSize: 12, color: ink3)),
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 7,
          children: [
            _qualityChip('清晰 85', 85),
            _qualityChip('均衡 70', 70),
            _qualityChip('省空间 50', 50),
          ],
        ),
      ],
    );
  }

  Widget _qualityChip(String label, int q) {
    final active = _s.quality == q;
    return GestureDetector(
      onTap: () => _s.setQuality(q),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: active ? tiffanySoft : surfaceAlt,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(label, style: TextStyle(fontSize: 11, color: active ? tiffanyDeep : ink2)),
      ),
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
        Wrap(
          spacing: 7,
          children: OutFormat.values.map(_formatChip).toList(),
        ),
        if (_s.outFormat == OutFormat.png && _s.mode == SizeMode.target)
          Padding(
            padding: EdgeInsets.only(top: 8, left: 2),
            child: Text(
              'PNG 是无损格式，体积可能压不到目标值，建议改用 JPG 或 WEBP',
              style: TextStyle(fontSize: 11, color: hintColor, height: 1.4),
            ),
          ),
        if (_s.items.any((it) => it.isGif))
          Padding(
            padding: EdgeInsets.only(top: 6, left: 2),
            child: Text(
              'GIF 会保留动画，输出仍为 GIF，不受上面格式选项影响',
              style: TextStyle(fontSize: 11, color: hintColor, height: 1.4),
            ),
          ),
      ],
    );
  }

  Widget _formatChip(OutFormat f) {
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
      onTap: _s.busy ? null : _s.addImages,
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
              const PhotoPlusMark(width: 52, height: 46),
              const SizedBox(height: 10),
              Text(
                _s.items.isEmpty ? '点击选择照片（可多选）' : '继续添加照片',
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              Text(
                '含 GIF · 自动跳过重复 · 不覆盖已选',
                style: TextStyle(fontSize: 12, color: ink3),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _itemCard(BuildContext context, PhotoItem item, int index) {
    final estimate = _s.mode == SizeMode.target
        ? PhotoCompressor.estimateText(item.originalBytes, _s.targetKB)
        : '画质 ${_s.quality}';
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
                  width: 78,
                  height: 78,
                  child: Image.memory(
                    item.preview,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      color: appBg,
                      child: const Center(
                        child: Icon(Icons.image_outlined, size: 28, color: Colors.grey),
                      ),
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
                        Text('第 ${index + 1} 张', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                        if (item.isGif) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                            decoration: BoxDecoration(
                              color: tiffanySoft,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text('GIF', style: TextStyle(fontSize: 9, color: tiffanyDeep, fontWeight: FontWeight.w700)),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 7),
                    if (item.outcome == null && item.gifOutcome == null)
                      Text(
                        '${PhotoCompressor.formatBytes(item.originalBytes)} → 预计 $estimate',
                        style: TextStyle(fontSize: 11, color: ink2),
                      )
                    else
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                PhotoCompressor.formatBytes(
                                  item.gifOutcome?.originalBytes ?? item.outcome!.originalBytes,
                                ),
                                style: TextStyle(fontSize: 11, color: ink3, decoration: TextDecoration.lineThrough),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                PhotoCompressor.formatBytes(
                                  item.gifOutcome?.outputBytes ?? item.outcome!.outputBytes,
                                ),
                                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: tiffanyDeep),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          Text(
                            item.gifOutcome != null
                                ? 'GIF · ${item.gifOutcome!.frameCount} 帧 · ${item.gifOutcome!.width}×${item.gifOutcome!.height} · 缩小 ${item.gifOutcome!.savedPercent}%'
                                // 显示实际输出格式（大写），避免选了 WEBP 却拿到原 PNG 时误导
                                : '${item.outcome!.actualExt.toUpperCase()} · 缩小 ${item.outcome!.savedPercent}%',
                            style: TextStyle(fontSize: 10, color: ink3),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    if (item.outcome != null || item.gifOutcome != null) ...[
                      const SizedBox(height: 7),
                      Row(
                        children: [
                          GestureDetector(
                            onTap: () => _editName(context, item),
                            child: Text('重命名', style: TextStyle(fontSize: 11, color: hintColor)),
                          ),
                          const SizedBox(width: 14),
                          GestureDetector(
                            onTap: () => _s.shareAt(index),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.ios_share, size: 13, color: hintColor),
                                const SizedBox(width: 3),
                                Text('分享', style: TextStyle(fontSize: 11, color: hintColor)),
                              ],
                            ),
                          ),
                        ],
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

  void _editName(BuildContext context, PhotoItem item) {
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
            suffixText: '.${item.isGif ? 'gif' : item.outcome?.actualExt ?? 'jpg'}',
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
                    _s.doneCount > 0 ? '处理中 ${_s.doneCount}/${_s.items.length}' : '处理中…',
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
                    // 保存数量只算已压缩的项，避免"显示 2 张、实际只存 1 张"
                    hasResults ? '保存 ${_s.saveableCount} 张到相册' : '开始压缩（${_s.items.length} 张）',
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
}

/// 目标值输入框：自己持有 controller，避免 AnimatedBuilder 重建时光标跳动。
/// 外部（点 chip / 切单位）改变 value 时同步进来。
class _TargetInput extends StatefulWidget {
  const _TargetInput({
    required this.value,
    required this.hint,
    required this.onChanged,
  });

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
    // 只在外部值与当前输入不一致时同步（点击 chip / 切单位），不打断用户输入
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
