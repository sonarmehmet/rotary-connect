import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rotary_shared/shared.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/env/app_env.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/app_exception.dart';
import '../../../data/models.dart';
import '../../../data/providers.dart';
import '../../../data/repository.dart';
import '../../../data/validators.dart';
import '../../../shared/widgets/test_data_banner.dart';
import '../../../shared/widgets/ui_kit.dart';
import 'receipt_screen.dart';

/// Bağış akışı: kampanya → tutar → bağışçı bilgisi → onay. Ana sayfadaki hızlı tutar düğmeleri
/// `?amount=250&campaign=<id>` ile bu ekranı önceden doldurur.
class DonateScreen extends ConsumerStatefulWidget {
  const DonateScreen({super.key, this.initialAmount, this.initialCampaignId});

  final String? initialAmount;
  final String? initialCampaignId;

  @override
  ConsumerState<DonateScreen> createState() => _DonateScreenState();
}

class _DonateScreenState extends ConsumerState<DonateScreen> {
  static const _presets = [100, 250, 500, 1000];

  final _form = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _name = TextEditingController();
  final _email = TextEditingController();
  String? _campaignId;
  bool _anonymous = false;
  bool _busy = false;
  // Aynı form oturumunda çift dokunuşu aynı ödemeye bağlar.
  String _clientKey = 'k${DateTime.now().microsecondsSinceEpoch}';

  @override
  void initState() {
    super.initState();
    final a = widget.initialAmount;
    if (a != null && Money.tryParseTr(a) != null) _amount.text = a;
    _campaignId = widget.initialCampaignId;
    final u = ref.read(sessionProvider);
    if (u != null) {
      _name.text = u.name == u.email ? '' : u.name;
      _email.text = u.email;
    }
    _amount.addListener(_onAmountChanged);
  }

  void _onAmountChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _amount.removeListener(_onAmountChanged);
    _amount.dispose();
    _name.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final request = DonationRequest(
        campaignId: _campaignId,
        amount: Money.tryParseTr(_amount.text)!,
        donorName: _name.text.trim(),
        donorEmail: _email.text.trim(),
        anonymous: _anonymous,
        clientKey: _clientKey,
      );
      final campaignTitle = ref
          .read(campaignsProvider)
          .valueOrNull
          ?.where((c) => c.id == _campaignId)
          .map((c) => c.title)
          .firstOrNull;
      final res = await ref.read(repositoryProvider).donate(request);
      if (!mounted) return;
      final url = res.checkoutUrl;
      if (res.pending && url != null) {
        await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      }
      if (!mounted) return;
      final receipt = ReceiptData(
        reference: res.paymentId,
        amount: request.amount,
        donorName: request.donorName,
        anonymous: request.anonymous,
        createdAt: DateTime.now(),
        simulated: res.simulated,
        campaignTitle: campaignTitle,
      );
      final wantsReceipt = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          icon: Icon(
            res.succeeded ? Icons.check_circle : Icons.hourglass_top,
            size: 44,
            color: res.succeeded ? AppTheme.success : AppTheme.warning,
          ),
          title: Text(res.succeeded ? 'Teşekkürler!' : 'Ödeme bekleniyor'),
          content: Text(res.succeeded
              ? (res.simulated ? 'Bu bir SİMÜLASYON bağışıdır; gerçek tahsilat yapılmadı.' : 'Bağışınız alındı.')
              : (url != null
                  ? 'Ödeme sayfası açıldı. Ödeme tamamlanınca bağışınız onaylanır ve bildirim alırsınız.'
                  : 'Bağışınız kaydedildi; ödeme sonucu bekleniyor. Simülasyon modunda sonuç yönetici tarafından verilir.')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Tamam')),
            if (res.succeeded)
              FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Makbuzu gör')),
          ],
        ),
      );
      if (wantsReceipt == true && mounted) {
        context.push(Routes.receipt, extra: receipt);
      }
      if (res.succeeded || res.pending) {
        _amount.clear();
        _clientKey = 'k${DateTime.now().microsecondsSinceEpoch}';
        ref.invalidate(campaignsProvider);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(errorMessageTr(e, fallback: 'Bağış başlatılamadı. Tekrar deneyin.'))),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final campaigns = ref.watch(campaignsProvider);
    final total = Money.tryParseTr(_amount.text);

    return Scaffold(
      appBar: AppBar(title: const Text('Bağış Yap')),
      body: Column(children: [
        const TestDataBanner(),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(Gaps.md),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const SectionHeader(title: 'Kampanya'),
              _CampaignOption(
                title: 'Genel bağış',
                subtitle: 'Kulübün hizmet projelerinde kullanılır.',
                selected: _campaignId == null,
                onTap: () => setState(() => _campaignId = null),
              ),
              campaigns.when(
                loading: () => const Padding(
                  padding: EdgeInsets.symmetric(vertical: Gaps.sm),
                  child: LinearProgressIndicator(),
                ),
                error: (e, _) => AppCard(
                  child: Row(children: [
                    Expanded(child: Text(errorMessageTr(e), style: const TextStyle(color: AppTheme.muted))),
                    TextButton(onPressed: () => ref.invalidate(campaignsProvider), child: const Text('Yeniden dene')),
                  ]),
                ),
                data: (list) => Column(children: [
                  for (final c in list.where((c) => c.active))
                    _CampaignOption(
                      title: c.title,
                      subtitle: c.description,
                      progress: c.progress,
                      amounts: '${c.verifiedTotal.format()} / ${c.goal.format()}',
                      selected: _campaignId == c.id,
                      onTap: () => setState(() => _campaignId = c.id),
                    ),
                ]),
              ),
              const SectionHeader(title: 'Bağış türü'),
              SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment<bool>(value: false, label: Text('Tek seferlik')),
                  ButtonSegment<bool>(value: true, enabled: false, label: Text('Aylık (yakında)')),
                ],
                selected: const {false},
                onSelectionChanged: (_) {},
              ),
              Form(
                key: _form,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const SectionHeader(title: 'Tutar'),
                  Row(children: [
                    for (final t in _presets) ...[
                      Expanded(
                        child: _AmountChip(
                          label: '$t ₺',
                          selected: _amount.text.trim() == '$t',
                          onTap: () => _amount.text = '$t',
                        ),
                      ),
                      if (t != _presets.last) const SizedBox(width: Gaps.sm),
                    ],
                  ]),
                  const SizedBox(height: Gaps.md),
                  TextFormField(
                    controller: _amount,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Tutar (₺)', helperText: 'En az 10 ₺'),
                    validator: (v) => Validators.amount(v),
                  ),
                  const SectionHeader(title: 'Bağışçı bilgileri'),
                  TextFormField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(labelText: 'Ad Soyad'),
                    validator: (v) => Validators.required(v, 'Ad soyad'),
                  ),
                  const SizedBox(height: Gaps.md),
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'E-posta'),
                    validator: Validators.email,
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    activeColor: AppTheme.navy,
                    title: const Text('Bağışım anonim görünsün'),
                    value: _anonymous,
                    onChanged: (v) => setState(() => _anonymous = v),
                  ),
                ]),
              ),
              const SizedBox(height: Gaps.sm),
              AppCard(
                color: AppTheme.navy.withValues(alpha: 0.05),
                borderColor: Colors.transparent,
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Icon(Icons.lock_outline, size: 20, color: AppTheme.navy),
                  const SizedBox(width: Gaps.sm),
                  Expanded(
                    child: Text(
                      AppEnv.isSimulation
                          ? 'Simülasyon modu: gerçek tahsilat yapılmaz, kart bilgisi alınmaz.'
                          : 'Ödemeniz güvenli ödeme sayfasında tamamlanır. Kart bilgileriniz uygulamada saklanmaz.',
                      style: const TextStyle(fontSize: 13, height: 1.4),
                    ),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      ]),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(Gaps.md, Gaps.sm, Gaps.md, Gaps.md),
        decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: AppTheme.line))),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            const Text('Bağış tutarı', style: TextStyle(color: AppTheme.muted)),
            const Spacer(),
            Text(
              total == null || total.minor <= 0 ? '—' : total.format(),
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18, color: AppTheme.navy),
            ),
          ]),
          const SizedBox(height: Gaps.sm),
          FilledButton(
            onPressed: _busy ? null : _submit,
            style: FilledButton.styleFrom(backgroundColor: AppTheme.gold, foregroundColor: AppTheme.navy),
            child: Text(_busy ? 'İşleniyor…' : 'Bağış Yap'),
          ),
        ]),
      ),
    );
  }
}

class _AmountChip extends StatelessWidget {
  const _AmountChip({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? AppTheme.navy : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: selected ? AppTheme.navy : const Color(0xFF8C97B0), width: 1.5),
          ),
          child: ExcludeSemantics(
            child: Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : AppTheme.navy,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CampaignOption extends StatelessWidget {
  const _CampaignOption({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
    this.progress,
    this.amounts,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;
  final double? progress;
  final String? amounts;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      borderColor: selected ? AppTheme.gold : AppTheme.line,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
          Icon(
            selected ? Icons.radio_button_checked : Icons.radio_button_off,
            color: selected ? AppTheme.navy : AppTheme.muted,
          ),
        ]),
        if (subtitle.isNotEmpty) ...[
          const SizedBox(height: Gaps.xs),
          Text(subtitle, style: const TextStyle(color: AppTheme.muted, fontSize: 13)),
        ],
        if (progress != null) ...[
          const SizedBox(height: Gaps.sm),
          GoldProgress(value: progress!),
          if (amounts != null) ...[
            const SizedBox(height: 4),
            Text(amounts!, style: const TextStyle(fontSize: 12, color: AppTheme.muted)),
          ],
        ],
      ]),
    );
  }
}
