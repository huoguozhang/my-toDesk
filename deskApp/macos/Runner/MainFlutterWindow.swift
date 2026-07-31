import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {

  override func awakeFromNib() {
    // 启动时主动调用一次，让 macOS 将 app 注册进辅助功能列表
    // prompt: false = 仅注册，不弹窗（弹窗由 Dart 侧按需触发）
    let _ = AXIsProcessTrustedWithOptions(
      [kAXTrustedCheckOptionPrompt.takeRetainedValue(): false] as CFDictionary
    )

    // 1. 创建并启动 Flutter engine
    let flutterEngine = FlutterEngine(name: "main", project: nil)
    flutterEngine.run(withEntrypoint: nil)

    // 2. 注册插件（必须在 engine.run() 之后）
    RegisterGeneratedPlugins(registry: flutterEngine)

    // 3. 注册 MethodChannel（engine 已启动，binaryMessenger 已就绪）
    let channel = FlutterMethodChannel(
      name: "com.myTodesk.deskApp/input",
      binaryMessenger: flutterEngine.binaryMessenger
    )
    channel.setMethodCallHandler(InputInjectionHandler.handle)

    // 4. 用 engine 创建 FlutterViewController
    let flutterViewController = FlutterViewController(engine: flutterEngine, nibName: nil, bundle: nil)
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    super.awakeFromNib()
  }
}
