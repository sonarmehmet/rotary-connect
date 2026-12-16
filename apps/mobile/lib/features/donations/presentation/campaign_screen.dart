import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rotary_shared/shared.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models.dart';
import '../../../data/providers.dart';
import '../../../shared/widgets/async_view.dart';
import '../../../shared/widgets/test_data_banner.dart';
import '../../../shared/widgets/ui_kit.dart';

/// Kampanya detayı: hedef, toplanan ve kalan tutar; aktifse bu kampanyaya yönlendiren bağış eylemi.
class CampaignScreen extends ConsumerWidget {
  const CampaignScreen({super.key, required this.campaignId});

  final String campaignId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kampanya')),
      body: Column(children: [
        const TestDataBanner(),
        Expanded(
          child: AsyncView<List<Campaign>>(
            value: ref.watch(campaignsProvider),
            isEmpty: (_) => false,
            onRetry: () => ref.invalidate(campaignsProvider),
            builder: (list) {
              final matches = list.where((c) => c.id == campaignId);
              if (matches.isEmpty) {
                return const Center(child: Text('Kampanya bulunamadı.'));
              }
              return _Body(c: matches.first);
            },
          ),
        ),
      ]),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.c});
  final Campaign c;

  @override
  Widget build(BuildContext context) {
    final remainingMinor = c.goal.minor > c.verifiedTotal.minor ? c.goal.minor - c.verifiedTotal.minor : 0;
    final remaining = Money(remainingMinor);

    return Column(children: [
      Expanded(
        child: ListView(padding: const EdgeInsets.all(Gaps.md), children: [
          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              StatusChip(
                c.active ? 'Devam ediyor' : 'Tamamlandı',
                color: c.active ? AppTheme.navy : AppTheme.success,
                icon: c.active ? Icons.volunteer_activism : Icons.check_circle,
              ),
              const SizedBox(height: Gaps.sm),
              Text(c.title, style: Theme.of(context).textTheme.headlineSmall),
              if (c.description.isNotEmpty) ...[
                const SizedBox(height: Gaps.sm),
                Text(c.description, style: const TextStyle(height: 1.45, color: AppTheme.muted)),
              ],
              const SizedBox(height: Gaps.lg),
              GoldProgress(value: c.progress, height: 12),
              const SizedBox(height: Gaps.sm),
              Text(
                '%${(c.progress * 100).round()} tamamlandı',
                style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.navy),
              ),
            ]),
          ),
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: Gaps.md),
            child: IntrinsicHeight(
              child: Row(children: [
                Expanded(child: _Stat(label: 'Toplanan', value: c.verifiedTotal.format())),
                const VerticalDivider(width: 1),
                Expanded(child: _Stat(label: 'Hedef', value: c.goal.format())),
                const VerticalDivider(width: 1),
                Expanded(child: _Stat(label: 'Kalan', value: remaining.format())),
              ]),
            ),
          ),
          const Padding(
            padding: EdgeInsets.all(Gaps.sm),
            child: Text(
              'Tutarlar yalnızca onaylanmış bağışları içerir; ödeme bekleyen bağışlar sayılmaz.',
              style: TextStyle(color: AppTheme.muted, fontSize: 12, height: 1.4),
            ),
          ),
        ]),
      ),
      Container(
        padding: const EdgeInsets.fromLTRB(Gaps.md, Gaps.sm, Gaps.md, Gaps.md),
        decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: AppTheme.line))),
        child: c.active
            ? FilledButton.icon(
                onPressed: () => context.go('${Routes.donate}?campaign=${c.id}'),
                style: FilledButton.styleFrom(backgroundColor: AppTheme.gold, foregroundColor: AppTheme.navy),
                icon: const Icon(Icons.volunteer_activism),
                label: const Text('Bu kampanyaya katkı yap'),
              )
            : const Text(
                'Bu kampanya tamamlandı. Destekleriniz için teşekkür ederiz.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppTheme.muted),
              ),
      ),
    ]);
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(children: [
        Text(label, style: const TextStyle(color: AppTheme.muted, fontSize: 12)),
        const SizedBox(height: 4),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value, style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.navy)),
          ),
        ),
      ]);
}
