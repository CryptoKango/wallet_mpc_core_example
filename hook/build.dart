import 'dart:io';
import 'package:code_assets/code_assets.dart';
import 'package:hooks/hooks.dart';

/// Bundle the prebuilt library for the current Flutter target.
Future<void> main(List<String> args) => build(args, (input, output) async {
  if (!input.config.buildCodeAssets) return;
  final config = input.config.code;
  final target = switch ((config.targetOS, config.targetArchitecture)) {
    (OS.macOS, Architecture.arm64) => 'aarch64-apple-darwin',
    (OS.macOS, Architecture.x64) => 'x86_64-apple-darwin',
    (OS.iOS, Architecture.arm64) =>
      config.iOS.targetSdk == IOSSdk.iPhoneOS
          ? 'aarch64-apple-ios'
          : 'aarch64-apple-ios-sim',
    (OS.iOS, Architecture.x64) => 'x86_64-apple-ios',
    (OS.android, Architecture.arm64) => 'aarch64-linux-android',
    (OS.android, Architecture.arm) => 'armv7-linux-androideabi',
    (OS.android, Architecture.x64) => 'x86_64-linux-android',
    _ => throw UnsupportedError(
      'Unsupported target: ${config.targetOS} / ${config.targetArchitecture}',
    ),
  };
  final ext = config.targetOS == OS.android ? 'so' : 'dylib';
  final library = input.packageRoot.resolve(
    'native/$target/libmpc_phone_demo.$ext',
  );
  if (!await File.fromUri(library).exists()) {
    throw StateError(
      '缺少预编译库 ${library.toFilePath()}。请复制 cndt-mpc-core 的 dist/mpc-phone-example/native/ 到本项目 native/。',
    );
  }
  output.dependencies.add(library);
  output.assets.code.add(
    CodeAsset(
      package: input.packageName,
      name: 'native_demo.dart',
      linkMode: DynamicLoadingBundled(),
      file: library,
    ),
  );
});
