import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'phone_package_page.dart';
import 'demo_session.dart';
import 'native_demo.dart';

class OperationsPage extends StatefulWidget {
  const OperationsPage({
    super.key,
    required this.session,
    required this.profile,
    this.showShare = false,
  });
  final DemoSession session;
  final ChainProfile profile;
  final bool showShare;
  @override
  State<OperationsPage> createState() => _OperationsPageState();
}

class _OperationsPageState extends State<OperationsPage> {
  DemoOperation selected = DemoOperation.status;
  Map<String, dynamic>? result;
  String? error;
  bool running = false;

  @override
  void initState() {
    super.initState();
    if (widget.showShare) {
      selected = DemoOperation.share;
      execute();
    }
  }

  Future<void> execute() async {
    if (selected.recovery) {
      final consent = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(selected.label),
          content: const Text(
            '将替换本轮测试钱包的选定端点，使用该端的备份密文和独立恢复凭证，经存活端授权后刷新并提交新分片。',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('模拟丢失并恢复'),
            ),
          ],
        ),
      );
      if (consent != true || !mounted) return;
    }
    setState(() {
      running = true;
      error = null;
      result = null;
    });
    try {
      final response = await widget.session.run(widget.profile, selected);
      if (mounted) setState(() => result = response);
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => running = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final row = result;
    return PopScope(
      canPop: !running,
      child: Scaffold(
        appBar: AppBar(title: Text('${widget.profile.label} 方法联调')),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            DropdownButtonFormField<DemoOperation>(
              initialValue: selected,
              decoration: const InputDecoration(labelText: 'SDK 操作'),
              items: [
                for (final op in DemoOperation.values)
                  DropdownMenuItem(value: op, child: Text(op.label)),
              ],
              onChanged: running
                  ? null
                  : (v) {
                      if (v != null) {
                        setState(() {
                          selected = v;
                          result = null;
                          error = null;
                        });
                      }
                    },
            ),
            const SizedBox(height: 16),
            if (selected == DemoOperation.sign)
              const Text('两端独立构造同一条联调测试消息，按本组配置签名。'),
            if (selected == DemoOperation.verify ||
                selected == DemoOperation.reconcile)
              const Text('使用本组当前代次最近一次测试签名及原请求。'),
            FilledButton(
              onPressed: running || widget.session.closed ? null : execute,
              child: Text(running ? '正在执行…' : '执行操作'),
            ),
            if (error != null)
              Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            if (widget.session.closed) const Text('本轮临时会话已结束，请返回创建页开始新一轮。'),
            if (row != null) ...[
              Text(
                '已完成 · ${row['stage']} · epoch ${row['epoch']}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (row['shareRole'] != null) ...[
                Text('分片信息', style: Theme.of(context).textTheme.titleMedium),
                Text('分片持有端 · ${row['shareRole'] == 'B' ? '手机 B' : '硬件 A'}'),
                if (row['shareCheck'] == 'local') const Text('本地分片校验通过'),
                if (row['shareCheck'] == 'local' &&
                    kDebugMode &&
                    const bool.fromEnvironment('CNDT_DEMO_SHARE_VIEW'))
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => PhonePackagePage(
                          session: widget.session,
                          profile: widget.profile,
                          epoch: row['epoch'] as int,
                        ),
                      ),
                    ),
                    child: const Text('查看手机 B 恢复分片明文（仅测试）'),
                  ),
                if (row['shareCheck'] == 'pair') const Text('双方分片联合校验通过'),
              ],
              for (final pair in const {
                'groupId': '密钥组 ID',
                'generationId': '分片代次 ID',
                'ownerPublicKey': '持有端身份公钥',
                'address': '地址',
                'publicKey': '组公钥',
                'previousEpoch': '原 epoch',
                'replacedRole': '替换端',
                'backupBytes': '本端密文备份字节数',
                'requestId': '请求号',
                'payload': '签名输入（hex）',
                'signature': '签名（hex）',
                'recoveryId': 'ECDSA recovery ID',
                'verified': '验签通过',
              }.entries)
                if (row[pair.key] != null)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(pair.value),
                    subtitle: SelectableText(row[pair.key].toString()),
                  ),
              if (row['logs'] case final List lines)
                SelectableText(lines.isEmpty ? '暂无新日志' : lines.join('\n')),
            ],
          ],
        ),
      ),
    );
  }
}
