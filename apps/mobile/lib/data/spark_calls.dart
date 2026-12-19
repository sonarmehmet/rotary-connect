import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'app_exception.dart';

/// ÜCRETSİZ (Spark) mod: Cloud Functions olmadan, aynı "callable" sözleşmesini doğrudan Firestore
/// yazımlarıyla karşılar. Güvenliği Firestore KURALLARI sağlar (`firebase/firestore.rules`, yalnızca
/// `app_settings/public.sparkMode == true` iken açılır; kural testleri `tests/rules`).
/// Kapsam: kulüp aç/katıl, üyelik talebi, SİMÜLASYON bağışı, etkinlik kaydı/iptali (bekleme listesi yok; ücretli
/// etkinlikte ödeme SİMÜLE edilir). Aidat ödemesi ve KVKK silme talebi için sunucu (Functions/Blaze) gerekir;
/// bunlar `spark_unavailable` hatası verir.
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
        case 'startDuePayment':
          return await _payDue(data);
        case 'reserveEventSpot':
          return await _registerEvent(data);
        case 'cancelRegistration':
          return await _cancelRegistration(data);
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
    batch.update(_db.collection('users').doc(uid), {'clubId': id, 'role': 'club_president'});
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

  /// Aidat ödemesi (SİMÜLASYON): borç belgesi ve ödeme belgesi aynı batch'te yazılır (kurallar eşleşmeyi doğrular).
  Future<Map<String, Object?>> _payDue(Map<String, Object?> d) async {
    final uid = _uid;
    final dueRef = _db.collection('membership_dues').doc('${d['dueId']}');
    final due = (await dueRef.get()).data();
    if (due == null || due['userId'] != uid) throw const AppException('not-found', reason: 'due_not_found');
    if (due['status'] != 'unpaid') throw const AppException('failed-precondition', reason: 'due_not_payable');
    final payRef = _db.collection('membership_due_payments').doc();
    final batch = _db.batch();
    batch.set(payRef, {
      'userId': uid,
      'dueId': dueRef.id,
      'amountMinor': (due['amountMinor'] as num).toInt(),
      'simulated': true,
      'createdAt': FieldValue.serverTimestamp(),
      if (due['clubId'] != null) 'clubId': due['clubId'],
    });
    batch.update(dueRef, {
      'status': 'paid',
      'paidMinor': (due['amountMinor'] as num).toInt(),
      'lastPaymentId': payRef.id,
    });
    await batch.commit();
    return {'paymentId': payRef.id, 'simulated': true, 'status': 'succeeded'};
  }

  Future<Map<String, Object?>> _registerEvent(Map<String, Object?> d) async {
    final uid = _uid;
    final eventId = '${d['eventId']}';
    final eRef = _db.collection('events').doc(eventId);
    final e = (await eRef.get()).data();
    if (e == null || e['status'] != 'published') {
      throw const AppException('failed-precondition', reason: 'event_not_open');
    }
    final deadline = e['registrationDeadline'];
    if (deadline is Timestamp && deadline.toDate().isBefore(DateTime.now())) {
      throw const AppException('failed-precondition', reason: 'deadline_passed');
    }
    final confirmed = ((e['confirmedCount'] as num?) ?? 0).toInt();
    final reserved = ((e['reservedCount'] as num?) ?? 0).toInt();
    final capacity = ((e['capacity'] as num?) ?? 0).toInt();
    if (confirmed + reserved + 1 > capacity) {
      throw const AppException('failed-precondition', reason: 'sold_out');
    }
    final rRef = _db.collection('event_registrations').doc('${uid}_$eventId');
    final existing = await rRef.get();
    final fee = ((e['feeMinor'] as num?) ?? 0).toInt();
    final batch = _db.batch();
    if (existing.exists) {
      if (existing.data()?['status'] != 'cancelled') {
        throw const AppException('already-exists', reason: 'already_registered');
      }
      batch.update(rRef, {'status': 'confirmed', 'createdAt': FieldValue.serverTimestamp()});
    } else {
      final p = (d['participant'] as Map?) ?? const {};
      batch.set(rRef, {
        'userId': uid,
        'eventId': eventId,
        'status': 'confirmed',
        'participant': {'name': '${p['name'] ?? ''}', 'email': '${p['email'] ?? ''}'},
        'createdAt': FieldValue.serverTimestamp(),
        'clubId': '${e['clubId'] ?? 'default'}',
        if (fee > 0) 'simulatedPaid': true,
        if (fee > 0) 'amountMinor': fee,
      });
    }
    batch.update(eRef, {'confirmedCount': confirmed + 1});
    await batch.commit();
    return {'registrationId': rRef.id, 'status': 'confirmed'};
  }

  Future<Map<String, Object?>> _cancelRegistration(Map<String, Object?> d) async {
    final uid = _uid;
    final id = '${d['registrationId']}';
    final rRef = _db.collection('event_registrations').doc(id);
    final r = (await rRef.get()).data();
    if (r == null || r['userId'] != uid) {
      throw const AppException('not-found', reason: 'registration_not_found');
    }
    if (r['status'] != 'confirmed') {
      throw const AppException('failed-precondition', reason: 'not_cancellable');
    }
    final eRef = _db.collection('events').doc('${r['eventId']}');
    final confirmed = ((((await eRef.get()).data() ?? {})['confirmedCount'] as num?) ?? 0).toInt();
    final batch = _db.batch();
    batch.update(rRef, {'status': 'cancelled'});
    batch.update(eRef, {'confirmedCount': confirmed > 0 ? confirmed - 1 : 0});
    await batch.commit();
    return {'registrationId': id, 'status': 'cancelled'};
  }
}
