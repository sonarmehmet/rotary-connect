import 'package:flutter_test/flutter_test.dart';
import 'package:rotary_mobile/data/app_exception.dart';
import 'package:rotary_mobile/data/models.dart';
import 'package:rotary_mobile/data/repository.dart';

void main() {
  test('üyelik talebi: yok → bekliyor; ikinci talep reddedilir', () async {
    final repo = FakeAppRepository();
    final first = await repo.myMembership();
    expect(first.status, MembershipStatus.none);
    expect(first.canRequest, isTrue);

    await repo.requestMembership();
    final pending = await repo.myMembership();
    expect(pending.status, MembershipStatus.pending);
    expect(pending.canRequest, isFalse);

    expect(
      repo.requestMembership(),
      throwsA(isA<AppException>().having((e) => e.reason, 'reason', 'already_requested')),
    );
  });

  test('istifa eden ve askıdaki üye yeniden talep edebilir; aktif ve bekleyen edemez', () {
    expect(const MembershipInfo(status: MembershipStatus.resigned).canRequest, isTrue);
    expect(const MembershipInfo(status: MembershipStatus.suspended).canRequest, isTrue);
    expect(const MembershipInfo(status: MembershipStatus.active).canRequest, isFalse);
    expect(const MembershipInfo(status: MembershipStatus.pending).canRequest, isFalse);
  });
}
