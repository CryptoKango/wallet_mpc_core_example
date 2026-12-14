import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'generated/mpc_phone_demo_bindings.dart' as native;
import 'native_demo.dart';

enum DemoOperation {
  status(1, '查询状态'),
  share(2, '校验本地分片'),
  pair(3, '联合校验分片'),
  backup(4, '备份并读回'),
  checkBackup(5, '校验备份'),
  sign(6, '签名测试消息'),
  verify(7, '验证上次签名'),
  reconcile(8, '签名对账'),
  replaceA(9, 'R1 恢复硬件 A'),
  replaceB(10, 'R1 恢复手机 B'),
  logs(11, '读取 SDK 日志');

  const DemoOperation(this.code, this.label);
  final int code;
  final String label;
  bool get recovery => this == replaceA || this == replaceB;
}

const _capacity = 8192;
Map<String, dynamic> _read(Pointer<Uint8> out, int n) {
  if (n <= 0 || n > _capacity) throw StateError('FFI 输出缓冲区无效');
  return jsonDecode(utf8.decode(out.asTypedList(n))) as Map<String, dynamic>;
}

class DemoSession {
  DemoSession._(this._id, this.rows);
  final int _id;
  final Map<ChainProfile, DemoResult> rows;
  bool closed = false;
  bool _inFlight = false;
  bool _closing = false;

  static Future<DemoSession> open(int? code) => Isolate.run(
    () => using((arena) {
      final out = arena<Uint8>(_capacity);
      final root = Directory.systemTemp.path
          .toNativeUtf8(allocator: arena)
          .cast<Char>();
      final data = _read(
        out,
        native.cndtDemoOpen(
          code == null ? 0 : 1,
          code ?? 0,
          root,
          out,
          _capacity,
        ),
      );
      if (data.containsKey('error')) throw StateError(data['error'].toString());
      final id = data['handle'] as int;
      try {
        final rows = <ChainProfile, DemoResult>{};
        final items = data['rows'] as List;
        if (items.length != ChainProfile.values.length) {
          throw StateError('地址列表不完整');
        }
        for (final profile in ChainProfile.values) {
          final row = items[profile.index] as Map;
          final address = row['address'] as String;
          if (row['profile'] != profile.id ||
              row['epoch'] != 1 ||
              address.isEmpty ||
              (code == null && address != row['hardware'])) {
            throw StateError('创建描述符不一致');
          }
          rows[profile] = DemoResult(
            address,
            row['hardware'] as String?,
            row['publicKey'] as String,
          );
        }
        return DemoSession._(id, rows);
      } catch (_) {
        native.cndtDemoClose(id);
        rethrow;
      }
    }),
  );

  Future<Map<String, dynamic>> run(
    ChainProfile profile,
    DemoOperation operation,
  ) async {
    if (closed || _closing || _inFlight) throw StateError('会话已关闭或正在执行操作');
    _inFlight = true;
    final id = _id;
    try {
      final data = await Isolate.run(
        () => using((arena) {
          final out = arena<Uint8>(_capacity);
          return _read(
            out,
            native.cndtDemoOperation(
              id,
              profile.id,
              operation.code,
              out,
              _capacity,
            ),
          );
        }),
      );
      if (data.containsKey('error')) {
        closed = data['closed'] == true;
        throw StateError(data['error'].toString());
      }
      if (data['stage'] != 'Active' ||
          data['profile'] != profile.id ||
          data['publicKey'] != rows[profile]!.publicKey ||
          data['address'] != rows[profile]!.phone) {
        _closing = true;
        throw StateError('操作结果与本轮钱包不匹配');
      }
      return data;
    } finally {
      _inFlight = false;
      if (_closing) close();
    }
  }

  Future<Uint8List> phonePackage(ChainProfile profile, int epoch) async {
    if (closed || _closing || _inFlight) throw StateError('会话已关闭或正在执行操作');
    _inFlight = true;
    final id = _id;
    try {
      return await Isolate.run(() => _readPhonePackage(id, profile.id, epoch));
    } finally {
      _inFlight = false;
      if (_closing) close();
    }
  }

  void close() {
    _closing = true;
    if (closed || _inFlight) return;
    native.cndtDemoClose(_id);
    closed = true;
  }
}

Uint8List _readPhonePackage(int id, int profile, int epoch) {
  final size = native.cndtDemoPhonePackage(id, profile, epoch, nullptr, 0);
  if (size == -2) throw StateError('本联调库未开启分片明文验收');
  if (size <= 0 || size > 512 * 1024) throw StateError('当前会话或分片代次无效');
  final out = calloc<Uint8>(size);
  final view = out.asTypedList(size);
  try {
    if (native.cndtDemoPhonePackage(id, profile, epoch, out, size) != size) {
      throw StateError('读取当前分片失败');
    }
    return Uint8List.fromList(view);
  } finally {
    view.fillRange(0, size, 0);
    calloc.free(out);
  }
}
