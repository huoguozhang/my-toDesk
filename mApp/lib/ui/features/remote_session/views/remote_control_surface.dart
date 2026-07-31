import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../platform/models/platform_models.dart';

/// 触控模式枚举
enum TouchMode {
  /// 触控模式：单指点击=左键，长按=右键，双指=滚轮
  touch,

  /// 指针模式：单指滑动=移动光标，单指点击=左键
  pointer,
}

/// 远程控制交互面：把触控手势转换为归一化控制事件并下发。
///
/// 归一化坐标（0~1）与被控端分辨率无关，具体映射由被控端完成。
class RemoteControlSurface extends StatefulWidget {
  const RemoteControlSurface({
    super.key,
    required this.remoteView,
    required this.onControl,
  });

  /// 平台层构建的远端画面视图
  final Widget remoteView;

  /// 控制事件回调
  final Future<void> Function(ControlEvent event) onControl;

  @override
  State<RemoteControlSurface> createState() => _RemoteControlSurfaceState();
}

class _RemoteControlSurfaceState extends State<RemoteControlSurface> {
  TouchMode _mode = TouchMode.touch;
  double _scale = 1.0;

  // 长按检测
  Timer? _longPressTimer;
  bool _isLongPress = false;
  bool _isDragging = false;

  // 双指起始距离
  double _initialScale = 1.0;

  Size _surfaceSize = Size.zero;

  ControlEvent _normalize(
    ControlEventType type,
    Offset local, {
    double? delta,
    int? button,
  }) {
    final nx = _surfaceSize.width > 0
        ? (local.dx / _surfaceSize.width).clamp(0.0, 1.0)
        : 0.0;
    final ny = _surfaceSize.height > 0
        ? (local.dy / _surfaceSize.height).clamp(0.0, 1.0)
        : 0.0;
    return ControlEvent(
      type: type,
      x: nx,
      y: ny,
      delta: delta,
      button: button,
    );
  }

  void _emit(ControlEvent event) => widget.onControl(event);

  // --- 触控模式 ---

  void _onTouchTapUp(TapUpDetails d) {
    _longPressTimer?.cancel();
    if (_isLongPress) {
      // 长按后抬起 → 释放拖拽
      _isLongPress = false;
      _isDragging = false;
      _emit(_normalize(ControlEventType.mouseUp, d.localPosition, button: 0));
    } else {
      // 轻点 → 左键单击
      _emit(_normalize(ControlEventType.tap, d.localPosition));
    }
  }

  void _onTouchTapDown(TapDownDetails d) {
    _isLongPress = false;
    _isDragging = false;
    _longPressTimer?.cancel();
    _longPressTimer = Timer(const Duration(milliseconds: 500), () {
      _isLongPress = true;
      // 长按 → 右键按下
      _emit(
        _normalize(
          ControlEventType.mouseDown,
          d.globalPosition,
          button: 1,
        ),
      );
    });
  }

  void _onTouchPanStart(DragStartDetails d) {
    if (_isLongPress) {
      _isDragging = true;
      // 长按后拖动 → 左键按下
      _emit(
        _normalize(
          ControlEventType.mouseDown,
          d.globalPosition,
          button: 0,
        ),
      );
    }
  }

  void _onTouchPanUpdate(DragUpdateDetails d) {
    if (_isDragging) {
      _emit(_normalize(ControlEventType.mouseMove, d.globalPosition));
    }
  }

  void _onTouchPanEnd(DragEndDetails d) {
    if (_isDragging) {
      _isDragging = false;
      _emit(const ControlEvent(type: ControlEventType.mouseUp, button: 0));
    }
  }

  // --- 双指缩放/滚轮 ---

  void _onScaleStart(ScaleStartDetails d) {
    if (d.pointerCount >= 2) {
      _initialScale = _scale;
    }
  }

  void _onScaleUpdate(ScaleUpdateDetails d) {
    if (d.pointerCount >= 2) {
      // 双指滑动 → 滚轮
      _emit(
        ControlEvent(
          type: ControlEventType.scroll,
          delta: d.focalPointDelta.dy,
        ),
      );

      // 双指缩放 → 本地变换
      setState(() {
        _scale = (_initialScale * d.scale).clamp(0.5, 3.0);
      });
    }
  }

  // --- 指针模式 ---

  void _onPointerTapUp(TapUpDetails d) {
    _emit(_normalize(ControlEventType.tap, d.localPosition));
  }

  void _onPointerPanUpdate(DragUpdateDetails d) {
    _emit(_normalize(ControlEventType.mouseMove, d.globalPosition));
  }

  @override
  void dispose() {
    _longPressTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _surfaceSize = constraints.biggest;

        return Stack(
          children: [
            // 远端画面（带缩放变换）
            Positioned.fill(
              child: GestureDetector(
                onScaleStart: _onScaleStart,
                onScaleUpdate: _onScaleUpdate,
                child: Transform.scale(
                  scale: _scale,
                  child: widget.remoteView,
                ),
              ),
            ),

            // 手势捕获层（透明覆盖）
            Positioned.fill(
              child: _mode == TouchMode.touch
                  ? GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapDown: _onTouchTapDown,
                      onTapUp: _onTouchTapUp,
                      onPanStart: _onTouchPanStart,
                      onPanUpdate: _onTouchPanUpdate,
                      onPanEnd: _onTouchPanEnd,
                    )
                  : GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapUp: _onPointerTapUp,
                      onPanUpdate: _onPointerPanUpdate,
                    ),
            ),

            // 底部控制工具条
            Align(
              alignment: Alignment.bottomCenter,
              child: _ControlToolbar(
                mode: _mode,
                onModeChanged: (m) => setState(() => _mode = m),
                onControl: _emit,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// 底部控制工具条。
class _ControlToolbar extends StatelessWidget {
  const _ControlToolbar({
    required this.mode,
    required this.onModeChanged,
    required this.onControl,
  });

  final TouchMode mode;
  final ValueChanged<TouchMode> onModeChanged;
  final void Function(ControlEvent event) onControl;

  Future<void> _inputText(BuildContext context) async {
    final text = await showDialog<String>(
      context: context,
      builder: (_) => const _TextInputDialog(),
    );
    if (text != null && text.isNotEmpty) {
      onControl(ControlEvent(type: ControlEventType.text, text: text));
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.black54,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 模式切换
            IconButton(
              tooltip: mode == TouchMode.touch ? '触控模式' : '指针模式',
              icon: Icon(
                mode == TouchMode.touch ? Icons.touch_app : Icons.mouse,
                color: Colors.white,
              ),
              onPressed: () => onModeChanged(
                mode == TouchMode.touch ? TouchMode.pointer : TouchMode.touch,
              ),
            ),
            IconButton(
              tooltip: '文本输入',
              icon: const Icon(Icons.keyboard, color: Colors.white),
              onPressed: () => _inputText(context),
            ),
            IconButton(
              tooltip: '右键',
              icon: const Icon(Icons.mouse, color: Colors.white),
              onPressed: () => onControl(
                const ControlEvent(type: ControlEventType.mouseDown, button: 1),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 文本输入弹窗。
class _TextInputDialog extends StatefulWidget {
  const _TextInputDialog();

  @override
  State<_TextInputDialog> createState() => _TextInputDialogState();
}

class _TextInputDialogState extends State<_TextInputDialog> {
  final TextEditingController _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('文本输入'),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        decoration: const InputDecoration(hintText: '输入要发送的文本'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_ctrl.text),
          child: const Text('发送'),
        ),
      ],
    );
  }
}