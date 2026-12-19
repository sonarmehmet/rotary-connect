import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/labels/role_labels.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/app_exception.dart';
import '../../../data/models.dart';
import '../../../data/providers.dart';
import '../../../data/repository.dart';
import '../../../shared/widgets/async_view.dart';
import '../../../shared/widgets/ui_kit.dart';

/// Üye rehberi: kulüp üyeleri rütbe sırasıyla (başkan → sekreter/sayman → üye). Görünürlük OPT-İN'dir:
/// yalnızca kendi isteğiyle listeye girenler görünür; yalnızca ad ve rütbe paylaşılır (KVKK).
class DirectoryScreen extends ConsumerWidget {
  const DirectoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final optIn = ref.watch(directoryOptInProvider).valueOrNull ?? false;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Üye rehberi'),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go(Routes.profile)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(Gaps.md),
        children: [
          AppCard(
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Rehberde görünmek istiyorum'),
              subtitle: const Text('Yalnızca adınız ve rütbeniz kulüp üyelerine gösterilir. İstediğiniz an kapatabilirsiniz.'),
              value: optIn,
              onChanged: (v) async {
                try {
                  await ref.read(repositoryProvider).setDirectoryOptIn(v);
                  ref
                    ..invalidate(directoryOptInProvider)
                    ..invalidate(directoryProvider);
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context)
                        .showSnackBar(SnackBar(content: Text(errorMessageTr(e, fallback: 'İşlem tamamlanamadı.'))));
                  }
                }
              },
            ),
          ),
          AsyncView<List<DirectoryEntry>>(
            value: ref.watch(directoryProvider),
            isEmpty: (l) => l.isEmpty,
            emptyText: 'Henüz rehberde kimse yok.',
            onRetry: () => ref.invalidate(directoryProvider),
            builder: (list) {
              final sorted = [...list]
                ..sort((a, b) {
                  final byRank = b.role.rank.compareTo(a.role.rank);
                  return byRank != 0 ? byRank : a.name.compareTo(b.name);
                });
              return Column(children: [
                for (final e in sorted)
                  AppCard(
                    child: Row(children: [
                      IconDisc(
                        e.role.rank >= 40 ? Icons.workspace_premium_outlined : Icons.person_outline,
                        size: 40,
                        color: e.role.rank >= 40 ? AppTheme.gold : AppTheme.navy,
                      ),
                      const SizedBox(width: Gaps.md),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(e.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                          Text(roleLabelTr(e.role), style: const TextStyle(color: AppTheme.muted, fontSize: 13)),
                        ]),
                      ),
                    ]),
                  ),
              ]);
            },
          ),
        ],
      ),
    );
  }
}
