import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rotary_shared/shared.dart';

import '../../../core/labels/role_labels.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/app_exception.dart';
import '../../../data/models.dart';
import '../../../data/providers.dart';
import '../../../data/repository.dart';
import '../../../shared/widgets/async_view.dart';
import '../../../shared/widgets/test_data_banner.dart';
import '../../../shared/widgets/ui_kit.dart';

/// Kulüp üyeliği: talep gönder → yönetici onayı → aktif üyelik. Yetki (aidat, üye etkinlikleri)
/// yalnızca yönetici onayından sonra gelir; bu ekran yalnızca durumu gösterir ve talebi açar.
class MembershipScreen extends ConsumerStatefulWidget {
  const MembershipScreen({super.key});

  @override
  ConsumerState<MembershipScreen> createState() => _MembershipScreenState();
}

class _MembershipScreenState extends ConsumerState<MembershipScreen> {
  bool _busy = false;

  Future<void> _request() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref.read(repositoryProvider).requestMembership();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Üyelik talebiniz alındı. Yönetici onayı bekleniyor.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(errorMessageTr(e, fallback: 'Talep gönderilemedi. Lütfen tekrar deneyin.'))),
        );
      }
    } finally {
      if (mounted) {
        ref.invalidate(membershipProvider);
        setState(() => _busy = false);
      }
    }
  }

  /// Onaylanmış üyenin yeni rolünü (oturum belirteci) yeniler.
  Future<void> _refreshRole() async {
    await ref.read(sessionProvider.notifier).restore();
    if (mounted) ref.invalidate(membershipProvider);
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(sessionProvider);
    final role = ref.watch(currentRoleProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Kulüp Üyeliği')),
      body: Column(children: [
        const TestDataBanner(),
        Expanded(
          child: user == null
              ? _SignedOut(onLogin: () => context.go(Routes.login))
              : AsyncView<MembershipInfo>(
                  value: ref.watch(membershipProvider),
                  isEmpty: (_) => false,
                  onRetry: () => ref.invalidate(membershipProvider),
                  builder: (m) => ListView(padding: const EdgeInsets.all(Gaps.md), children: [
                    _StatusCard(info: m),
                    if (m.status == MembershipStatus.pending) const _Steps(current: 1),
                    if (m.status == MembershipStatus.active && role != AppRole.clubMember && !role.isStaff)
                      AppCard(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Text(
                            'Üyeliğiniz onaylandı. Yeni yetkilerin görünmesi için aşağıdaki düğmeye dokunun.',
                            style: TextStyle(height: 1.4),
                          ),
                          const SizedBox(height: Gaps.sm),
                          OutlinedButton(onPressed: _refreshRole, child: const Text('Yetkilerimi yenile')),
                        ]),
                      ),
                    if (m.canRequest) ...[
                      const SectionHeader(title: 'Üyelik ile neler gelir?'),
                      const _Benefit(Icons.receipt_long_outlined, 'Aidatlarınızı uygulamadan görür ve ödersiniz.'),
                      const _Benefit(Icons.event_available_outlined, 'Üyelere özel etkinliklere kayıt olursunuz.'),
                      const _Benefit(Icons.campaign_outlined, 'Kulüp duyurularını ve bildirimlerini alırsınız.'),
                      const SizedBox(height: Gaps.md),
                      FilledButton(
                        onPressed: _busy ? null : _request,
                        child: Text(_busy ? 'Gönderiliyor…' : 'Üyelik talebi gönder'),
                      ),
                      const SizedBox(height: Gaps.sm),
                      const Text(
                        'Talebiniz kulüp yönetimi tarafından incelenir; onaylanana kadar üyelik yetkisi verilmez.',
                        style: TextStyle(color: AppTheme.muted, fontSize: 12, height: 1.4),
                      ),
                    ],
                  ]),
                ),
        ),
      ]),
    );
  }
}

extension on AppRole {
  /// Yönetici roller (içerik/finans/sistem) üyelik onayından sonra da rolünü korur.
  bool get isStaff =>
      this == AppRole.contentManager || this == AppRole.financeManager || this == AppRole.clubPresident || this == AppRole.systemAdmin;
}

class _SignedOut extends StatelessWidget {
  const _SignedOut({required this.onLogin});
  final VoidCallback onLogin;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(Gaps.lg),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const IconDisc(Icons.lock_outline, size: 64),
            const SizedBox(height: Gaps.md),
            const Text(
              'Üyelik talebi için önce giriş yapın veya kayıt olun.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.muted),
            ),
            const SizedBox(height: Gaps.md),
            FilledButton(onPressed: onLogin, child: const Text('Giriş Yap')),
          ]),
        ),
      );
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.info});
  final MembershipInfo info;

  @override
  Widget build(BuildContext context) {
    final (IconData icon, Color color, String title, String body) = switch (info.status) {
      MembershipStatus.none => (
          Icons.how_to_reg_outlined,
          AppTheme.navy,
          'Henüz üye değilsiniz',
          'Kulübe üye olmak için talep gönderebilirsiniz.',
        ),
      MembershipStatus.pending => (
          Icons.hourglass_top,
          AppTheme.warning,
          'Talebiniz inceleniyor',
          'Yönetici onayından sonra üyeliğiniz aktif olur ve bildirim alırsınız.',
        ),
      MembershipStatus.active => (
          Icons.verified_outlined,
          AppTheme.success,
          'Aktif kulüp üyesisiniz',
          info.memberNo == null ? 'Hoş geldiniz.' : 'Üye numaranız: ${info.memberNo}',
        ),
      MembershipStatus.suspended => (
          Icons.pause_circle_outline,
          AppTheme.warning,
          'Üyeliğiniz askıda',
          'Ayrıntı için kulüp yönetimiyle iletişime geçin. Yeniden talep gönderebilirsiniz.',
        ),
      MembershipStatus.resigned => (
          Icons.logout,
          AppTheme.muted,
          'Üyelikten ayrıldınız',
          'İsterseniz yeniden üyelik talebi gönderebilirsiniz.',
        ),
    };
    return AppCard(
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        IconDisc(icon, size: 48, color: color),
        const SizedBox(width: Gaps.md),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(body, style: const TextStyle(color: AppTheme.muted, height: 1.4)),
            const SizedBox(height: Gaps.sm),
            StatusChip(membershipLabelTr(info.status), color: color),
          ]),
        ),
      ]),
    );
  }
}

class _Steps extends StatelessWidget {
  const _Steps({required this.current});

  /// 0 = talep, 1 = onay bekleniyor, 2 = aktif.
  final int current;

  @override
  Widget build(BuildContext context) {
    const labels = ['Talep gönderildi', 'Yönetici onayı', 'Üyelik aktif'];
    return AppCard(
      child: Column(children: [
        for (var i = 0; i < labels.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(children: [
              Icon(
                i < current ? Icons.check_circle : (i == current ? Icons.radio_button_checked : Icons.radio_button_unchecked),
                color: i <= current ? AppTheme.navy : AppTheme.muted,
              ),
              const SizedBox(width: Gaps.md),
              Text(
                labels[i],
                style: TextStyle(
                  fontWeight: i == current ? FontWeight.w700 : FontWeight.w500,
                  color: i <= current ? AppTheme.ink : AppTheme.muted,
                ),
              ),
            ]),
          ),
      ]),
    );
  }
}

class _Benefit extends StatelessWidget {
  const _Benefit(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          IconDisc(icon, size: 36),
          const SizedBox(width: Gaps.md),
          Expanded(child: Padding(padding: const EdgeInsets.only(top: 8), child: Text(text, style: const TextStyle(height: 1.4)))),
        ]),
      );
}
