import 'package:rotary_shared/shared.dart';
import 'package:test/test.dart';

void main() {
  group('PaymentStatus', () {
    test('geçerli geçişler', () {
      expect(PaymentStatus.created.canTransitionTo(PaymentStatus.pending), isTrue);
      expect(PaymentStatus.pending.canTransitionTo(PaymentStatus.succeeded), isTrue);
      expect(PaymentStatus.succeeded.canTransitionTo(PaymentStatus.refunded), isTrue);
    });

    test('geçersiz geçişler reddedilir', () {
      expect(PaymentStatus.created.canTransitionTo(PaymentStatus.succeeded), isFalse);
      expect(PaymentStatus.failed.canTransitionTo(PaymentStatus.succeeded), isFalse);
      expect(PaymentStatus.refunded.canTransitionTo(PaymentStatus.succeeded), isFalse);
    });

    test('yalnızca doğrulanmış ödemeler tahsilat sayılır', () {
      expect(PaymentStatus.pending.countsAsCollected, isFalse);
      expect(PaymentStatus.succeeded.countsAsCollected, isTrue);
      expect(PaymentStatus.refunded.countsAsCollected, isFalse);
    });

    test('tryParse bilinmeyen değerde null döner', () {
      expect(PaymentStatus.tryParse('partially_refunded'),
          PaymentStatus.partiallyRefunded);
      expect(PaymentStatus.tryParse('nope'), isNull);
    });
  });

  group('AppRole izinleri', () {
    test('ziyaretçi aidat göremez ama bağış yapabilir', () {
      expect(AppRole.visitor.can(Permission.viewOwnDues), isFalse);
      expect(AppRole.visitor.can(Permission.donate), isTrue);
    });

    test('içerik yöneticisi finansal işlem yapamaz', () {
      const role = AppRole.contentManager;
      expect(role.can(Permission.manageContent), isTrue);
      expect(role.can(Permission.issueRefund), isFalse);
      expect(role.can(Permission.exportFinancialData), isFalse);
    });

    test('finans yöneticisi iade ve dışa aktarma yapabilir, rol atayamaz', () {
      const role = AppRole.financeManager;
      expect(role.can(Permission.issueRefund), isTrue);
      expect(role.can(Permission.exportFinancialData), isTrue);
      expect(role.can(Permission.manageRoles), isFalse);
    });

    test('yalnızca başkan ve üst yönetici rol yönetebilir', () {
      for (final r in AppRole.values) {
        expect(r.can(Permission.manageRoles), r == AppRole.systemAdmin || r == AppRole.clubPresident);
      }
    });

    test('rütbe sırası: üst yönetici > başkan > sekreter = sayman > üye > kayıtlı > ziyaretçi', () {
      expect(AppRole.systemAdmin.rank, greaterThan(AppRole.honoraryPresident.rank));
      expect(AppRole.honoraryPresident.rank, greaterThan(AppRole.clubPresident.rank));
      expect(AppRole.clubPresident.rank, greaterThan(AppRole.contentManager.rank));
      expect(AppRole.contentManager.rank, AppRole.financeManager.rank);
      expect(AppRole.financeManager.rank, greaterThan(AppRole.clubMember.rank));
      expect(AppRole.clubMember.rank, greaterThan(AppRole.registeredUser.rank));
      expect(AppRole.registeredUser.rank, greaterThan(AppRole.visitor.rank));
    });

    test('rütbe kuralı: başkan yalnızca alt rütbeleri verir, üst yönetici hepsini', () {
      const p = AppRole.clubPresident;
      expect(p.canAssign(AppRole.registeredUser, AppRole.financeManager), isTrue);
      expect(p.canAssign(AppRole.contentManager, AppRole.registeredUser), isTrue);
      expect(p.canAssign(AppRole.registeredUser, AppRole.clubPresident), isFalse);
      expect(p.canAssign(AppRole.registeredUser, AppRole.systemAdmin), isFalse);
      expect(p.canAssign(AppRole.clubPresident, AppRole.contentManager), isFalse);
      expect(AppRole.systemAdmin.canAssign(AppRole.registeredUser, AppRole.clubPresident), isTrue);
      expect(AppRole.contentManager.canAssign(AppRole.registeredUser, AppRole.registeredUser), isFalse);
      expect(p.canAssign(AppRole.registeredUser, AppRole.honoraryPresident), isTrue); // onur rütbesini başkan verir
      expect(p.canAssign(AppRole.honoraryPresident, AppRole.registeredUser), isTrue);
      expect(AppRole.honoraryPresident.can(Permission.manageRoles), isFalse);
      expect(AppRole.honoraryPresident.canAssign(AppRole.registeredUser, AppRole.registeredUser), isFalse);
      expect(p.assignableRoles, [
        AppRole.registeredUser,
        AppRole.contentManager,
        AppRole.financeManager,
        AppRole.honoraryPresident,
      ]);
    });

    test('bilinmeyen rol ziyaretçiye düşer', () {
      expect(AppRole.fromWire('hacker'), AppRole.visitor);
      expect(AppRole.fromWire('club_member'), AppRole.clubMember);
    });
  });
}
