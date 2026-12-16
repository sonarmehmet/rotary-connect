import 'package:rotary_shared/shared.dart';

import '../../data/models.dart';

/// Kullanıcıya gösterilen Türkçe rol adları.
String roleLabelTr(AppRole role) => switch (role) {
      AppRole.visitor => 'Ziyaretçi',
      AppRole.registeredUser => 'Kayıtlı kullanıcı',
      AppRole.clubMember => 'Kulüp üyesi',
      AppRole.contentManager => 'Sekreter (içerik yöneticisi)',
      AppRole.financeManager => 'Sayman (mali yönetici)',
      AppRole.systemAdmin => 'Başkan (kulüp yöneticisi)',
    };

String membershipLabelTr(MembershipStatus s) => switch (s) {
      MembershipStatus.none => 'Üye değil',
      MembershipStatus.pending => 'Onay bekliyor',
      MembershipStatus.active => 'Aktif üye',
      MembershipStatus.suspended => 'Askıda',
      MembershipStatus.resigned => 'İstifa etti',
    };
