import 'package:flutter_test/flutter_test.dart';
import 'package:rotary_mobile/data/repository.dart';
import 'package:rotary_shared/shared.dart';

void main() {
  test('üye rehberi: opt-in kapalı başlar, aç/kapa çalışır, rütbe sırası başkan başta', () async {
    final repo = FakeAppRepository();
    expect(await repo.myDirectoryOptIn(), isFalse);
    await repo.setDirectoryOptIn(true);
    expect(await repo.myDirectoryOptIn(), isTrue);
    final list = [...await repo.directory()]..sort((a, b) => b.role.rank.compareTo(a.role.rank));
    expect(list.first.role, AppRole.clubPresident);
    expect(list.last.role, AppRole.clubMember);
  });
}
