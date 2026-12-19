/// Uygulama rolleri. Kaynak doğruluk: Firebase Auth custom claim `role`.
/// Arayüzdeki kontroller yalnızca kullanıcı deneyimi içindir; asıl yetki
/// kontrolü backend (Functions + Firestore kuralları) tarafında yapılır.
enum AppRole {
  visitor('visitor'),
  registeredUser('registered_user'),
  clubMember('club_member'),
  contentManager('content_manager'),
  financeManager('finance_manager'),
  clubPresident('club_president'),
  honoraryPresident('honorary_president'),
  systemAdmin('system_admin');

  const AppRole(this.wireName);
  final String wireName;

  /// Rütbe sırası (yüksek = üst); functions/src/lib/roles.ts `ROLE_RANK` ile aynı değerler.
  /// Sekreter ve sayman aynı düzeydedir. `systemAdmin` bölge/üst yönetici düzeyidir.
  int get rank => switch (this) {
        AppRole.visitor => 0,
        AppRole.registeredUser => 10,
        AppRole.clubMember => 20,
        AppRole.contentManager => 40,
        AppRole.financeManager => 40,
        AppRole.clubPresident => 70,
        AppRole.honoraryPresident => 80,
        AppRole.systemAdmin => 100,
      };

  /// Rütbe kuralı (backend `canAssignRole` ile aynı): üst yönetici her rütbeyi verir; başkan yalnızca kendinden
  /// ALT rütbeleri verir ve kendi rütbesindeki/üstündeki birinin rolünü değiştiremez.
  bool canAssign(AppRole targetCurrent, AppRole newRole) {
    if (this == AppRole.systemAdmin) return true;
    if (this == AppRole.clubPresident) {
      // İstisna: onursal başkan yalnızca ONUR rütbesidir (üye yetkisi); onu da başkan verir/geri alır.
      bool ok(AppRole r) => r.rank < rank || r == AppRole.honoraryPresident;
      return ok(newRole) && ok(targetCurrent);
    }
    return false;
  }

  /// Bu rolün elle atayabileceği roller (kulüp üyeliği onayla gelir; ziyaretçi atanmaz).
  List<AppRole> get assignableRoles => [
        for (final r in const [
          AppRole.registeredUser,
          AppRole.contentManager,
          AppRole.financeManager,
          AppRole.honoraryPresident,
          AppRole.clubPresident,
          AppRole.systemAdmin,
        ])
          if (canAssign(AppRole.registeredUser, r)) r,
      ];

  static AppRole fromWire(String? value) {
    for (final r in AppRole.values) {
      if (r.wireName == value) return r;
    }
    return AppRole.visitor;
  }
}

enum Permission {
  viewPublicContent,
  donate,
  viewOwnProfile,
  viewOwnDonations,
  viewOwnEventRegistrations,
  viewOwnDues,
  manageContent,
  manageEvents,
  manageDuesAndCollections,
  recordManualPayment,
  issueRefund,
  viewFinancialReports,
  exportFinancialData,
  manageRoles,
  manageSettings,
  viewAuditLogs,
}

const Set<Permission> _publicPerms = {
  Permission.viewPublicContent,
  Permission.donate,
};

const Set<Permission> _userPerms = {
  ..._publicPerms,
  Permission.viewOwnProfile,
  Permission.viewOwnDonations,
  Permission.viewOwnEventRegistrations,
};

const Set<Permission> _memberPerms = {
  ..._userPerms,
  Permission.viewOwnDues,
};

/// Rol → izin tablosu. Yönetici roller üye sayılmaz: kendi aidatlarını görmek
/// için ayrıca `club_member` doğrulaması gerekir (Aşama 4'te claim modeli netleşir).
final Map<AppRole, Set<Permission>> rolePermissions = {
  AppRole.visitor: _publicPerms,
  AppRole.registeredUser: _userPerms,
  AppRole.clubMember: _memberPerms,
  AppRole.contentManager: {
    ..._userPerms,
    Permission.manageContent,
    Permission.manageEvents,
  },
  AppRole.financeManager: {
    ..._userPerms,
    Permission.manageDuesAndCollections,
    Permission.recordManualPayment,
    Permission.issueRefund,
    Permission.viewFinancialReports,
    Permission.exportFinancialData,
  },
  // Onursal başkan: yalnızca onur rütbesi; izinleri kulüp üyesiyle aynı (yönetim yetkisi yok).
  AppRole.honoraryPresident: _memberPerms,
  AppRole.clubPresident: {
    ..._memberPerms,
    Permission.manageContent,
    Permission.manageEvents,
    Permission.manageDuesAndCollections,
    Permission.viewFinancialReports,
    Permission.manageRoles,
    Permission.viewAuditLogs,
  },
  AppRole.systemAdmin: {
    ..._memberPerms,
    Permission.manageContent,
    Permission.manageEvents,
    Permission.manageDuesAndCollections,
    Permission.viewFinancialReports,
    Permission.manageRoles,
    Permission.manageSettings,
    Permission.viewAuditLogs,
  },
};

extension AppRolePermissions on AppRole {
  bool can(Permission permission) =>
      rolePermissions[this]?.contains(permission) ?? false;
}
