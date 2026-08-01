import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/utils/app_log.dart';
import '../../../../platform/models/platform_models.dart';
import 'pc_keyboard_panel.dart';

/// 触控模式枚举
enum TouchMode {
  /// 触控模式：单指点击=左键，长按=右键，单指拖拽=滚轮
  touch,

  /// 指针模式：单指拖拽=移动光标，单指点击=左键
  pointer,
}

/// 远程控制交互面：把触控手势转换为归一化控制事件并下发。
///
/// 归一化坐标（0~1）与被控端分辨率无关，具体映射由被控端完成。
/// 支持双指缩放+平移画面，单指点击/拖拽发送远程控制指令。
class RemoteControlSurface extends StatefulWidget {
  const RemoteControlSurface({
    super.key,
    required this.remoteView,
    required this.onControl,
  });

  final Widget remoteView;
  final Future<void> Function(ControlEvent event) onControl;

  @override
  State<RemoteControlSurface> createState() => _RemoteControlSurfaceState();
}

class _RemoteControlSurfaceState extends State<RemoteControlSurface> {
  static const _tag = 'ControlSurface';

  TouchMode _mode = TouchMode.touch;
  bool _showPcKeyboard = false;

  // 本地画面变换（双指操控）
  double _scale = 1.0;
  Offset _offset = Offset.zero;
  double _initialScale = 1.0;
  Offset _initialOffset = Offset.zero;
  Offset _initialFocalPoint = Offset.zero;

  // 手势状态
  bool _isSingleFingerDrag = false;

  // Listener tap 检测
  Offset? _pointerDownPos;
  DateTime? _pointerDownTime;
  Timer? _longPressTimer;
  bool _longPressFired = false;
  bool _isLongPressDragging = false; // 长按后拖动=滚轮

  // 工具栏自动隐藏
  bool _toolbarVisible = true;
  Timer? _toolbarHideTimer;

  // 原生输入法
  final FocusNode _nativeInputFocus = FocusNode();
  final TextEditingController _nativeInputCtrl = TextEditingController();
  String _lastInputText = '';

  Size _surfaceSize = Size.zero;

  @override
  void initState() {
    super.initState();
    _resetToolbarTimer();
  }

  /// 将屏幕坐标逆变换为远端归一化坐标（0~1）
  ControlEvent _normalize(
    ControlEventType type,
    Offset screenPos, {
    double? delta,
    int? button,
  }) {
    final cx = _surfaceSize.width / 2;
    final cy = _surfaceSize.height / 2;

    // 逆变换：screen → content coordinate
    final contentX = (screenPos.dx - cx - _offset.dx) / _scale + cx;
    final contentY = (screenPos.dy - cy - _offset.dy) / _scale + cy;

    final nx = _surfaceSize.width > 0
        ? (contentX / _surfaceSize.width).clamp(0.0, 1.0)
        : 0.0;
    final ny = _surfaceSize.height > 0
        ? (contentY / _surfaceSize.height).clamp(0.0, 1.0)
        : 0.0;
    return ControlEvent(
      type: type,
      x: nx,
      y: ny,
      delta: delta,
      button: button,
    );
  }

  void _emit(ControlEvent event) {
    AppLog.d(_tag, 'emit: ${event.type.name} x=${event.x?.toStringAsFixed(3)} y=${event.y?.toStringAsFixed(3)}');
    widget.onControl(event);
  }

  // --- 工具栏自动隐藏 ---

  void _showToolbar() {
    if (!_toolbarVisible) {
      setState(() => _toolbarVisible = true);
    }
    _resetToolbarTimer();
  }

  void _resetToolbarTimer() {
    _toolbarHideTimer?.cancel();
    _toolbarHideTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _toolbarVisible = false);
    });
  }

  // --- Listener: 原始指针事件检测 tap / longPress / longPressDrag ---

  void _onPointerDown(PointerDownEvent e) {
    _pointerDownPos = e.localPosition;
    _pointerDownTime = DateTime.now();
    _longPressFired = false;
    _isLongPressDragging = false;

    _longPressTimer?.cancel();
    _longPressTimer = Timer(const Duration(milliseconds: 500), () {
      if (_pointerDownPos != null) {
        _longPressFired = true;
        // 标记进入长按拖动状态（后续 move 事件发滚轮）
        _isLongPressDragging = true;
      }
    });
  }

  void _onPointerUp(PointerUpEvent e) {
    _longPressTimer?.cancel();

    if (_isLongPressDragging) {
      // 长按拖动结束，如果没有实际移动则发右键
      final downPos = _pointerDownPos;
      if (downPos != null && (e.localPosition - downPos).distance < 10) {
        _emit(_normalize(ControlEventType.tap, downPos, button: 1));
      }
      _isLongPressDragging = false;
      _longPressFired = false;
      _pointerDownPos = null;
      return;
    }

    if (_longPressFired) {
      _longPressFired = false;
      _pointerDownPos = null;
      return;
    }

    final downPos = _pointerDownPos;
    final downTime = _pointerDownTime;
    _pointerDownPos = null;

    if (downPos == null || downTime == null) return;

    final dist = (e.localPosition - downPos).distance;
    final elapsed = DateTime.now().difference(downTime).inMilliseconds;

    // 快速短距离 → tap（左键点击）
    if (dist < 10 && elapsed < 300) {
      _emit(_normalize(ControlEventType.tap, e.localPosition));
      _showToolbar();
    }
  }

  void _onPointerMove(PointerMoveEvent e) {
    final downPos = _pointerDownPos;
    if (downPos == null) return;

    final dist = (e.localPosition - downPos).distance;

    if (_isLongPressDragging) {
      // 长按后拖动 → 滚轮事件
      if (e.delta.dy.abs() > 0.5) {
        _emit(ControlEvent(
          type: ControlEventType.scroll,
          delta: e.delta.dy,
        ),);
      }
      return;
    }

    // 如果移动超过阈值，取消长按检测
    if (dist > 10) {
      _longPressTimer?.cancel();
      _pointerDownPos = null;
    }
  }

  // --- GestureDetector: 缩放平移 + 单指拖拽 ---

  void _onScaleStart(ScaleStartDetails d) {
    _isSingleFingerDrag = false;

    if (d.pointerCount >= 2) {
      _initialScale = _scale;
      _initialOffset = _offset;
      _initialFocalPoint = d.focalPoint;
    } else {
      _isSingleFingerDrag = true;
    }
  }

  void _onScaleUpdate(ScaleUpdateDetails d) {
    if (_isLongPressDragging) return; // 长按拖动由 Listener 处理

    if (d.pointerCount >= 2) {
      // 双指：本地缩放 + 平移
      final newScale = (_initialScale * d.scale).clamp(1.0, 4.0);
      final focalDelta = d.focalPoint - _initialFocalPoint;
      final newOffset = _initialOffset + focalDelta;

      setState(() {
        _scale = newScale;
        _offset = _clampOffset(newOffset, newScale);
      });
    } else if (_isSingleFingerDrag) {
      if (_mode == TouchMode.pointer) {
        // 指针模式：单指拖拽 → 远程鼠标移动
        _emit(_normalize(ControlEventType.mouseMove, d.localFocalPoint));
      } else if (_scale > 1.05) {
        // 触控模式 + 已放大：单指拖拽 → 平移画面
        final newOffset = _offset + d.focalPointDelta;
        setState(() {
          _offset = _clampOffset(newOffset, _scale);
        });
      } else {
        // 触控模式 + 未放大：单指拖拽 → 滚轮
        if (d.focalPointDelta.dy.abs() > 0.5) {
          _emit(ControlEvent(
            type: ControlEventType.scroll,
            delta: d.focalPointDelta.dy,
          ),);
        }
      }
    }
  }

  void _onScaleEnd(ScaleEndDetails d) {
    _isSingleFingerDrag = false;
  }

  /// 限制偏移范围
  Offset _clampOffset(Offset offset, double scale) {
    if (scale <= 1.0) return Offset.zero;
    final maxDx = _surfaceSize.width * (scale - 1) / 2;
    final maxDy = _surfaceSize.height * (scale - 1) / 2;
    return Offset(
      offset.dx.clamp(-maxDx, maxDx),
      offset.dy.clamp(-maxDy, maxDy),
    );
  }

  void _resetZoom() {
    setState(() {
      _scale = 1.0;
      _offset = Offset.zero;
    });
  }

  // --- 原生输入法文本回调 ---

  void _onNativeTextChanged(String value) {
    if (value.length > _lastInputText.length) {
      // 新增文字
      final delta = value.substring(_lastInputText.length);
      _emit(ControlEvent(type: ControlEventType.text, text: delta));
    } else if (value.length < _lastInputText.length) {
      // 退格
      final count = _lastInputText.length - value.length;
      for (var i = 0; i < count; i++) {
        _emit(ControlEvent.key(type: ControlEventType.keyDown, keyCode: 'Backspace'));
        _emit(ControlEvent.key(type: ControlEventType.keyUp, keyCode: 'Backspace'));
      }
    }
    _lastInputText = value;
  }

  @override
  void dispose() {
    _longPressTimer?.cancel();
    _toolbarHideTimer?.cancel();
    _nativeInputFocus.dispose();
    _nativeInputCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _surfaceSize = constraints.biggest;
        final cx = _surfaceSize.width / 2;
        final cy = _surfaceSize.height / 2;

        return Stack(
          children: [
            // 远端画面（缩放+平移），修复 alignment 问题
            Positioned.fill(
              child: ClipRect(
                child: Transform(
                  transform: Matrix4.identity()
                    ..translateByDouble(cx + _offset.dx, cy + _offset.dy, 0.0, 1.0)
                    ..scaleByDouble(_scale, _scale, 1.0, 1.0)
                    ..translateByDouble(-cx, -cy, 0.0, 1.0),
                  child: widget.remoteView,
                ),
              ),
            ),

            // 手势层：Listener 检测 tap + GestureDetector 检测 scale
            Positioned.fill(
              child: Listener(
                behavior: HitTestBehavior.translucent,
                onPointerDown: _onPointerDown,
                onPointerUp: _onPointerUp,
                onPointerMove: _onPointerMove,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onScaleStart: _onScaleStart,
                  onScaleUpdate: _onScaleUpdate,
                  onScaleEnd: _onScaleEnd,
                ),
              ),
            ),

            // 底部工具栏（自动隐藏，点击屏幕时显示 3s）
            if (_toolbarVisible)
              Align(
                alignment: Alignment.bottomCenter,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // 电脑键盘面板
                    if (_showPcKeyboard)
                      PcKeyboardPanel(onControl: _emit),

                    // 工具栏
                    _ControlToolbar(
                      mode: _mode,
                      scale: _scale,
                      showPcKeyboard: _showPcKeyboard,
                      onModeChanged: (m) {
                        setState(() => _mode = m);
                        _resetToolbarTimer();
                      },
                      onResetZoom: () {
                        _resetZoom();
                        _resetToolbarTimer();
                      },
                      onNativeKeyboard: () {
                        _nativeInputFocus.requestFocus();
                        _resetToolbarTimer();
                      },
                      onPcKeyboard: () {
                        setState(() => _showPcKeyboard = !_showPcKeyboard);
                        _resetToolbarTimer();
                      },
                    ),
                  ],
                ),
              ),

            // 隐藏 TextField 捕获原生输入法
            Positioned(
              left: -1000,
              top: -1000,
              child: SizedBox(
                width: 1,
                height: 1,
                child: TextField(
                  focusNode: _nativeInputFocus,
                  controller: _nativeInputCtrl,
                  onChanged: _onNativeTextChanged,
                  style: const TextStyle(color: Colors.transparent, fontSize: 1),
                  cursorColor: Colors.transparent,
                  decoration: const InputDecoration.collapsed(hintText: ''),
                ),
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
    required this.scale,
    required this.showPcKeyboard,
    required this.onModeChanged,
    required this.onResetZoom,
    required this.onNativeKeyboard,
    required this.onPcKeyboard,
  });

  final TouchMode mode;
  final double scale;
  final bool showPcKeyboard;
  final VoidCallback onResetZoom;
  final ValueChanged<TouchMode> onModeChanged;
  final VoidCallback onNativeKeyboard;
  final VoidCallback onPcKeyboard;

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
            // 手机键盘（原生输入法）
            IconButton(
              tooltip: '手机键盘',
              icon: const Icon(Icons.keyboard, color: Colors.white),
              onPressed: onNativeKeyboard,
            ),
            // 电脑键盘（软键盘面板）
            IconButton(
              tooltip: '电脑键盘',
              icon: Icon(
                Icons.keyboard_command_key,
                color: showPcKeyboard ? const Color(0xFF4B8AF5) : Colors.white,
              ),
              onPressed: onPcKeyboard,
            ),
            // 缩放复位（仅放大时显示）
            if (scale > 1.05)
              IconButton(
                tooltip: '复位',
                icon: const Icon(Icons.fit_screen, color: Colors.white),
                onPressed: onResetZoom,
              ),
          ],
        ),
      ),
    );
  }
}
