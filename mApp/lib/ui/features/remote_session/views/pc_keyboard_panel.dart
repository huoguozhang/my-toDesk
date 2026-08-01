import 'package:flutter/material.dart';

import '../../../../platform/models/platform_models.dart';

/// 电脑软键盘面板：底部滑出，提供功能键 / 修饰键 / 组合键。
class PcKeyboardPanel extends StatefulWidget {
  const PcKeyboardPanel({super.key, required this.onControl});

  final void Function(ControlEvent event) onControl;

  @override
  State<PcKeyboardPanel> createState() => _PcKeyboardPanelState();
}

class _PcKeyboardPanelState extends State<PcKeyboardPanel> {
  bool _ctrl = false;
  bool _alt = false;
  bool _shift = false;
  bool _meta = false;

  void _sendKey(String keyCode) {
    widget.onControl(ControlEvent.key(
      type: ControlEventType.keyDown,
      keyCode: keyCode,
      ctrl: _ctrl,
      alt: _alt,
      shift: _shift,
      meta: _meta,
    ));
    widget.onControl(ControlEvent.key(
      type: ControlEventType.keyUp,
      keyCode: keyCode,
      ctrl: _ctrl,
      alt: _alt,
      shift: _shift,
      meta: _meta,
    ));
    // 普通键按下后自动释放修饰键
    if (_ctrl || _alt || _shift || _meta) {
      setState(() {
        _ctrl = false;
        _alt = false;
        _shift = false;
        _meta = false;
      });
    }
  }

  /// 修饰键 toggle
  void _toggleModifier(_Modifier mod) {
    setState(() {
      switch (mod) {
        case _Modifier.ctrl:
          _ctrl = !_ctrl;
          break;
        case _Modifier.alt:
          _alt = !_alt;
          break;
        case _Modifier.shift:
          _shift = !_shift;
          break;
        case _Modifier.meta:
          _meta = !_meta;
          break;
      }
    });
  }

  /// 组合键快捷按钮
  void _sendCombo(String keyCode, {bool ctrl = false, bool shift = false, bool alt = false, bool meta = false}) {
    widget.onControl(ControlEvent.key(
      type: ControlEventType.keyDown,
      keyCode: keyCode,
      ctrl: ctrl,
      alt: alt,
      shift: shift,
      meta: meta,
    ));
    widget.onControl(ControlEvent.key(
      type: ControlEventType.keyUp,
      keyCode: keyCode,
      ctrl: ctrl,
      alt: alt,
      shift: shift,
      meta: meta,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: const BoxDecoration(
        color: Color(0xF0222222),
        borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 行1：导航键
            _buildRow([
              _key('Esc', 'Escape'),
              _key('Tab', 'Tab'),
              _key('↑', 'ArrowUp'),
              _key('↓', 'ArrowDown'),
              _key('←', 'ArrowLeft'),
              _key('→', 'ArrowRight'),
              _key('Home', 'Home'),
              _key('End', 'End'),
              _key('PgU', 'PageUp'),
              _key('PgD', 'PageDown'),
            ]),
            const SizedBox(height: 6),
            // 行2：修饰键
            _buildRow([
              _modKey('Ctrl', _Modifier.ctrl, _ctrl),
              _modKey('Alt', _Modifier.alt, _alt),
              _modKey('Shift', _Modifier.shift, _shift),
              _modKey('Cmd', _Modifier.meta, _meta),
              _key('Del', 'Delete'),
              _key('⌫', 'Backspace'),
              _key('Enter', 'Enter'),
              _key('Space', 'Space'),
            ]),
            const SizedBox(height: 6),
            // 行3：F1-F6
            _buildRow([
              _key('F1', 'F1'),
              _key('F2', 'F2'),
              _key('F3', 'F3'),
              _key('F4', 'F4'),
              _key('F5', 'F5'),
              _key('F6', 'F6'),
              _key('F7', 'F7'),
              _key('F8', 'F8'),
              _key('F9', 'F9'),
            ]),
            const SizedBox(height: 6),
            // 行4：F7-F12 + 组合键
            _buildRow([
              _key('F10', 'F10'),
              _key('F11', 'F11'),
              _key('F12', 'F12'),
              _comboKey('C+C', 'c', ctrl: true),
              _comboKey('C+V', 'v', ctrl: true),
              _comboKey('C+Z', 'z', ctrl: true),
              _comboKey('C+A', 'a', ctrl: true),
              _comboKey('C+S', 's', ctrl: true),
            ]),
          ],
        ),
      ),
    );
  }

  Widget _buildRow(List<Widget> children) {
    return Row(
      children: children.map((w) => Expanded(child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: w,
      ))).toList(),
    );
  }

  Widget _key(String label, String keyCode) {
    return _KeyButton(
      label: label,
      onTap: () => _sendKey(keyCode),
    );
  }

  Widget _modKey(String label, _Modifier mod, bool active) {
    return _KeyButton(
      label: label,
      active: active,
      onTap: () => _toggleModifier(mod),
    );
  }

  Widget _comboKey(String label, String keyCode, {bool ctrl = false, bool shift = false, bool alt = false, bool meta = false}) {
    return _KeyButton(
      label: label,
      onTap: () => _sendCombo(keyCode, ctrl: ctrl, shift: shift, alt: alt, meta: meta),
    );
  }
}

enum _Modifier { ctrl, alt, shift, meta }

class _KeyButton extends StatelessWidget {
  const _KeyButton({required this.label, required this.onTap, this.active = false});

  final String label;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? const Color(0xFF4B8AF5) : const Color(0xFF3A3A3A),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label,
          style: const TextStyle(color: Colors.white, fontSize: 11),
          maxLines: 1,
          overflow: TextOverflow.clip,
        ),
      ),
    );
  }
}
