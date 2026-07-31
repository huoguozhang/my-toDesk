/// 辅助功能权限状态
enum AccessibilityPermissionStatus {
  /// 未曾申请，可以弹窗
  unknown,

  /// 已弹窗等待用户决定（或已拒绝），再次调用无法弹窗
  /// 需要引导用户去系统设置手动开启
  requiresManual,

  /// 已授权
  granted,
}

/// 输入注入服务接口（路由代码）
///
/// 各平台在各自目录实现，方法名统一：
///   macos/macos_input_injection.dart → MacosInputInjection
///   windows/windows_input_injection.dart → WindowsInputInjection
abstract class InputInjectionService {
  /// 注入鼠标移动事件
  /// [x], [y] 为归一化坐标（0.0~1.0），相对于屏幕宽高
  Future<void> injectMouseMove(double x, double y);

  /// 注入鼠标点击事件
  /// [button]: 0=左键, 1=右键, 2=中键
  Future<void> injectMouseClick(double x, double y, int button);

  /// 注入鼠标滚轮事件
  /// [deltaX], [deltaY] 为滚动量
  Future<void> injectMouseScroll(double deltaX, double deltaY);

  /// 注入键盘按下事件
  /// [keyCode] 为平台无关的键码（与 web KeyboardEvent.code 对齐）
  Future<void> injectKeyDown(String keyCode, {bool shift = false, bool ctrl = false, bool alt = false, bool meta = false});

  /// 注入键盘抬起事件
  Future<void> injectKeyUp(String keyCode, {bool shift = false, bool ctrl = false, bool alt = false, bool meta = false});

  /// 注入文本（直接将字符串输入到当前焦点位置）
  /// 适用于 iOS 软键盘文字输入，不经过 keyDown/keyUp
  Future<void> injectText(String text);

  /// 查询当前权限状态（结合系统查询 + 本地记录）
  Future<AccessibilityPermissionStatus> checkPermission();

  /// 申请辅助功能权限
  ///
  /// - [unknown] 状态：弹系统授权窗，并记录"已弹过"
  /// - [requiresManual] 状态：打开系统设置的辅助功能页
  /// - [granted] 状态：无操作
  Future<void> requestPermission();
}
