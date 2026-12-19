import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/admin_exception.dart';
import 'callable_client.dart';

/// ÜCRETSİZ (Spark) mod: Cloud Functions yerine aynı callable sözleşmesini doğrudan Firestore yazımlarıyla
/// karşılar; güvenliği Firestore kuralları sağlar (`firebase/firestore.rules`, `sparkMode`; testler `tests/rules`).
/// Kapsam: rol atama, üyelik onay/sonlandırma. Aidat, iade, rapor dışa aktarma, manuel ödeme ve duyuru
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
