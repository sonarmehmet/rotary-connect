import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/calendar/calendar_link.dart';
import '../../../core/format/tr_format.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/app_exception.dart';
import '../../../data/models.dart';
import '../../../data/providers.dart';
import '../../../data/repository.dart';
import '../../../shared/widgets/async_view.dart';
import '../../../shared/widgets/test_data_banner.dart';
import '../../../shared/widgets/ui_kit.dart';

String statusLabel(EventItem e) {
  switch (e.myStatus) {
    case RegistrationStatus.confirmed:
      return 'Kaydınız onaylandı';
    case RegistrationStatus.reserved:
      return 'Yeriniz ayrıldı – ödeme bekleniyor';
    case RegistrationStatus.waitlisted:
      return 'Bekleme listesindesiniz';
    default:
      return e.isFull ? 'Kontenjan doldu' : (e.isFree ? 'Ücretsiz' : e.fee.format());
  }
}

/// Durum rozetinin rengi: onay yeşil, bekleyen ödeme/bekleme listesi kehribar, dolu kırmızı, diğer lacivert.
Color statusColor(EventItem e) {
  switch (e.myStatus) {
    case RegistrationStatus.confirmed:
      return AppTheme.success;
    case RegistrationStatus.reserved:
    case RegistrationStatus.waitlisted:
      return AppTheme.warning;
    default:
      return e.isFull ? AppTheme.danger : AppTheme.navy;
  }
}

enum _EventFilter { all, mine, paid }

class EventsScreen extends ConsumerStatefulWidget {
  const EventsScreen({super.key});

  @override
  ConsumerState<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends ConsumerState<EventsScreen> {
  _EventFilter _filter = _EventFilter.all;

  bool _active(EventItem e) =>
      e.myStatus != RegistrationStatus.none && e.myStatus != RegistrationStatus.cancelled;

  List<EventItem> _apply(List<EventItem> list) => switch (_filter) {
        _EventFilter.all => list,
        _EventFilter.mine => list.where(_active).toList(),
        _EventFilter.paid => list.where((e) => !e.isFree).toList(),
      };

  @override
  Widget build(BuildContext context) {
    final events = ref.watch(eventsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Etkinlikler')),
      body: Column(children: [
        const TestDataBanner(),
        Padding(
          padding: const EdgeInsets.fromLTRB(Gaps.md, Gaps.md, Gaps.md, 0),
          child: Row(children: [
            for (final f in _EventFilter.values) ...[
              ChoiceChip(
                label: Text(switch (f) {
                  _EventFilter.all => 'Tümü',
                  _EventFilter.mine => 'Kayıtlarım',
                  _EventFilter.paid => 'Ücretli',
                }),
                selected: _filter == f,
                showCheckmark: false,
                selectedColor: AppTheme.navy,
                backgroundColor: Colors.white,
                side: BorderSide(color: _filter == f ? AppTheme.navy : AppTheme.line),
                labelStyle: TextStyle(
                  color: _filter == f ? Colors.white : AppTheme.navy,
                  fontWeight: FontWeight.w600,
                ),
                onSelected: (_) => setState(() => _filter = f),
              ),
              const SizedBox(width: Gaps.sm),
            ],
          ]),
        ),
        Expanded(
          child: AsyncView<List<EventItem>>(
            value: events,
            emptyText: 'Yaklaşan etkinlik yok.',
            onRetry: () => ref.invalidate(eventsProvider),
            builder: (all) {
              final list = _apply(all);
              if (list.isEmpty) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(Gaps.lg),
                    child: Text('Bu filtreye uyan etkinlik yok.', style: TextStyle(color: AppTheme.muted)),
                  ),
                );
              }
              return ListView(padding: const EdgeInsets.all(Gaps.md), children: [
                for (final e in list) _EventCard(e: e),
              ]);
            },
          ),
        ),
      ]),
    );
  }
}

class _EventCard extends StatelessWidget {
  const _EventCard({required this.e});
  final EventItem e;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => EventDetailScreen(eventId: e.id)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DateBadge(date: e.startsAt),
          const SizedBox(width: Gaps.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(e.title, style: Theme.of(context).textTheme.titleMedium),
                InfoRow(icon: Icons.schedule, text: '${weekdayTr(e.startsAt)}, ${formatTimeTr(e.startsAt)}'),
                InfoRow(icon: Icons.place_outlined, text: e.location),
                const SizedBox(height: 6),
                StatusChip(statusLabel(e), color: statusColor(e)),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: AppTheme.muted),
        ],
      ),
    );
  }
}

class EventDetailScreen extends ConsumerStatefulWidget {
  const EventDetailScreen({super.key, required this.eventId});
  final String eventId;

  @override
  ConsumerState<EventDetailScreen> createState() => _EventDetailScreenState();
}

class _EventDetailScreenState extends ConsumerState<EventDetailScreen> {
  bool _busy = false;

  /// İşlemi çalıştırır; sunucu hatasını gerçek nedenle ("Kontenjan doldu" vb.) gösterir.
  Future<void> _act(Future<EventItem> Function() fn) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await fn();
      ref.invalidate(eventsProvider);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(errorMessageTr(e, fallback: 'İşlem tamamlanamadı. Lütfen tekrar deneyin.'))),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final events = ref.watch(eventsProvider);
    final repo = ref.read(repositoryProvider);
    final loggedIn = ref.watch(sessionProvider) != null;

    return Scaffold(
      appBar: AppBar(title: const Text('Etkinlik')),
      body: AsyncView<List<EventItem>>(
        value: events,
        isEmpty: (_) => false,
        onRetry: () => ref.invalidate(eventsProvider),
        builder: (list) {
          final matches = list.where((x) => x.id == widget.eventId);
          if (matches.isEmpty) {
            return const Center(child: Text('Etkinlik bulunamadı.'));
          }
          final e = matches.first;
          final active = e.myStatus != RegistrationStatus.none && e.myStatus != RegistrationStatus.cancelled;

          return Column(children: [
            Expanded(
              child: ListView(padding: const EdgeInsets.all(Gaps.md), children: [
                AppCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      DateBadge(date: e.startsAt),
                      const SizedBox(width: Gaps.md),
                      Expanded(child: Text(e.title, style: Theme.of(context).textTheme.titleLarge)),
                    ]),
                    const SizedBox(height: Gaps.md),
                    StatusChip(statusLabel(e), color: statusColor(e)),
                    const SizedBox(height: Gaps.md),
                    InfoRow(icon: Icons.event_outlined, text: '${formatDateTr(e.startsAt)} · ${formatTimeTr(e.startsAt)}'),
                    InfoRow(icon: Icons.place_outlined, text: e.location),
                    InfoRow(icon: Icons.payments_outlined, text: e.isFree ? 'Ücretsiz' : 'Ücret: ${e.fee.format()}'),
                    if (e.capacity > 0) ...[
                      const SizedBox(height: Gaps.sm),
                      GoldProgress(value: e.confirmedCount / e.capacity),
                      const SizedBox(height: 4),
                      Text(
                        e.isFull ? 'Kontenjan doldu' : 'Kalan kontenjan: ${e.remaining} / ${e.capacity}',
                        style: const TextStyle(color: AppTheme.muted, fontSize: 12),
                      ),
                    ],
                  ]),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final ok = await launchUrl(
                      googleCalendarUri(
                        title: e.title,
                        startsAt: e.startsAt,
                        description: e.description,
                        location: e.location,
                      ),
                      mode: LaunchMode.externalApplication,
                    );
                    if (!ok && context.mounted) {
                      ScaffoldMessenger.of(context)
                          .showSnackBar(const SnackBar(content: Text('Takvim açılamadı.')));
                    }
                  },
                  icon: const Icon(Icons.edit_calendar_outlined),
                  label: const Text('Takvime ekle'),
                ),
                const SizedBox(height: Gaps.sm),
                if (e.description.isNotEmpty)
                  AppCard(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Hakkında', style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: Gaps.sm),
                      Text(e.description, style: const TextStyle(height: 1.45)),
                    ]),
                  ),
                if (e.myStatus == RegistrationStatus.reserved)
                  const AppCard(
                    child: Text(
                      'Yeriniz geçici olarak ayrıldı. Süre dolmadan ödemeyi tamamlayın; aksi hâlde yer serbest kalır.',
                      style: TextStyle(color: AppTheme.warning, height: 1.4),
                    ),
                  ),
              ]),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(Gaps.md, Gaps.sm, Gaps.md, Gaps.md),
              decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: AppTheme.line))),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                if (!loggedIn)
                  FilledButton(
                    onPressed: () => context.go(Routes.login),
                    child: const Text('Kayıt olmak için giriş yapın'),
                  )
                else ...[
                  if (e.myStatus == RegistrationStatus.reserved)
                    Padding(
                      padding: const EdgeInsets.only(bottom: Gaps.sm),
                      child: FilledButton(
                        onPressed: _busy ? null : () => _act(() => repo.payEventFee(e.id)),
                        child: Text('Öde (${e.fee.format()})'),
                      ),
                    ),
                  if (!active)
                    FilledButton(
                      onPressed: _busy ? null : () => _act(() => repo.registerForEvent(e.id)),
                      child: Text(e.isFull ? 'Bekleme listesine katıl' : 'Kayıt ol'),
                    )
                  else
                    OutlinedButton(
                      onPressed: _busy ? null : () => _act(() => repo.cancelEventRegistration(e.id)),
                      child: const Text('Kaydı iptal et'),
                    ),
                ],
              ]),
            ),
          ]);
        },
      ),
    );
  }
}
