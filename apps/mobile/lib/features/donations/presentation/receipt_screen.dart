import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:rotary_shared/shared.dart';

import '../../../core/format/tr_format.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/brand_logo.dart';
import '../../../shared/widgets/ui_kit.dart';

/// Bağış makbuzu için ekranın ihtiyaç duyduğu veriler. Resmî makbuz numarasını sunucu
/// (`getDonationReceipt`) verir; ödeme tamamlanmadan önce yalnızca referans kodu vardır.
class ReceiptData {
  const ReceiptData({
    required this.reference,
    required this.amount,
    required this.donorName,
    required this.anonymous,
    required this.createdAt,
    required this.simulated,
    this.campaignTitle,
  });

  final String reference;
  final Money amount;
  final String donorName;
  final bool anonymous;
  final DateTime createdAt;
  final bool simulated;
  final String? campaignTitle;
}

/// Bağış sonrası makbuz/teşekkür ekranı.
class ReceiptScreen extends StatelessWidget {
  const ReceiptScreen({super.key, required this.data});

  final ReceiptData data;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Bağış makbuzu')),
      body: ListView(
        padding: const EdgeInsets.all(Gaps.md),
        children: [
          AppCard(
            child: Column(children: [
              const BrandLogo(size: 64),
              const SizedBox(height: Gaps.sm),
              const Text('Teşekkür ederiz!',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppTheme.navy)),
              const SizedBox(height: 4),
              Text(data.amount.format(),
                  style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: AppTheme.navy)),
              if (data.simulated) ...[
                const SizedBox(height: Gaps.sm),
                const StatusChip('SİMÜLASYON — gerçek tahsilat yok', color: AppTheme.warning),
              ],
              const Divider(height: Gaps.lg),
              InfoRow(icon: Icons.tag, text: 'Referans: ${data.reference}'),
              InfoRow(icon: Icons.event, text: formatDateTimeTr(data.createdAt)),
              InfoRow(icon: Icons.person_outline, text: data.anonymous ? 'Anonim bağışçı' : data.donorName),
              InfoRow(icon: Icons.volunteer_activism_outlined, text: data.campaignTitle ?? 'Genel bağış'),
            ]),
          ),
          OutlinedButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: data.reference));
              if (context.mounted) {
                ScaffoldMessenger.of(context)
                    .showSnackBar(const SnackBar(content: Text('Referans kodu kopyalandı.')));
              }
            },
            icon: const Icon(Icons.copy),
            label: const Text('Referans kodunu kopyala'),
          ),
        ],
      ),
    );
  }
}
