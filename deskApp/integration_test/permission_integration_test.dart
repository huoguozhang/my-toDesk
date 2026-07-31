import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.myTodesk.deskApp/input');

  testWidgets('MethodChannel 已注册：hasAccessibilityPermission 可调用且返回 bool',
      (tester) async {
    // integration test 框架自动启动 app，无需手动调用 main()
    await tester.pumpAndSettle();

    Object? error;
    Object? result;
    try {
      result = await channel.invokeMethod<bool>('hasAccessibilityPermission');
    } on MissingPluginException catch (e) {
      error = e;
    }

    expect(error, isNull,
        reason: 'MethodChannel 未注册，Swift 侧注册时机有问题');
    expect(result, isA<bool>(),
        reason: 'hasAccessibilityPermission 应返回 bool，实际返回: $result');
  });
}
