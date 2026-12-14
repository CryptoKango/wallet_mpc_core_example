import 'package:flutter_test/flutter_test.dart';
import 'package:mpc_phone_example/demo_session.dart';
import 'package:mpc_phone_example/native_demo.dart';

void main() {
  test('签名、对账及 R1 操作使用同一组，关闭后句柄失效', () async {
    final session = await DemoSession.open(null);
    const p = ChainProfile.sol;
    try {
      await expectLater(session.run(p, DemoOperation.verify), throwsStateError);
      expect(session.closed, isFalse);
      final before = await session.run(p, DemoOperation.sign);
      final receipt = await session.run(p, DemoOperation.reconcile);
      expect(receipt['signature'], before['signature']);
      final recovered = await session.run(p, DemoOperation.replaceB);
      expect(recovered['epoch'], 2);
      expect(recovered['address'], before['address']);
      await expectLater(session.run(p, DemoOperation.verify), throwsStateError);
      final after = await session.run(p, DemoOperation.sign);
      expect(after['verified'], true);
      expect(after['requestId'], 2);
    } finally {
      session.close();
    }
    await expectLater(session.run(p, DemoOperation.status), throwsStateError);
  }, timeout: const Timeout(Duration(minutes: 2)));
}
