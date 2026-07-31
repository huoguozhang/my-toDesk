import 'package:flutter/material.dart';

/// 通用可点击容器：自动显示手指光标 + 点击回调。
///
/// 替代裸 GestureDetector，确保桌面端光标一致性。
/// 用法：
/// ```dart
/// Clickable(
///   onTap: () => doSomething(),
///   child: Text('点我'),
/// )
/// ```
class Clickable extends StatelessWidget {
  const Clickable({
    super.key,
    required this.onTap,
    required this.child,
    this.cursor = SystemMouseCursors.click,
    this.behavior = HitTestBehavior.opaque,
    this.onLongPress,
  });

  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Widget child;
  final MouseCursor cursor;
  final HitTestBehavior behavior;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: onTap != null ? cursor : SystemMouseCursors.basic,
      child: GestureDetector(
        behavior: behavior,
        onTap: onTap,
        onLongPress: onLongPress,
        child: child,
      ),
    );
  }
}
