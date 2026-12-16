import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rotary_shared/shared.dart';

import '../../../core/format/tr_format.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models.dart';
import '../../../data/providers.dart';
import '../../../shared/widgets/async_view.dart';
import '../../../shared/widgets/ui_kit.dart';
import 'receipt_screen.dart';

/// Kullanıcının kendi bağış geçmişi: toplam tutar + satırlar; başarılı bağışta makbuz açılır.
class MyDonationsScreen extends ConsumerWidget {
  const MyDonationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bağışlarım'),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go(Routes.profile)),
      ),
      body: AsyncView<List<MyDonation>>(
        value: ref.watch(myDonationsProvider),
        emptyText: 'Henüz bağışınız yok. İlk bağışınızla fark yaratın.',
        onRetry: () => ref.invalidate(myDonationsProvider),
        builder: (list) {
          final total = list.where((d) => d.succeeded).fold<int>(0, (s, d) => s + d.amount.minor);
          return ListView(
            padding: const EdgeInsets.all(Gaps.md),
            children: [
              AppCard(
                color: AppTheme.navy,
                borderColor: AppTheme.navy,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Toplam bağışınız', style: TextStyle(color: Colors.white70)),
                  const SizedBox(height: 4),
                  Text(Money(total).format(),
                      style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w800)),
                  Text('${list.where((d) => d.succeeded).length} başarılı bağış',
                      style: const TextStyle(color: AppTheme.gold)),
                ]),
              ),
              for (final d in list)
                AppCard(
                  onTap: d.succeeded
                      ? () => context.push(
                            Routes.receipt,
                            extra: ReceiptData(
                              reference: d.receiptNo ?? d.id,
                              amount: d.amount,
                              donorName: '',
                              anonymous: false,
                              createdAt: d.createdAt,
                              simulated: d.simulated,
                              campaignTitle: d.campaignTitle,
                            ),
                          )
                      : null,
                  child: Row(children: [
                    IconDisc(d.succeeded ? Icons.check_circle_outline : Icons.hourglass_top,
                        size: 40, color: d.succeeded ? AppTheme.success : AppTheme.warning),
                    const SizedBox(width: Gaps.md),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(d.amount.format(), style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text(formatDateTr(d.createdAt), style: const TextStyle(color: AppTheme.muted, fontSize: 13)),
                      ]),
                    ),
                    if (d.simulated) const StatusChip('Simülasyon', color: AppTheme.warning),
                    if (d.succeeded) const Icon(Icons.chevron_right, color: AppTheme.muted),
                  ]),
                ),
            ],
          );
        },
      ),
    );
  }
}
