import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'native_demo.dart';

/// Displays one activated group. Address confirmation belongs to this group.
class AddressCard extends StatefulWidget {
  const AddressCard({
    super.key,
    required this.profile,
    required this.result,
    this.onOperations,
  });
  final ChainProfile profile;
  final DemoResult result;
  final ValueChanged<bool>? onOperations;

  @override
  State<AddressCard> createState() => _AddressCardState();
}

class _AddressCardState extends State<AddressCard>
    with AutomaticKeepAliveClientMixin {
  bool confirmed = false;

  @override
  bool get wantKeepAlive => confirmed;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final result = widget.result;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.profile.label,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text(widget.profile.network),
            const Text('手机 B 地址'),
            Text(result.phone, style: const TextStyle(fontFamily: 'monospace')),
            if (result.hardware != null) ...[
              const Text('模拟 U 盾 A 地址'),
              Text(
                result.hardware!,
                style: const TextStyle(fontFamily: 'monospace'),
              ),
            ],
            if (widget.onOperations != null) ...[
              TextButton.icon(
                onPressed: () => widget.onOperations!(true),
                icon: const Icon(Icons.verified_user_outlined),
                label: const Text('查看分片信息'),
              ),
              TextButton.icon(
                onPressed: () => widget.onOperations!(false),
                icon: const Icon(Icons.build_outlined),
                label: const Text('钱包方法联调'),
              ),
            ],
            ExpansionTile(
              title: const Text('组公钥'),
              children: [SelectableText(result.publicKey)],
            ),
            if (!confirmed)
              OutlinedButton(
                onPressed:
                    result.hardware == null || result.phone == result.hardware
                    ? () {
                        setState(() => confirmed = true);
                        updateKeepAlive();
                      }
                    : null,
                child: const Text('已核对该地址'),
              )
            else ...[
              QrImageView(
                data: result.phone,
                size: 160,
                backgroundColor: Colors.white,
              ),
              TextButton.icon(
                icon: const Icon(Icons.copy),
                label: const Text('复制测试地址'),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: result.phone));
                  if (context.mounted) {
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(const SnackBar(content: Text('测试地址已复制')));
                  }
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}
