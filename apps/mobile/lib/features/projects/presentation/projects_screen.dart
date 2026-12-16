import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/models.dart';
import '../../../data/providers.dart';
import '../../../shared/widgets/async_view.dart';
import '../../../shared/widgets/test_data_banner.dart';
import '../../../shared/widgets/ui_kit.dart';

class ProjectsScreen extends ConsumerWidget {
  const ProjectsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(title: const Text('Projeler')),
        body: Column(children: [
          const TestDataBanner(),
          Expanded(
            child: AsyncView<List<Project>>(
              value: ref.watch(projectsProvider),
              emptyText: 'Henüz proje yok.',
              onRetry: () => ref.invalidate(projectsProvider),
              builder: (list) => ListView(padding: const EdgeInsets.all(Gaps.md), children: [
                for (final p in list)
                  AppCard(
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const IconDisc(Icons.volunteer_activism_outlined, size: 48),
                      const SizedBox(width: Gaps.md),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(p.title, style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 4),
                          Text(p.summary, style: const TextStyle(color: AppTheme.muted, height: 1.4)),
                          const SizedBox(height: Gaps.sm),
                          StatusChip(
                            p.status,
                            color: p.status == 'Tamamlandı' ? AppTheme.success : AppTheme.navy,
                          ),
                        ]),
                      ),
                    ]),
                  ),
              ]),
            ),
          ),
        ]),
      );
}
