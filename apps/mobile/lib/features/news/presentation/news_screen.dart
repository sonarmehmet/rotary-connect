import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/format/tr_format.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models.dart';
import '../../../data/providers.dart';
import '../../../shared/widgets/async_view.dart';
import '../../../shared/widgets/test_data_banner.dart';
import '../../../shared/widgets/ui_kit.dart';

class NewsScreen extends ConsumerWidget {
  const NewsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Haberler ve Duyurular')),
      body: Column(children: [
        const TestDataBanner(),
        Expanded(
          child: AsyncView<List<NewsItem>>(
            value: ref.watch(newsProvider),
            emptyText: 'Henüz haber yok.',
            onRetry: () => ref.invalidate(newsProvider),
            builder: (list) => ListView(padding: const EdgeInsets.all(Gaps.md), children: [
              for (final n in list)
                AppCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(
                      formatDateTr(n.publishedAt),
                      style: const TextStyle(color: AppTheme.muted, fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    Text(n.title, style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: Gaps.sm),
                    Text(n.body, style: const TextStyle(height: 1.45)),
                  ]),
                ),
            ]),
          ),
        ),
      ]),
    );
  }
}
