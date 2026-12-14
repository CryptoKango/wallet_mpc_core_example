import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'address_card.dart';
import 'demo_session.dart';
import 'operations_page.dart';
import 'native_demo.dart';

void main() => runApp(const DemoApp());

class DemoApp extends StatelessWidget {
  const DemoApp({super.key, this.create});
  final Future<Map<ChainProfile, DemoResult>> Function()? create;
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'MPC 钱包实验室',
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff116758)),
    ),
    home: WalletPage(create: create),
  );
}

class WalletPage extends StatefulWidget {
  const WalletPage({super.key, required this.create});
  final Future<Map<ChainProfile, DemoResult>> Function()? create;
  @override
  State<WalletPage> createState() => _WalletPageState();
}

class _WalletPageState extends State<WalletPage> {
  bool running = false, usb = true;
  final pairing = TextEditingController();

  @override
  void dispose() {
    session?.close();
    pairing.dispose();
    super.dispose();
  }

  DemoSession? session;
  Map<ChainProfile, DemoResult>? result;
  String? error;
  Future<void> start() async {
    if (usb && !RegExp(r'^[0-9]{8}$').hasMatch(pairing.text)) {
      setState(() => error = '请输入电脑终端显示的 8 位配对码');
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      running = true;

      result = null;
      error = null;
    });
    try {
      final Map<ChainProfile, DemoResult> value;
      final create = widget.create;
      if (!usb && create != null) {
        value = await create();
      } else {
        final opened = await DemoSession.open(
          usb ? int.parse(pairing.text) : null,
        );
        if (!mounted) {
          opened.close();
          return;
        }
        session = opened;
        value = opened.rows;
      }
      if (kDebugMode) {
        for (final row in value.entries) {
          debugPrint(
            'DKG_ADDRESS profile=${row.key.name} role=B address=${row.value.phone}',
          );
        }
      }
      if (mounted) setState(() => result = value);
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => running = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final data = result;
    return Scaffold(
      appBar: AppBar(title: const Text('MPC 钱包实验室')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 630),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (data == null) ...[
                  Text(
                    '创建双端测试钱包',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: true, label: Text('USB 真机联调')),
                      ButtonSegment(value: false, label: Text('本机模拟')),
                    ],
                    selected: {usb},
                    onSelectionChanged: running
                        ? null
                        : (m) => setState(() {
                            usb = m.single;
                            result = null;
                            error = null;
                          }),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    usb
                        ? '电脑运行硬件 A，本机仅运行手机 B。请勿向临时测试地址转账。'
                        : '两个端点均在本机模拟。请勿向临时测试地址转账。',
                  ),
                  if (usb)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: TextField(
                        controller: pairing,
                        enabled: !running,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(8),
                        ],
                        decoration: const InputDecoration(
                          labelText: '电脑配对码（8 位）',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                  const SizedBox(height: 24),
                  const Text(
                    '一次创建 EVM、TRON、BTC、Solana 和 Sui 的地址。BTC 包含 SegWit 和 Taproot。',
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: running ? null : start,
                    icon: const Icon(Icons.key),
                    label: Text(running ? '正在创建并激活…' : '开始双端 DKG'),
                  ),
                  if (running) ...[
                    const SizedBox(height: 12),
                    const LinearProgressIndicator(),
                  ],
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Text(
                        error!,
                        style: TextStyle(color: colors.error),
                      ),
                    ),
                ] else ...[
                  Text(
                    'DKG 钱包地址',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 8),
                  const Text('5 条链 · 6 个临时测试地址，请勿转入资产。'),
                  if (usb) const Text('请按链核对电脑终端的 A 地址。'),
                  for (final entry in data.entries)
                    AddressCard(
                      key: ValueKey(entry.key),
                      profile: entry.key,
                      result: entry.value,
                      onOperations: session == null
                          ? null
                          : (showShare) => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => OperationsPage(
                                  session: session!,
                                  profile: entry.key,
                                  showShare: showShare,
                                ),
                              ),
                            ),
                    ),
                  TextButton(
                    onPressed: () => setState(() {
                      session?.close();
                      session = null;
                      pairing.clear();
                      result = null;

                      error = null;
                    }),
                    child: const Text('返回创建页'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
