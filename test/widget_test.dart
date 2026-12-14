import 'dart:ffi';
import 'package:ffi/ffi.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpc_phone_example/generated/mpc_phone_demo_bindings.dart'
    as native;
import 'package:mpc_phone_example/main.dart';
import 'package:mpc_phone_example/native_demo.dart';

void main() {
  test('预编译库的两个生成入口都在执行 DKG 前拒绝过小的输出缓冲区', () {
    using((arena) {
      final path = '.'.toNativeUtf8(allocator: arena).cast<Char>();
      final out = arena<Uint8>(1);
      expect(native.cndtDemoCreate(0, path, out, 1), -1);
      expect(native.cndtUsbPhone(0, 0, path, out, 1), -1);
    });
  });
  testWidgets('一次创建输出六个地址，每个地址独立核对', (tester) async {
    var calls = 0;
    await tester.pumpWidget(
      DemoApp(
        create: () async {
          calls++;
          return {
            for (final p in ChainProfile.values)
              p: DemoResult('address-${p.name}', 'address-${p.name}', 'public'),
          };
        },
      ),
    );
    await tester.tap(find.text('本机模拟'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('开始双端 DKG'));
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(find.text('DKG 钱包地址'), findsOneWidget);
    for (final profile in ChainProfile.values) {
      final card = find.byKey(ValueKey(profile));
      await tester.scrollUntilVisible(card, 180);
      final text = find
          .descendant(of: card, matching: find.text('address-${profile.name}'))
          .first;
      expect(text, findsOneWidget);
      expect(
        find.descendant(of: card, matching: find.text('复制测试地址')),
        findsNothing,
      );
      if (profile == ChainProfile.evm) {
        final confirm = find.descendant(
          of: card,
          matching: find.text('已核对该地址'),
        );
        await tester.ensureVisible(confirm);
        await tester.tap(confirm);
        await tester.pumpAndSettle();
        expect(
          find.descendant(of: card, matching: find.text('复制测试地址')),
          findsOneWidget,
        );
      }
    }
    final back = find.text('返回创建页');
    await tester.scrollUntilVisible(back, 180);
    await tester.tap(back);
    await tester.pumpAndSettle();
    expect(find.text('开始双端 DKG'), findsOneWidget);
  });

  test('一次真实原生调用返回六个已激活组', () async {
    final rows = await runDemoAll();
    expect(rows.keys, orderedEquals(ChainProfile.values));
    expect(rows.values.map((r) => r.publicKey).toSet().length, 6);
    for (final row in rows.values) {
      expect(row.phone, isNotEmpty);
      expect(row.hardware, row.phone);
      expect(row.publicKey.length, anyOf(64, 66));
    }
  }, timeout: const Timeout(Duration(minutes: 4)));
}
