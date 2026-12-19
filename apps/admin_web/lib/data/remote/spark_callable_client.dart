import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/admin_exception.dart';
import 'callable_client.dart';

/// ÜCRETSİZ (Spark) mod: Cloud Functions yerine aynı callable sözleşmesini doğrudan Firestore yazımlarıyla
/// karşılar; güvenliği Firestore kuralları sağlar (`firebase/firestore.rules`, `sparkMode`; testler `tests/rules`).
/// Kapsam: rol atama, unvan, üyelik onay/sonlandırma, aidat atama (simülasyon). İade, rapor dışa aktarma, manuel ödeme ve duyuru
/// için sunucu gerekir: `spark_unavailable`.
class SparkCallableClient implements CallableClient {
  SparkCallableClient({required this.actorId, FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final String actorId;
  final FirebaseFirestore _db;

  static const _roles = {
    'registered_user', 'club_member', 'content_manager', 'finance_manager', 'club_president', 'honorary_president', 'system_admin',
  };

  @override
  Future<Map<String, Object?>> call(String name, Map<String, Object?> data) async {
    try {
      switch (name) {
        case 'assignDues':
          return await _assignDues(data);
        case 'setUserTitle':
          return await _setTitle('${data['userId']}', '${data['title'] ?? ''}');
        case 'assignRole':
          return await _assignRole('${data['userId']}', '${data['role']}');
        case 'approveMembership':
          return await _approve('${data['memberId']}', '${data['memberNo']}');
        case 'endMembership':
          return await _end('${data['memberId']}', '${data['to']}');
        default:
          throw const AdminException(
            'unimplemented',
            'Bu özellik ücretsiz modda yok (sunucu gerektirir).',
            'spark_unavailable',
          );
      }
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        throw const AdminException(
          'permission-denied',
          'Bu işlem için yetkiniz yok veya ücretsiz mod kapalı.',
          'spark_denied',
        );
      }
      rethrow;
    }
  }

  /// Aktif üyelere aidat borcu (SİMÜLASYON modu): aynı dönem etiketi olan üyeye ikinci kez yazılmaz.
  Future<Map<String, Object?>> _assignDues(Map<String, Object?> d) async {
    final label = '${d['periodLabel'] ?? ''}'.trim();
    final amount = (d['amountMinor'] as num?)?.toInt() ?? 0;
    final dueMs = (d['dueDateMs'] as num?)?.toInt() ?? 0;
    if (label.isEmpty || label.length > 60) throw const AdminException('invalid-argument', 'Dönem etiketi gerekli (en fazla 60 karakter)', 'invalid_period');
    if (amount < 100) throw const AdminException('invalid-argument', 'Tutar en az 1 TL olmalı', 'invalid_amount');
    final me = (await _db.collection('users').doc(actorId).get()).data() ?? {};
    final club = '${me['clubId'] ?? 'default'}';
    final members = await _db.collection('club_members').where('clubId', isEqualTo: club).where('status', isEqualTo: 'active').get();
    final existing = await _db.collection('membership_dues').where('clubId', isEqualTo: club).where('periodLabel', isEqualTo: label).get();
    final have = {for (final e in existing.docs) '${e.data()['userId']}'};
    var created = 0;
    var skipped = 0;
    var batch = _db.batch();
    var inBatch = 0;
    for (final m in members.docs) {
      final uid = '${m.data()['userId'] ?? m.id}';
      if (have.contains(uid)) {
        skipped++;
        continue;
      }
      batch.set(_db.collection('membership_dues').doc(), {
        'userId': uid,
        'memberId': m.id,
        'periodLabel': label,
        'amountMinor': amount,
        'currency': 'TRY',
        'paidMinor': 0,
        'dueDate': Timestamp.fromMillisecondsSinceEpoch(dueMs),
        'status': 'unpaid',
        'allowPartial': false,
        'createdAt': FieldValue.serverTimestamp(),
        'clubId': club,
        'createdBy': actorId,
      });
      created++;
      if (++inBatch == 400) {
        await batch.commit();
        batch = _db.batch();
        inBatch = 0;
      }
    }
    if (inBatch > 0) await batch.commit();
    return {'created': created, 'skipped': skipped};
  }

  Future<Map<String, Object?>> _setTitle(String userId, String title) async {
    final t = title.trim();
    if (t.length > 40) throw const AdminException('invalid-argument', 'Unvan en fazla 40 karakter', 'invalid_title');
    await _db.collection('users').doc(userId).update({'title': t.isEmpty ? null : t});
    return {'userId': userId, 'title': t};
  }

  Future<Map<String, Object?>> _assignRole(String userId, String role) async {
    if (!_roles.contains(role)) throw const AdminException('invalid-argument', 'Geçersiz rol', 'invalid_role');
    await _db.collection('users').doc(userId).update({'role': role});
    return {'userId': userId, 'role': role};
  }

  Future<Map<String, Object?>> _approve(String memberId, String memberNo) async {
    final no = memberNo.trim();
    if (no.isEmpty) throw const AdminException('invalid-argument', 'Üye numarası gerekli', 'invalid_member_no');
    final ref = _db.collection('club_members').doc(memberId);
    final m = await ref.get();
    if (!m.exists) throw const AdminException('not-found', 'Üyelik kaydı bulunamadı', 'member_not_found');
    final clubId = '${m.data()?['clubId'] ?? 'default'}';
    final taken = await _db
        .collection('club_members')
        .where('clubId', isEqualTo: clubId)
        .where('memberNo', isEqualTo: no)
        .limit(2)
        .get();
    if (taken.docs.any((d) => d.id != memberId)) {
      throw const AdminException('already-exists', 'Bu üye numarası zaten kullanılıyor', 'member_no_taken');
    }
    final batch = _db.batch();
    batch.update(ref, {
      'status': 'active',
      'memberNo': no,
      'joinedAt': FieldValue.serverTimestamp(),
      'approvedBy': actorId,
    });
    batch.update(_db.collection('users').doc('${m.data()?['userId'] ?? memberId}'), {'role': 'club_member'});
    await batch.commit();
    return {'memberId': memberId, 'memberNo': no, 'role': 'club_member'};
  }

  Future<Map<String, Object?>> _end(String memberId, String to) async {
    if (to != 'suspended' && to != 'resigned') {
      throw const AdminException('invalid-argument', 'Geçersiz durum', 'invalid_status');
    }
    final ref = _db.collection('club_members').doc(memberId);
    final m = await ref.get();
    if (!m.exists) throw const AdminException('not-found', 'Üyelik kaydı bulunamadı', 'member_not_found');
    final batch = _db.batch();
    batch.update(ref, {'status': to});
    batch.update(_db.collection('users').doc('${m.data()?['userId'] ?? memberId}'), {'role': 'registered_user'});
    await batch.commit();
    return {'memberId': memberId, 'status': to, 'role': 'registered_user'};
  }
}
