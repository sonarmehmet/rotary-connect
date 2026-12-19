import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rotary_shared/shared.dart';

import '../../../core/format/tr_format.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/app_exception.dart';
import '../../../data/models.dart';
import '../../../data/providers.dart';
import '../../../shared/widgets/brand_logo.dart';
import '../../../shared/widgets/test_data_banner.dart';
import '../../../shared/widgets/ui_kit.dart';
import '../../events/presentation/events_screen.dart';

/// Ana sayfa: kurumsal başlık, hızlı eylemler, öne çıkan kampanya, yaklaşan etkinlikler ve haberler.
/// Rol bazlı görünürlük: aidat kısayolu yalnızca `viewOwnDues` iznine sahip rollere çizilir.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(currentRoleProvider);
    final user = ref.watch(sessionProvider);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(campaignsProvider);
            ref.invalidate(eventsProvider);
            ref.invalidate(newsProvider);
          },
          child: ListView(
            padding: EdgeInsets.zero,
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              _Hero(role: role, user: user),
              Padding(
                padding: const EdgeInsets.fromLTRB(Gaps.md, Gaps.md, Gaps.md, Gaps.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _QuickActions(role: role, loggedIn: user != null),
                    const SizedBox(height: Gaps.sm),
                    SectionHeader(
                      title: 'Öne çıkan kampanya',
                      actionLabel: 'Bağış yap',
                      onAction: () => context.go(Routes.donate),
                    ),
                    const _ClubPrompt(),
                    const _FeaturedCampaign(),
                    SectionHeader(
                      title: 'Yaklaşan etkinlikler',
                      actionLabel: 'Tümü',
                      onAction: () => context.go(Routes.events),
                    ),
                    const _UpcomingEvents(),
                    SectionHeader(
                      title: 'Haberler ve duyurular',
                      actionLabel: 'Tümü',
                      onAction: () => context.go(Routes.news),
                    ),
                    const _LatestNews(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ başlık

class _Hero extends StatelessWidget {
  const _Hero({required this.role, required this.user});
  final AppRole role;
  final UserProfile? user;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    final firstName = (user?.name ?? '').trim().split(' ').first;
    final greeting = firstName.isEmpty ? 'Hoş geldiniz' : 'Hoş geldiniz, $firstName';

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppTheme.navyDark, AppTheme.navy, AppTheme.royal],
        ),
        borderRadius: BorderRadius.only(bottomLeft: Radius.circular(28), bottomRight: Radius.circular(28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(height: top),
          const TestDataBanner(),
          Padding(
            padding: const EdgeInsets.fromLTRB(Gaps.md, Gaps.md, Gaps.md, Gaps.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const BrandLogo(size: 48),
                    const SizedBox(width: Gaps.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Rotary Connect',
                            style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700),
                          ),
                          Text(greeting, style: const TextStyle(color: Color(0xFFD5DEF2), fontSize: 13)),
                        ],
                      ),
                    ),
                    if (role.can(Permission.viewOwnProfile))
                      IconButton(
                        tooltip: 'Bildirimler',
                        onPressed: () => context.go(Routes.notifications),
                        icon: const Icon(Icons.notifications_none_rounded, color: Colors.white),
                      )
                    else
                      TextButton(
                        onPressed: () => context.go(Routes.login),
                        style: TextButton.styleFrom(foregroundColor: Colors.white),
                        child: const Text('Giriş yap'),
                      ),
                  ],
                ),
                const SizedBox(height: Gaps.lg),
                const Text(
                  'Birlikte iyilik yapıyoruz.',
                  style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800, height: 1.15),
                ),
                const SizedBox(height: Gaps.sm),
                const Text(
                  'Bağışlarınız ve katkılarınızla kulübümüzün hizmet projelerini büyütüyoruz.',
                  style: TextStyle(color: Color(0xFFD5DEF2), fontSize: 14, height: 1.4),
                ),
                const SizedBox(height: Gaps.md),
                FilledButton.icon(
                  onPressed: () => context.go(Routes.donate),
                  style: FilledButton.styleFrom(backgroundColor: AppTheme.gold, foregroundColor: AppTheme.navy),
                  icon: const Icon(Icons.volunteer_activism),
                  label: const Text('Bağış Yap'),
                ),
                if (role.can(Permission.viewOwnDues)) ...[
                  const SizedBox(height: Gaps.sm),
                  OutlinedButton.icon(
                    onPressed: () => context.go(Routes.dues),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white70, width: 1.5),
                    ),
                    icon: const Icon(Icons.receipt_long_outlined),
                    label: const Text('Aidat ve Ödemelerim'),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ hızlı eylemler

class _QuickActions extends StatelessWidget {
  const _QuickActions({required this.role, required this.loggedIn});
  final AppRole role;
  final bool loggedIn;

  @override
  Widget build(BuildContext context) {
    final fourth = loggedIn
        ? (role == AppRole.registeredUser
            ? (label: 'Üye Ol', icon: Icons.how_to_reg_outlined, path: Routes.membership)
            : (label: 'Bildirimler', icon: Icons.notifications_none_rounded, path: Routes.notifications))
        : (label: 'Giriş Yap', icon: Icons.login_rounded, path: Routes.login);
    final items = <({String label, IconData icon, String path})>[
      (label: 'Etkinlikler', icon: Icons.event_outlined, path: Routes.events),
      (label: 'Projeler', icon: Icons.groups_outlined, path: Routes.projects),
      (label: 'Haberler', icon: Icons.newspaper_outlined, path: Routes.news),
      fourth,
    ];
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: Gaps.sm, horizontal: Gaps.xs),
      child: Row(
        children: [
          for (final i in items)
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => context.go(i.path),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: Gaps.sm),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconDisc(i.icon),
                      const SizedBox(height: 6),
                      Text(
                        i.label,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ içerik blokları

Widget _loadingCard() => const AppCard(child: LinearProgressIndicator());

Widget _errorCard(Object e, VoidCallback retry) => AppCard(
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: AppTheme.muted),
          const SizedBox(width: Gaps.sm),
          Expanded(child: Text(errorMessageTr(e), style: const TextStyle(color: AppTheme.muted))),
          TextButton(onPressed: retry, child: const Text('Yeniden dene')),
        ],
      ),
    );

/// İlk açılış yönlendirmesi: giriş yapmış ama kulübü olmayan kullanıcıya kulüp seçme/açma çağrısı.
/// (Zorunlu kapı değil: kulüpsüz kullanıcı eski/varsayılan kulübün içeriğini görür.)
class _ClubPrompt extends ConsumerWidget {
  const _ClubPrompt();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = ref.watch(sessionProvider) != null;
    final club = ref.watch(myClubProvider);
    if (!signedIn || club.isLoading || club.hasError || club.valueOrNull != null) return const SizedBox.shrink();
    return AppCard(
      onTap: () => context.go(Routes.club),
      child: Row(children: [
        const IconDisc(Icons.groups_outlined, size: 44, color: AppTheme.navy),
        const SizedBox(width: Gaps.md),
        const Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Kulübünü seç', style: TextStyle(fontWeight: FontWeight.w700)),
            Text('Bir kulübe katıl veya kendi kulübünü aç; etkinlik ve duyurular kulübüne göre gelsin.',
                style: TextStyle(color: AppTheme.muted, fontSize: 13)),
          ]),
        ),
        const Icon(Icons.chevron_right, color: AppTheme.muted),
      ]),
    );
  }
}

class _FeaturedCampaign extends ConsumerWidget {
  const _FeaturedCampaign();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(campaignsProvider).when(
          loading: _loadingCard,
          error: (e, _) => _errorCard(e, () => ref.invalidate(campaignsProvider)),
          data: (l) {
            final active = l.where((c) => c.active).toList();
            if (active.isEmpty) {
              return const AppCard(child: Text('Şu an aktif kampanya yok.'));
            }
            final c = active.first;
            return AppCard(
              onTap: () => context.push(Routes.campaignPath(c.id)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(c.title, style: Theme.of(context).textTheme.titleMedium),
                  if (c.description.isNotEmpty) ...[
                    const SizedBox(height: Gaps.xs),
                    Text(
                      c.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: AppTheme.muted, fontSize: 13),
                    ),
                  ],
                  const SizedBox(height: Gaps.md),
                  GoldProgress(value: c.progress),
                  const SizedBox(height: Gaps.sm),
                  Row(
                    children: [
                      Text(
                        c.verifiedTotal.format(),
                        style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.navy),
                      ),
                      Text(' / ${c.goal.format()}', style: const TextStyle(color: AppTheme.muted, fontSize: 13)),
                      const Spacer(),
                      Text(
                        '%${(c.progress * 100).round()}',
                        style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.navy),
                      ),
                    ],
                  ),
                  const SizedBox(height: Gaps.md),
                  Row(
                    children: [
                      for (final t in const [100, 250, 500, 1000]) ...[
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => context.go('${Routes.donate}?amount=$t&campaign=${c.id}'),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 44),
                              padding: EdgeInsets.zero,
                            ),
                            child: Text('₺$t'),
                          ),
                        ),
                        if (t != 1000) const SizedBox(width: Gaps.sm),
                      ],
                    ],
                  ),
                ],
              ),
            );
          },
        );
  }
}

class _UpcomingEvents extends ConsumerWidget {
  const _UpcomingEvents();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(eventsProvider).when(
          loading: _loadingCard,
          error: (e, _) => _errorCard(e, () => ref.invalidate(eventsProvider)),
          data: (l) {
            if (l.isEmpty) return const AppCard(child: Text('Yaklaşan etkinlik yok.'));
            final sorted = [...l]..sort((a, b) => a.startsAt.compareTo(b.startsAt));
            return Column(
              children: [
                for (final e in sorted.take(2))
                  AppCard(
                    onTap: () => context.go(Routes.events),
                    child: Row(
                      children: [
                        DateBadge(date: e.startsAt),
                        const SizedBox(width: Gaps.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(e.title, style: Theme.of(context).textTheme.titleMedium),
                              InfoRow(
                                icon: Icons.schedule,
                                text: '${weekdayTr(e.startsAt)}, ${formatTimeTr(e.startsAt)}',
                              ),
                              InfoRow(icon: Icons.place_outlined, text: e.location),
                              const SizedBox(height: 4),
                              StatusChip(statusLabel(e), color: statusColor(e)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            );
          },
        );
  }
}

class _LatestNews extends ConsumerWidget {
  const _LatestNews();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(newsProvider).when(
          loading: _loadingCard,
          error: (e, _) => _errorCard(e, () => ref.invalidate(newsProvider)),
          data: (l) {
            if (l.isEmpty) return const AppCard(child: Text('Henüz haber yok.'));
            return AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < l.length && i < 3; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    ListTile(
                      onTap: () => context.go(Routes.news),
                      title: Text(l[i].title, maxLines: 2, overflow: TextOverflow.ellipsis),
                      subtitle: Text(formatDateTr(l[i].publishedAt)),
                      trailing: const Icon(Icons.chevron_right, color: AppTheme.muted),
                    ),
                  ],
                ],
              ),
            );
          },
        );
  }
}
