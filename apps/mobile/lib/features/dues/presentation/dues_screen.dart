import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rotary_shared/shared.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/format/tr_format.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/app_exception.dart';
import '../../../data/models.dart';
import '../../../data/providers.dart';
import '../../../data/repository.dart';
import '../../../shared/widgets/async_view.dart';
import '../../../shared/widgets/test_data_banner.dart';
import '../../../shared/widgets/ui_kit.dart';

class DuesScreen extends ConsumerWidget {
  const DuesScreen({super.key, this.now});

  /// Test için sabit saat; null ise gerçek saat.
  final DateTime? now;

  Future<void> _pay(BuildContext context, WidgetRef ref, DueItem d) async {
    try {
      final url = await ref.read(repositoryProvider).payDue(d.id);
      if (url != null) {
        await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      } else if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Ödeme kaydedildi (simülasyon).')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(errorMessageTr(e, fallback: 'Ödeme başlatılamadı. Lütfen tekrar deneyin.'))),
        );
      }
    } finally {
      ref.invalidate(duesProvider);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clock = now ?? DateTime.now();
    return Scaffold(
      appBar: AppBar(title: const Text('Aidat ve Ödemelerim')),
      body: Column(children: [
        const TestDataBanner(),
        Expanded(
          child: AsyncView<List<DueItem>>(
            value: ref.watch(duesProvider),
            emptyText: 'Aidat kaydınız yok.',
            onRetry: () => ref.invalidate(duesProvider),
            builder: (list) {
              final open = list.where((d) => !d.isPaid).fold<int>(0, (sum, d) => sum + d.remaining.minor);
              return ListView(padding: const EdgeInsets.all(Gaps.md), children: [
                AppCard(
                  color: open > 0 ? AppTheme.navy : Colors.white,
                  borderColor: open > 0 ? AppTheme.navy : AppTheme.line,
                  child: Row(children: [
                    Icon(open > 0 ? Icons.account_balance_wallet_outlined : Icons.check_circle_outline,
                        color: open > 0 ? AppTheme.gold : AppTheme.success, size: 32),
                    const SizedBox(width: Gaps.md),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(
                          open > 0 ? 'Ödenecek toplam aidat' : 'Aidat borcunuz yok',
                          style: TextStyle(color: open > 0 ? const Color(0xFFD5DEF2) : AppTheme.muted, fontSize: 13),
                        ),
                        if (open > 0)
                          Text(
                            Money(open).format(),
                            style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800),
                          ),
                      ]),
                    ),
                  ]),
                ),
                const SectionHeader(title: 'Dönemler'),
                for (final d in list)
                  AppCard(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(child: Text(d.period, style: Theme.of(context).textTheme.titleMedium)),
                        if (d.isPaid)
                          const StatusChip('Ödendi', color: AppTheme.success, icon: Icons.check_circle)
                        else if (d.isOverdue(clock))
                          const StatusChip('Gecikmiş', color: AppTheme.danger)
                        else
                          const StatusChip('Bekliyor', color: AppTheme.warning),
                      ]),
                      const SizedBox(height: Gaps.sm),
                      InfoRow(icon: Icons.event_outlined, text: 'Son ödeme: ${formatDateTr(d.dueDate)}'),
                      InfoRow(icon: Icons.payments_outlined, text: 'Tutar: ${d.amount.format()}'),
                      if (!d.isPaid) ...[
                        InfoRow(icon: Icons.pending_outlined, text: 'Kalan: ${d.remaining.format()}'),
                        const SizedBox(height: Gaps.md),
                        FilledButton(
                          onPressed: () => _pay(context, ref, d),
                          child: Text(d.isOverdue(clock) ? 'Öde (gecikmiş)' : 'Öde'),
                        ),
                      ],
                    ]),
                  ),
              ]);
            },
          ),
        ),
      ]),
    );
  }
}
