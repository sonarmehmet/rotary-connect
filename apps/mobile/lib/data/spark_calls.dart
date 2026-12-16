import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'app_exception.dart';

/// ÜCRETSİZ (Spark) mod: Cloud Functions olmadan, aynı "callable" sözleşmesini doğrudan Firestore
/// yazımlarıyla karşılar. Güvenliği Firestore KURALLARI sağlar (`firebase/firestore.rules`, yalnızca
/// `app_settings/public.sparkMode == true` iken açılır; kural testleri `tests/rules`).
/// Kapsam: kulüp aç/katıl, üyelik talebi, SİMÜLASYON bağışı. Etkinlik kaydı, aidat ödemesi ve KVKK silme
/// talebi için sunucu (Functions/Blaze) gerekir; bunlar `spark_unavailable` hatası verir.
class SparkCalls {
  SparkCalls(this._db, this._auth);

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  String get _uid {
    final u = _auth.currentUser;
    if (u == null) throw const AppException('unauthenticated', reason: 'login_required');
    return u.uid;
  }

  Future<Map<String, Object?>> call(String name, Map<String, Object?> data) async {
    try {
      switch (name) {
        case 'createClub':
          return await _createClub(data);
        case 'joinClub':
          return await _joinClub(data);
        case 'requestMembership':
          return await _requestMembership();
        case 'startDonation':
          return await _donate(data);
        default:
          throw const AppException('unimplemented', reason: 'spark_unavailable');
      }
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        throw const AppException('permission-denied', reason: 'spark_denied');
      }
      rethrow;
    }
  }

  /// Kulüp kimliği için Türkçe → ASCII kısaltma (`functions/src/clubs/clubs.ts` `slugTr` ile aynı).
  static String slugTr(String text) {
    const map = {
      'â': 'a', 'Â': 'a', 'î': 'i', 'Î': 'i', 'û': 'u', 'Û': 'u', 'ç': 'c', 'Ç': 'c', 'ğ': 'g', 'Ğ': 'g',
      'ı': 'i', 'İ': 'i', 'I': 'i', 'ö': 'o', 'Ö': 'o', 'ş': 's', 'Ş': 's', 'ü': 'u', 'Ü': 'u',
    };
    final ascii = text.split('').map((c) => map[c] ?? c).join().toLowerCase();
    return ascii.replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-+|-+$'), '');
  }

  Future<void> _ensureUserDoc() async {
    final u = _auth.currentUser!;
    final ref = _db.collection('users').doc(u.uid);
    if (!(await ref.get()).exists) {
      await ref.set({'email': u.email ?? '', 'displayName': u.displayName ?? ''});
    }
  }

  Future<Map<String, Object?>> _createClub(Map<String, Object?> d) async {
    final uid = _uid;
    final district = '${d['districtNo']}'.trim();
    final cityRaw = '${d['city']}'.trim();
    final nameRaw = '${d['name']}'.trim();
    if (!RegExp(r'^\d{3,4}$').hasMatch(district)) {
      throw const AppException('invalid-argument', reason: 'invalid_district');
    }
    final city = slugTr(cityRaw);
    final name = slugTr(nameRaw);
    if (city.isEmpty) throw const AppException('invalid-argument', reason: 'invalid_city');
    if (name.isEmpty) throw const AppException('invalid-argument', reason: 'invalid_name');
    final id = '$district-$city-$name';

    await _ensureUserDoc();
    final me = (await _db.collection('users').doc(uid).get()).data() ?? {};
    if ('${me['clubId'] ?? ''}'.isNotEmpty) {
      throw const AppException('failed-precondition', reason: 'already_in_club');
    }
    if ((await _db.collection('clubs').doc(id).get()).exists) {
      throw const AppException('already-exists', reason: 'club_exists');
    }
    final batch = _db.batch();
    batch.set(_db.collection('clubs').doc(id), {
      'districtNo': district,
      'city': cityRaw,
      'name': nameRaw,
      'ownerId': uid,
      'createdAt': FieldValue.serverTimestamp(),
      'status': 'active',
    });
    batch.update(_db.collection('users').doc(uid), {'clubId': id, 'role': 'system_admin'});
    await batch.commit();
    return {'clubId': id};
  }

  Future<Map<String, Object?>> _joinClub(Map<String, Object?> d) async {
    final uid = _uid;
    final id = '${d['clubId']}';
    if (!(await _db.collection('clubs').doc(id).get()).exists) {
      throw const AppException('not-found', reason: 'club_not_found');
    }
    await _ensureUserDoc();
    final me = (await _db.collection('users').doc(uid).get()).data() ?? {};
    final current = '${me['clubId'] ?? ''}';
    if (current == id) return {'clubId': id};
    if (current.isNotEmpty) throw const AppException('failed-precondition', reason: 'already_in_club');
    await _db.collection('users').doc(uid).update({'clubId': id});
    return {'clubId': id};
  }

  Future<Map<String, Object?>> _requestMembership() async {
    final uid = _uid;
    await _ensureUserDoc();
    final me = (await _db.collection('users').doc(uid).get()).data() ?? {};
    final club = '${me['clubId'] ?? ''}'.isEmpty ? 'default' : '${me['clubId']}';
    final ref = _db.collection('club_members').doc(uid);
    final snap = await ref.get();
    if (snap.exists) {
      final status = snap.data()?['status'];
      if (status == 'resigned') {
        await ref.update({'status': 'pending', 'requestedAt': FieldValue.serverTimestamp()});
        return {'memberId': uid, 'status': 'pending'};
      }
      throw const AppException('already-exists', reason: 'already_requested');
    }
    await ref.set({
      'userId': uid,
      'memberNo': null,
      'status': 'pending',
      'requestedAt': FieldValue.serverTimestamp(),
      'joinedAt': null,
      'approvedBy': null,
      'clubId': club,
    });
    return {'memberId': uid, 'status': 'pending'};
  }

  Future<Map<String, Object?>> _donate(Map<String, Object?> d) async {
    final amount = (d['amountMinor'] as num).toInt();
    if (amount < 100 || amount > 10000000) {
      throw const AppException('invalid-argument', reason: 'invalid_amount');
    }
    final campaignId = d['campaignId'] as String?;
    final donor = (d['donor'] as Map?) ?? const {};
    final uid = _auth.currentUser?.uid;
    final donationRef = _db.collection('donations').doc();
    final batch = _db.batch();
    batch.set(donationRef, {
      'userId': uid,
      'donorName': '${donor['name'] ?? ''}',
      'amountMinor': amount,
      'currency': 'TRY',
      'campaignId': campaignId,
      'status': 'succeeded',
      'simulated': true,
      'anonymous': donor['anonymous'] == true,
      'receiptNo': 'SIM-${donationRef.id.substring(0, 8).toUpperCase()}',
      'createdAt': FieldValue.serverTimestamp(),
    });
    if (campaignId != null) {
      final cRef = _db.collection('donation_campaigns').doc(campaignId);
      final c = (await cRef.get()).data() ?? {};
      batch.update(cRef, {
        'verifiedTotalMinor': ((c['verifiedTotalMinor'] as num?) ?? 0).toInt() + amount,
        'donorCount': ((c['donorCount'] as num?) ?? 0).toInt() + 1,
        'lastDonationId': donationRef.id,
      });
    }
    await batch.commit();
    return {'paymentId': donationRef.id, 'simulated': true, 'status': 'succeeded'};
  }
}
