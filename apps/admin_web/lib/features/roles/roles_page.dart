import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rotary_shared/shared.dart';

import '../../core/admin_exception.dart';
import '../../core/labels.dart';
import '../../core/role_provider.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../ui/admin_table.dart';
import '../../ui/form_kit.dart';
import '../../ui/page_frame.dart';

/// Rol ve izinler: kullanıcıya rol atama (`assignRole`, yalnızca sistem
/// yöneticisi). "Kulüp üyesi" rolü üyelik onayıyla verilir; buradan atanmaz.
class RolesPage extends ConsumerWidget {
  const RolesPage({super.key});

  /// Rütbe düzeni, üstten alta (sekreter ve sayman aynı düzey). Kulüp üyeliği onayla gelir.
  static const List<(AppRole, String)> ladder = [
    (AppRole.systemAdmin, 'Bölge / üst yönetici: her rütbeyi verir, başkan atar'),
    (AppRole.honoraryPresident, 'Onursal başkan: onur rütbesi (üye yetkisi); başkan verir'),
    (AppRole.clubPresident, 'Başkan: kendinden alt rütbeleri ve onursal başkanlığı verir, üyelik onaylar'),
    (AppRole.contentManager, 'Sekreter: etkinlik, haber, proje, duyuru'),
    (AppRole.financeManager, 'Sayman: aidat, ödeme, iade, rapor'),
    (AppRole.clubMember, 'Kulüp üyesi (üyelik onayıyla)'),
    (AppRole.registeredUser, 'Kayıtlı kullanıcı'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canManage = ref.watch(adminRoleProvider).can(Permission.manageRoles);
    final async = ref.watch(usersProvider);
    return AdminPageFrame(
      title: 'Rol ve İzinler',
      subtitle: 'Rol değişiklikleri denetim kaydına yazılır. Kulüp üyesi rolü '
          'üyelik onayıyla verilir.',
      child: Column(children: [
        const _RankLadder(),
        const SizedBox(height: 16),
        Expanded(child: _table(context, ref, async, canManage)),
      ]),
    );
  }

  Widget _table(BuildContext context, WidgetRef ref, AsyncValue<List<AppUserRow>> async, bool canManage) {
    return AsyncBody<List<AppUserRow>>(
        value: async,
        onRetry: () => ref.invalidate(usersProvider),
        builder: (rows) => AdminTable<AppUserRow>(
          rows: rows,
          emptyMessage: 'Kullanıcı yok.',
          searchText: (u) => '${u.name} ${u.role.labelTr} ${u.title}',
          onRowTap: canManage
              ? (u) => showDialog<bool>(
                    context: context,
                    builder: (_) => AssignRoleDialog(user: u),
                  )
              : null,
          filters: [
            TableFilter<AppUserRow>(
              label: 'Rol',
              options: [
                for (final r in AppRole.values)
                  if (r != AppRole.visitor)
                    FilterOption<AppUserRow>(r.labelTr, (u) => u.role == r),
              ],
            ),
          ],
          columns: [
            AdminColumn<AppUserRow>(
              label: 'Ad',
              text: (u) => u.name,
              compare: (a, b) => a.name.compareTo(b.name),
            ),
            AdminColumn<AppUserRow>(label: 'Rol', text: (u) => u.role.labelTr),
            AdminColumn<AppUserRow>(label: 'Unvan', text: (u) => u.title.isEmpty ? '—' : u.title),
          ],
        ),
    );
  }
}

class _RankLadder extends StatelessWidget {
  const _RankLadder();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Rütbe düzeni (üstten alta)', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          for (final (role, text) in RolesPage.ladder)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(children: [
                SizedBox(width: 28, child: Text('${role.rank}', style: const TextStyle(color: Color(0xFF6B7280)))),
                SizedBox(width: 190, child: Text(role.labelTr, style: const TextStyle(fontWeight: FontWeight.w600))),
                Expanded(child: Text(text)),
              ]),
            ),
          const SizedBox(height: 4),
          const Text('Bir rütbeyi yalnızca kendinden daha alt rütbedeki yönetici verebilir; üst yönetici hepsini verir.',
              style: TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
        ]),
      ),
    );
  }
}

class AssignRoleDialog extends ConsumerStatefulWidget {
  const AssignRoleDialog({super.key, required this.user});

  final AppUserRow user;

  @override
  ConsumerState<AssignRoleDialog> createState() => _AssignRoleDialogState();
}

class _AssignRoleDialogState extends ConsumerState<AssignRoleDialog> {
  late AppRole _role;
  late final TextEditingController _title;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: widget.user.title);
    final current = widget.user.role;
    final options = ref.read(adminRoleProvider).assignableRoles;
    _role = options.contains(current) ? current : (options.isNotEmpty ? options.first : AppRole.registeredUser);
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final repo = ref.read(adminRepositoryProvider);
      if (_role != widget.user.role) await repo.assignRole(widget.user.id, _role);
      if (_title.text.trim() != widget.user.title) await repo.setUserTitle(widget.user.id, _title.text);
      ref
        ..invalidate(usersProvider)
        ..invalidate(auditLogsProvider);
      if (mounted) {
        Navigator.of(context).pop(true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Rol güncellendi.')),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = errorMessageTr(e);
        });
      }
    }
  }

  /// Oturumdaki yöneticinin verebileceği rütbeler (rütbe kuralı: kendinden alt; üst yönetici hepsi).
  List<AppRole> _options() {
    final actor = ref.read(adminRoleProvider);
    return [
      for (final r in actor.assignableRoles)
        if (actor.canAssign(widget.user.role, r)) r,
    ];
  }

  @override
  Widget build(BuildContext context) {
    return DialogShell(
      title: 'Rol ve unvan',
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: Text(_saving ? 'Kaydediliyor…' : 'Kaydet'),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          fieldPad(Text('${widget.user.name} • Mevcut rol: ${widget.user.role.labelTr}')),
          fieldPad(
            EnumDropdown<AppRole>(
              label: 'Yeni rol',
              value: _role,
              values: _options(),
              labelOf: (r) => r.labelTr,
              onChanged: (r) => setState(() => _role = r),
            ),
          ),
          fieldPad(
            TextField(
              controller: _title,
              maxLength: 40,
              decoration: const InputDecoration(
                labelText: 'Unvan (isteğe bağlı)',
                hintText: 'örn. Protokol Sorumlusu',
                border: OutlineInputBorder(),
              ),
            ),
          ),
          if (_error != null)
            Text(
              _error!,
              style: const TextStyle(color: Color(BrandColors.error)),
            ),
        ],
      ),
    );
  }
}
