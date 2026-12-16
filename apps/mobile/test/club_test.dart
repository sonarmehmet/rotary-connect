import 'package:flutter_test/flutter_test.dart';
import 'package:rotary_mobile/data/app_exception.dart';
import 'package:rotary_mobile/data/repository.dart';
import 'package:rotary_mobile/data/spark_calls.dart';

void main() {
  test('kulüp seç, aç ve hataları eşle', () async {
    final repo = FakeAppRepository();
    expect(await repo.myClub(), isNull);
    expect((await repo.clubs()).length, 2);

    final joined = await repo.joinClub('2430-gaziantep-alleben');
    expect(joined.title, 'Alleben Rotary Kulübü');
    expect((await repo.myClub())?.id, joined.id);

    final created = await repo.createClub(districtNo: '2430', city: 'Gaziantep', name: 'Yeni');
    expect(created.id, '2430-gaziantep-yeni');

    await expectLater(
      repo.createClub(districtNo: '2430', city: 'Gaziantep', name: 'Yeni'),
      throwsA(isA<AppException>()),
    );
    await expectLater(repo.createClub(districtNo: 'x', city: 'a', name: 'b'), throwsA(isA<AppException>()));
    expect(errorMessageTr(const AppException('already-exists', reason: 'club_exists')), 'Bu kulüp zaten kayıtlı.');
  });

  test('Spark kulüp kimliği Türkçe karakterleri sadeleştirir (backend slugTr ile aynı)', () {
    expect(SparkCalls.slugTr('Kavaklık'), 'kavaklik');
    expect(SparkCalls.slugTr('Şehitkâmil Merkez'), 'sehitkamil-merkez');
    expect(SparkCalls.slugTr('  İstanbul!! '), 'istanbul');
  });
}
