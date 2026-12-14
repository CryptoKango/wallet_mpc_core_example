import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'package:ffi/ffi.dart';

import 'generated/mpc_phone_demo_bindings.dart' as native;

enum ChainProfile {
  evm(1, 'EVM', 'EVM · ECDSA'),
  tron(2, 'TRON', 'TRON · ECDSA'),
  segwit(3, 'BTC SegWit', 'Bitcoin regtest · P2WPKH'),
  taproot(4, 'BTC Taproot', 'Bitcoin regtest · P2TR'),
  sol(5, 'Solana', 'Solana · Ed25519'),
  sui(6, 'Sui', 'Sui · Ed25519');

  const ChainProfile(this.id, this.label, this.network);
  final int id;
  final String label, network;
}

class DemoResult {
  const DemoResult(this.phone, this.hardware, this.publicKey);
  final String phone, publicKey;
  final String? hardware;
}

/// Only public descriptors and addresses cross into Dart. Temporary sample
/// credentials and ciphertexts live for this invocation alone.
Future<DemoResult> runDemo(ChainProfile profile) async =>
    (await _run(profile, null))[profile]!;

Future<DemoResult> runUsbPhone(ChainProfile profile, int code) async =>
    (await _run(profile, code))[profile]!;

Future<Map<ChainProfile, DemoResult>> runDemoAll() => _run(null, null);
Future<Map<ChainProfile, DemoResult>> runUsbPhoneAll(int code) =>
    _run(null, code);

Future<Map<ChainProfile, DemoResult>> _run(ChainProfile? single, int? code) =>
    Isolate.run(() {
      final dir = Directory.systemTemp.createTempSync('cndt-mpc-demo-');
      try {
        return using((arena) {
          const capacity = 4096;
          final out = arena<Uint8>(capacity);
          final path = dir.path.toNativeUtf8(allocator: arena).cast<Char>();
          final selection = single?.id ?? 0;
          final n = code == null
              ? native.cndtDemoCreate(selection, path, out, capacity)
              : native.cndtUsbPhone(selection, code, path, out, capacity);
          if (n <= 0 || n > capacity) throw StateError('原生接口返回无效长度');
          final raw = jsonDecode(utf8.decode(out.asTypedList(n)));
          if (raw is Map && raw.containsKey('error')) {
            throw StateError(raw['error'].toString());
          }
          final rows = single == null ? raw as List : [raw];
          final profiles = single == null ? ChainProfile.values : [single];
          if (rows.length != profiles.length) throw StateError('地址列表不完整');
          final results = <ChainProfile, DemoResult>{};
          for (var i = 0; i < profiles.length; i++) {
            final profile = profiles[i];
            final row = rows[i] as Map;
            final address = row[code == null ? 'phone' : 'address'];
            if (row['epoch'] != 1 ||
                row['profile'] != profile.id ||
                address is! String ||
                address.isEmpty ||
                (code == null && address != row['hardware'])) {
              throw StateError('${profile.label} 公开结果校验失败');
            }
            results[profile] = DemoResult(
              address,
              code == null ? row['hardware'] as String : null,
              row['publicKey'] as String,
            );
          }
          return results;
        });
      } finally {
        dir.deleteSync(recursive: true);
      }
    });
