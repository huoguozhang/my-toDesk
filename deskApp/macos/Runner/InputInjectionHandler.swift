import Cocoa
import FlutterMacOS
import CoreGraphics

/// macOS 端侧代码：键鼠注入
///
/// 使用 CGEvent API 向系统注入键鼠事件（需要辅助功能权限）。
/// Flutter Dart 侧通过 MethodChannel "com.myTodesk.deskApp/input" 调用。
enum InputInjectionHandler {

  /// MethodChannel 统一入口
  static func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "mouseMove":
      mouseMove(args: args, result: result)
    case "mouseClick":
      mouseClick(args: args, result: result)
    case "mouseScroll":
      mouseScroll(args: args, result: result)
    case "keyDown":
      keyEvent(args: args, keyDown: true, result: result)
    case "keyUp":
      keyEvent(args: args, keyDown: false, result: result)
    case "insertText":
      insertText(args: args, result: result)
    case "hasAccessibilityPermission":
      result(AXIsProcessTrusted())
    case "requestAccessibilityPermission":
      // 弹系统授权窗（macOS 只对未拒绝过的 app 弹窗，之后弹不出来）
      let options = [kAXTrustedCheckOptionPrompt.takeRetainedValue(): true] as CFDictionary
      AXIsProcessTrustedWithOptions(options)
      result(nil)
    case "openAccessibilitySettings":
      // 曾被拒绝后无法再弹窗，直接打开系统设置的辅助功能页
      if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
        NSWorkspace.shared.open(url)
      }
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // ── 鼠标移动 ─────────────────────────────────────────────────

  private static func mouseMove(args: [String: Any], result: FlutterResult) {
    guard let nx = args["x"] as? Double, let ny = args["y"] as? Double else {
      result(FlutterError(code: "INVALID_ARGS", message: nil, details: nil))
      return
    }
    let pt = denormalize(nx: nx, ny: ny)
    guard let event = CGEvent(mouseEventSource: nil, mouseType: .mouseMoved,
                               mouseCursorPosition: pt, mouseButton: .left) else {
      result(FlutterError(code: "EVENT_FAILED", message: nil, details: nil))
      return
    }
    event.post(tap: .cghidEventTap)
    result(nil)
  }

  // ── 鼠标点击 ─────────────────────────────────────────────────

  private static func mouseClick(args: [String: Any], result: FlutterResult) {
    guard let nx = args["x"] as? Double,
          let ny = args["y"] as? Double,
          let btn = args["button"] as? Int else {
      result(FlutterError(code: "INVALID_ARGS", message: nil, details: nil))
      return
    }
    let pt = denormalize(nx: nx, ny: ny)
    let (downType, upType, cgBtn): (CGEventType, CGEventType, CGMouseButton)
    switch btn {
    case 1:  (downType, upType, cgBtn) = (.rightMouseDown, .rightMouseUp, .right)
    case 2:  (downType, upType, cgBtn) = (.otherMouseDown, .otherMouseUp, .center)
    default: (downType, upType, cgBtn) = (.leftMouseDown, .leftMouseUp, .left)
    }
    postMouseButton(type: downType, pt: pt, btn: cgBtn)
    postMouseButton(type: upType, pt: pt, btn: cgBtn)
    result(nil)
  }

  private static func postMouseButton(type: CGEventType, pt: CGPoint, btn: CGMouseButton) {
    CGEvent(mouseEventSource: nil, mouseType: type,
            mouseCursorPosition: pt, mouseButton: btn)?.post(tap: .cghidEventTap)
  }

  // ── 鼠标滚轮 ─────────────────────────────────────────────────

  private static func mouseScroll(args: [String: Any], result: FlutterResult) {
    guard let dy = args["dy"] as? Double else {
      result(FlutterError(code: "INVALID_ARGS", message: nil, details: nil))
      return
    }
    // scrollWheelCount=2 表示同时有水平和垂直轴
    let dx = args["dx"] as? Double ?? 0
    guard let event = CGEvent(scrollWheelEvent2Source: nil, units: .pixel,
                               wheelCount: 2,
                               wheel1: Int32(dy), wheel2: Int32(dx), wheel3: 0) else {
      result(FlutterError(code: "EVENT_FAILED", message: nil, details: nil))
      return
    }
    event.post(tap: .cghidEventTap)
    result(nil)
  }

  // ── 键盘事件 ─────────────────────────────────────────────────

  private static func keyEvent(args: [String: Any], keyDown: Bool, result: FlutterResult) {
    guard let keyCode = args["keyCode"] as? String,
          let cgKeyCode = webKeyToCG(keyCode) else {
      result(FlutterError(code: "INVALID_KEY", message: "unknown keyCode: \(args["keyCode"] ?? "")", details: nil))
      return
    }
    guard let event = CGEvent(keyboardEventSource: nil, virtualKey: cgKeyCode, keyDown: keyDown) else {
      result(FlutterError(code: "EVENT_FAILED", message: nil, details: nil))
      return
    }
    // 修饰键 flags
    var flags = CGEventFlags()
    if args["shift"] as? Bool == true { flags.insert(.maskShift) }
    if args["ctrl"] as? Bool == true  { flags.insert(.maskControl) }
    if args["alt"] as? Bool == true   { flags.insert(.maskAlternate) }
    if args["meta"] as? Bool == true  { flags.insert(.maskCommand) }
    event.flags = flags
    event.post(tap: .cghidEventTap)
    result(nil)
  }

  // ── 文本注入 ─────────────────────────────────────────────────

  /// 将文本逐字符注入到当前焦点（适用于中文/软键盘输入）
  ///
  /// 使用 CGEvent 的 keyboardSetUnicodeString 将字符直接注入，
  /// 不需要 keyCode 映射，支持任意 Unicode 字符（中文、emoji 等）。
  private static func insertText(args: [String: Any], result: FlutterResult) {
    guard let text = args["text"] as? String, !text.isEmpty else {
      result(FlutterError(code: "INVALID_ARGS", message: "text is empty", details: nil))
      return
    }

    for char in text {
      let utf16 = Array(String(char).utf16)
      guard let downEvent = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: true),
            let upEvent = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: false) else {
        continue
      }
      downEvent.keyboardSetUnicodeString(stringLength: utf16.count, unicodeString: utf16)
      upEvent.keyboardSetUnicodeString(stringLength: utf16.count, unicodeString: utf16)
      downEvent.post(tap: .cghidEventTap)
      upEvent.post(tap: .cghidEventTap)
    }
    result(nil)
  }

  // ── 工具方法 ─────────────────────────────────────────────────

  /// 归一化坐标 (0.0~1.0) → 屏幕像素坐标
  private static func denormalize(nx: Double, ny: Double) -> CGPoint {
    let screen = NSScreen.main ?? NSScreen.screens[0]
    let frame = screen.frame
    return CGPoint(x: frame.width * nx, y: frame.height * ny)
  }

  /// Web KeyboardEvent.code → macOS CGKeyCode
  /// 只映射常用键，未识别返回 nil（调用方处理错误）
  private static func webKeyToCG(_ code: String) -> CGKeyCode? {
    let map: [String: UInt16] = [
      // 字母
      "KeyA": 0,  "KeyB": 11, "KeyC": 8,  "KeyD": 2,  "KeyE": 14,
      "KeyF": 3,  "KeyG": 5,  "KeyH": 4,  "KeyI": 34, "KeyJ": 38,
      "KeyK": 40, "KeyL": 37, "KeyM": 46, "KeyN": 45, "KeyO": 31,
      "KeyP": 35, "KeyQ": 12, "KeyR": 15, "KeyS": 1,  "KeyT": 17,
      "KeyU": 32, "KeyV": 9,  "KeyW": 13, "KeyX": 7,  "KeyY": 16,
      "KeyZ": 6,
      // 数字行
      "Digit1": 18, "Digit2": 19, "Digit3": 20, "Digit4": 21, "Digit5": 23,
      "Digit6": 22, "Digit7": 26, "Digit8": 28, "Digit9": 25, "Digit0": 29,
      // 功能键
      "F1": 122, "F2": 120, "F3": 99,  "F4": 118, "F5": 96,
      "F6": 97,  "F7": 98,  "F8": 100, "F9": 101, "F10": 109,
      "F11": 103, "F12": 111,
      // 控制键
      "Enter": 36, "Escape": 53, "Backspace": 51, "Tab": 48,
      "Space": 49, "Delete": 117,
      "ArrowLeft": 123, "ArrowRight": 124, "ArrowUp": 126, "ArrowDown": 125,
      "Home": 115, "End": 119, "PageUp": 116, "PageDown": 121,
      // 修饰键
      "ShiftLeft": 56, "ShiftRight": 60,
      "ControlLeft": 59, "ControlRight": 62,
      "AltLeft": 58, "AltRight": 61,
      "MetaLeft": 55, "MetaRight": 54,
      // 标点
      "Minus": 27, "Equal": 24, "BracketLeft": 33, "BracketRight": 30,
      "Backslash": 42, "Semicolon": 41, "Quote": 39, "Comma": 43,
      "Period": 47, "Slash": 44, "Backquote": 50,
    ]
    return map[code].map { CGKeyCode($0) }
  }
}
