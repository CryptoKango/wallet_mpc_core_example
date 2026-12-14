import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'demo_session.dart';
import 'native_demo.dart';

/// On-device view of the current B package from a temporary inspection build.
class PhonePackagePage extends StatefulWidget {
  const PhonePackagePage({
    super.key,
    required this.session,
    required this.profile,
    required this.epoch,
  });
  final DemoSession session;
  final ChainProfile profile;
  final int epoch;

  @override
  State<PhonePackagePage> createState() => _PhonePackagePageState();
}

class _PhonePackagePageState extends State<PhonePackagePage> {
  Uint8List? bytes;
  String? error;
  bool hidden = false;
  late final AppLifecycleListener lifecycle;

  @override
  void initState() {
    super.initState();
    lifecycle = AppLifecycleListener(onInactive: hide);
    load();
  }

  Future<void> load() async {
    try {
      final data = await widget.session.phonePackage(
        widget.profile,
        widget.epoch,
      );
      if (!mounted || hidden) {
        data.fillRange(0, data.length, 0);
        return;
      }
      setState(() => bytes = data);
    } catch (e) {
      if (mounted && !hidden) setState(() => error = e.toString());
    }
  }

  void clear() {
    final data = bytes;
    if (data != null) data.fillRange(0, data.length, 0);
    bytes = null;
  }

  void hide() {
    if (mounted) {
      setState(() {
        hidden = true;
        clear();
      });
    }
  }

  @override
  void dispose() {
    lifecycle.dispose();
    clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final data = bytes;
    return Scaffold(
      appBar: AppBar(title: const Text('手机 B 恢复分片明文')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${widget.profile.label} · epoch ${widget.epoch}'),
              if (hidden)
                const Text('明文已隐藏。返回分片信息页可重新查看。')
              else if (error != null)
                Text(error!)
              else if (data == null)
                const LinearProgressIndicator()
              else ...[
                Text('完整原生协议包 · ${data.length} 字节 · 十六进制'),
                const Divider(),
                Expanded(
                  child: Scrollbar(
                    child: ListView.builder(
                      itemCount: (data.length + 15) ~/ 16,
                      itemBuilder: (_, index) {
                        final offset = index * 16;
                        final end = (offset + 16).clamp(0, data.length);
                        final hex = [
                          for (var i = offset; i < end; i++)
                            data[i].toRadixString(16).padLeft(2, '0'),
                        ].join();
                        return ExcludeSemantics(
                          child: Text(
                            hex,
                            style: const TextStyle(fontFamily: 'monospace'),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
