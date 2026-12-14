import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mpc_phone_example/native_demo.dart';
import 'package:mpc_phone_example/demo_session.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Android/iOS USB: five chains sign, validate and recover on the same groups',
    (tester) async {
      const pin = String.fromEnvironment('USB_PAIR');
      expect(pin, matches(RegExp(r'^[0-9]{8}$')));
      final session = await DemoSession.open(int.parse(pin));
      try {
        expect(session.rows.keys, orderedEquals(ChainProfile.values));
        for (final p in ChainProfile.values) {
          final auth = session.rows[p]!;
          expect(auth.hardware, isNull);
          for (final op in [
            DemoOperation.status,
            DemoOperation.share,
            DemoOperation.pair,
            DemoOperation.backup,
            DemoOperation.checkBackup,
            DemoOperation.sign,
            DemoOperation.verify,
            DemoOperation.reconcile,
            DemoOperation.replaceA,
            DemoOperation.sign,
            DemoOperation.replaceB,
            DemoOperation.sign,
            DemoOperation.verify,
            DemoOperation.logs,
          ]) {
            final row = await session.run(p, op);
            expect(row['address'], auth.phone);
            expect(row['publicKey'], auth.publicKey);
            if (op == DemoOperation.replaceA) expect(row['epoch'], 2);
            if (op == DemoOperation.replaceB) expect(row['epoch'], 3);
            if (op == DemoOperation.sign ||
                op == DemoOperation.verify ||
                op == DemoOperation.reconcile) {
              expect(row['verified'], true);
            }
          }
          // ignore: avoid_print
          print('LIFECYCLE_OK profile=${p.name} epoch=3');
        }
      } finally {
        session.close();
      }
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
