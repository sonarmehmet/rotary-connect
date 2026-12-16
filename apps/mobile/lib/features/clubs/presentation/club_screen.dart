import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/app_exception.dart';
import '../../../data/models.dart';
import '../../../data/providers.dart';
import '../../../data/repository.dart';
import '../../../shared/widgets/async_view.dart';
import '../../../shared/widgets/ui_kit.dart';

/// Kulüp seçimi: mevcut kulübe katıl veya kendi kulübünü aç (bölge + il + ad).
class ClubScreen extends ConsumerStatefulWidget {
  const ClubScreen({super.key});

  @override
  ConsumerState<ClubScreen> createState() => _ClubScreenState();
}

class _ClubScreenState extends ConsumerState<ClubScreen> {
  bool _busy = false;

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _run(Future<ClubInfo> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final club = await action();
      ref.invalidate(myClubProvider);
      ref.invalidate(clubsProvider);
      await ref.read(sessionProvider.notifier).restore(); // yeni rol (kulübü açan yönetici olur)
      if (mounted) _snack('${club.title} seçildi.');
    } catch (e) {
      if (mounted) _snack(errorMessageTr(e, fallback: 'İşlem tamamlanamadı. Tekrar deneyin.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _create() async {
    final result = await showDialog<(String, String, String)>(
      context: context,
      builder: (_) => const _CreateClubDialog(),
    );
    if (result == null) return;
    await _run(() => ref.read(repositoryProvider).createClub(
          districtNo: result.$1,
          city: result.$2,
          name: result.$3,
        ));
  }

  @override
  Widget build(BuildContext context) {
    final mine = ref.watch(myClubProvider).valueOrNull;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kulübüm'),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go(Routes.profile)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(Gaps.md),
        children: [
          if (mine != null)
            AppCard(
              child: Row(children: [
                const IconDisc(Icons.check_circle_outline, size: 44, color: AppTheme.success),
                const SizedBox(width: Gaps.md),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(mine.title, style: Theme.of(context).textTheme.titleMedium),
                    Text(mine.subtitle, style: const TextStyle(color: AppTheme.muted)),
                  ]),
                ),
              ]),
            ),
          const SectionHeader(title: 'Kulüp seç'),
          AsyncView<List<ClubInfo>>(
            value: ref.watch(clubsProvider),
            isEmpty: (l) => l.isEmpty,
            emptyText: 'Henüz kulüp yok. İlk kulübü siz açın.',
            onRetry: () => ref.invalidate(clubsProvider),
            builder: (clubs) => Column(
              children: [
                for (final c in clubs)
                  AppCard(
                    onTap: _busy || mine?.id == c.id ? null : () => _run(() => ref.read(repositoryProvider).joinClub(c.id)),
                    child: Row(children: [
                      const IconDisc(Icons.groups_outlined, size: 40, color: AppTheme.navy),
                      const SizedBox(width: Gaps.md),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(c.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                          Text(c.subtitle, style: const TextStyle(color: AppTheme.muted, fontSize: 13)),
                        ]),
                      ),
                      if (mine?.id == c.id) const Icon(Icons.check, color: AppTheme.success),
                    ]),
                  ),
              ],
            ),
          ),
          const SizedBox(height: Gaps.sm),
          OutlinedButton.icon(
            onPressed: _busy ? null : _create,
            icon: const Icon(Icons.add),
            label: const Text('Yeni kulüp aç'),
          ),
          const SizedBox(height: Gaps.sm),
          const Text(
            'Not: Kulüp seçimi kimliğinizi bir kulübe bağlar. Kulüplere göre ayrı veri yönetimi '
            '(üye, etkinlik, finans) geliştirme aşamasındadır.',
            style: TextStyle(color: AppTheme.muted, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _CreateClubDialog extends StatefulWidget {
  const _CreateClubDialog();

  @override
  State<_CreateClubDialog> createState() => _CreateClubDialogState();
}

class _CreateClubDialogState extends State<_CreateClubDialog> {
  final _form = GlobalKey<FormState>();
  final _district = TextEditingController();
  final _city = TextEditingController();
  final _name = TextEditingController();

  @override
  void dispose() {
    _district.dispose();
    _city.dispose();
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Yeni kulüp aç'),
      content: Form(
        key: _form,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextFormField(
            controller: _district,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Rotary bölgesi (ör. 2430)'),
            validator: (v) => RegExp(r'^\d{3,4}$').hasMatch((v ?? '').trim()) ? null : '3-4 haneli bölge no',
          ),
          TextFormField(
            controller: _city,
            decoration: const InputDecoration(labelText: 'İl (ör. Gaziantep)'),
            validator: (v) => (v ?? '').trim().length >= 2 ? null : 'İl girin',
          ),
          TextFormField(
            controller: _name,
            decoration: const InputDecoration(labelText: 'Kulüp adı (ör. Alleben)'),
            validator: (v) => (v ?? '').trim().length >= 2 ? null : 'Kulüp adı girin',
          ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Vazgeç')),
        FilledButton(
          onPressed: () {
            if (_form.currentState!.validate()) {
              Navigator.pop(context, (_district.text.trim(), _city.text.trim(), _name.text.trim()));
            }
          },
          child: const Text('Oluştur'),
        ),
      ],
    );
  }
}
