import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rotary_shared/shared.dart';

import '../../../core/labels/role_labels.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models.dart';
import '../../../data/providers.dart';
import '../../../data/repository.dart';
import '../../../shared/widgets/brand_logo.dart';
import '../../../shared/widgets/test_data_banner.dart';
import '../../../shared/widgets/ui_kit.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(sessionProvider);
    final role = ref.watch(currentRoleProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Profilim')),
      body: Column(children: [
        const TestDataBanner(),
        Expanded(
          child: ListView(padding: const EdgeInsets.all(Gaps.md), children: [
            if (user == null)
              const _Visitor()
            else ...[
              _Header(user: user, role: role),
              const _ClubTile(),
              const _MembershipTile(),
              const SectionHeader(title: 'Hesabım'),
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(children: [
                  if (role.can(Permission.viewOwnDues)) ...[
                    _MenuTile(
                      icon: Icons.receipt_long_outlined,
                      title: 'Aidat ve Ödemelerim',
                      onTap: () => context.go(Routes.dues),
                    ),
                    const Divider(height: 1),
                  ],
                  if (role.rank >= AppRole.clubMember.rank) ...[
                    _MenuTile(
                      icon: Icons.groups_2_outlined,
                      title: 'Üye rehberi',
                      onTap: () => context.go(Routes.directory),
                    ),
                    const Divider(height: 1),
                  ],
                  _MenuTile(
                    icon: Icons.volunteer_activism_outlined,
                    title: 'Bağışlarım',
                    onTap: () => context.go(Routes.myDonations),
                  ),
                  const Divider(height: 1),
                  _MenuTile(
                    icon: Icons.notifications_outlined,
                    title: 'Bildirimlerim',
                    onTap: () => context.go(Routes.notifications),
                  ),
                  const Divider(height: 1),
                  _MenuTile(
                    icon: Icons.tune,
                    title: 'Bildirim tercihleri',
                    onTap: () => context.go(Routes.notificationSettings),
                  ),
                  const Divider(height: 1),
                  _MenuTile(
                    icon: Icons.newspaper_outlined,
                    title: 'Haberler ve Duyurular',
                    onTap: () => context.go(Routes.news),
                  ),
                ]),
              ),
              const SectionHeader(title: 'Gizlilik'),
              AppCard(
                padding: EdgeInsets.zero,
                child: _MenuTile(
                  icon: Icons.delete_outline,
                  iconColor: AppTheme.danger,
                  title: 'Hesabımı ve verilerimi sil (KVKK)',
                  subtitle: 'Talep alınır; yasal saklama yükümlülüğü olan mali kayıtlar silinmez.',
                  onTap: () => _requestDeletion(context, ref),
                ),
              ),
              const SizedBox(height: Gaps.sm),
              OutlinedButton.icon(
                onPressed: () async {
                  await ref.read(sessionProvider.notifier).signOut();
                  if (context.mounted) context.go(Routes.home);
                },
                icon: const Icon(Icons.logout),
                label: const Text('Çıkış yap'),
              ),
            ],
          ]),
        ),
      ]),
    );
  }
}

class _Visitor extends StatelessWidget {
  const _Visitor();

  @override
  Widget build(BuildContext context) => AppCard(
        padding: const EdgeInsets.all(Gaps.lg),
        child: Column(children: [
          const BrandLogo(size: 64),
          const SizedBox(height: Gaps.md),
          Text('Rotary Connect\'e hoş geldiniz', style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
          const SizedBox(height: Gaps.sm),
          const Text(
            'Giriş yaparak etkinliklere kayıt olabilir, bağışlarınızı ve üyelik durumunuzu takip edebilirsiniz.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppTheme.muted, height: 1.4),
          ),
          const SizedBox(height: Gaps.lg),
          FilledButton(onPressed: () => context.go(Routes.login), child: const Text('Giriş Yap')),
          const SizedBox(height: Gaps.sm),
          OutlinedButton(onPressed: () => context.go(Routes.register), child: const Text('Kayıt Ol')),
        ]),
      );
}

class _Header extends StatelessWidget {
  const _Header({required this.user, required this.role});
  final UserProfile user;
  final AppRole role;

  String get _initials {
    final parts = user.name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    final first = parts.first.substring(0, 1);
    final last = parts.length > 1 ? parts.last.substring(0, 1) : '';
    return (first + last).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(Gaps.md),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppTheme.navyDark, AppTheme.royal],
        ),
        borderRadius: BorderRadius.circular(AppTheme.radius),
      ),
      child: Row(children: [
        CircleAvatar(
          radius: 30,
          backgroundColor: AppTheme.gold,
          child: Text(_initials, style: const TextStyle(color: AppTheme.navy, fontSize: 20, fontWeight: FontWeight.w800)),
        ),
        const SizedBox(width: Gaps.md),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(user.name, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
            Text(user.email, style: const TextStyle(color: Color(0xFFD5DEF2), fontSize: 13)),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(20)),
              child: Text(roleLabelTr(role), style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
            ),
          ]),
        ),
      ]),
    );
  }
}

/// Üyelik durumu kısayolu: üye değilse başvuru çağrısı, bekliyorsa durum, aktifse üye numarası.
class _ClubTile extends ConsumerWidget {
  const _ClubTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final club = ref.watch(myClubProvider).valueOrNull;
    return AppCard(
      onTap: () => context.go(Routes.club),
      child: Row(children: [
        const IconDisc(Icons.groups_outlined, size: 44, color: AppTheme.navy),
        const SizedBox(width: Gaps.md),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(club?.title ?? 'Kulübünüzü seçin', style: Theme.of(context).textTheme.titleMedium),
            Text(club?.subtitle ?? 'Mevcut bir kulübe katılın veya yenisini açın',
                style: const TextStyle(color: AppTheme.muted, fontSize: 13)),
          ]),
        ),
        const Icon(Icons.chevron_right, color: AppTheme.muted),
      ]),
    );
  }
}

class _MembershipTile extends ConsumerWidget {
  const _MembershipTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = ref.watch(membershipProvider).valueOrNull ?? const MembershipInfo();
    final (String title, String subtitle, Color color) = switch (m.status) {
      MembershipStatus.active => (
          'Kulüp üyeliği',
          m.memberNo == null ? 'Aktif üye' : 'Aktif üye · No: ${m.memberNo}',
          AppTheme.success,
        ),
      MembershipStatus.pending => ('Üyelik talebiniz inceleniyor', 'Yönetici onayı bekleniyor', AppTheme.warning),
      MembershipStatus.suspended => ('Üyeliğiniz askıda', 'Ayrıntı için dokunun', AppTheme.warning),
      _ => ('Kulüp üyeliği başvurusu', 'Üye olmak için talep gönderin', AppTheme.navy),
    };
    return AppCard(
      onTap: () => context.go(Routes.membership),
      child: Row(children: [
        IconDisc(Icons.verified_user_outlined, size: 44, color: color),
        const SizedBox(width: Gaps.md),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            Text(subtitle, style: const TextStyle(color: AppTheme.muted, fontSize: 13)),
          ]),
        ),
        const Icon(Icons.chevron_right, color: AppTheme.muted),
      ]),
    );
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({required this.icon, required this.title, required this.onTap, this.subtitle, this.iconColor = AppTheme.navy});
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  final Color iconColor;

  @override
  Widget build(BuildContext context) => ListTile(
        minVerticalPadding: 12,
        leading: IconDisc(icon, size: 40, color: iconColor),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: subtitle == null ? null : Text(subtitle!, style: const TextStyle(fontSize: 12)),
        trailing: const Icon(Icons.chevron_right, color: AppTheme.muted),
        onTap: onTap,
      );
}

Future<void> _requestDeletion(BuildContext context, WidgetRef ref) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (_) => AlertDialog(
      title: const Text('Hesabı sil'),
      content: const Text('Hesabınız ve kişisel verileriniz silinir. Yasal saklama gereken mali kayıtlar kimliksizleştirilerek tutulur. Devam edilsin mi?'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
          child: const Text('Talep et'),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  final blockers = await ref.read(repositoryProvider).requestAccountDeletion();
  if (!context.mounted) return;
  const labels = {
    'pending_payments': 'Tamamlanmamış ödemeniz var',
    'outstanding_dues': 'Ödenmemiş aidat borcunuz var',
    'future_event_registrations': 'Gelecek bir etkinlik kaydınız var',
  };
  await showDialog<void>(
    context: context,
    builder: (_) => AlertDialog(
      title: Text(blockers.isEmpty ? 'Talep alındı' : 'Şu an silinemez'),
      content: Text(blockers.isEmpty
          ? 'Silme talebiniz alındı; işlem kısa süre içinde tamamlanır.'
          : blockers.map((b) => '• ${labels[b] ?? b}').join('\n')),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Tamam'))],
    ),
  );
}
