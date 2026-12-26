import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import 'model.dart';

class RoomException implements Exception {
  const RoomException(this.message);

  final String message;

  @override
  String toString() => message;
}

String friendlyError(Object error) {
  if (error is RoomException) return error.message;
  if (error is FirebaseAuthException) {
    if (error.code == 'network-request-failed') {
      return 'Koneksi terputus. Cek internet lalu coba lagi.';
    }
    if (error.code == 'operation-not-allowed' ||
        error.code == 'admin-restricted-operation') {
      return 'Login belum tersedia. Aktifkan Anonymous atau Google di Firebase Authentication.';
    }
  }
  if (error is FirebaseException) {
    if (error.code == 'permission-denied') {
      return 'Akses ruang ditolak. Cek koneksi dan aturan Firebase.';
    }
    if (error.code == 'unavailable') {
      return 'Layanan belum terhubung. Cek internet lalu coba lagi.';
    }
  }
  return 'Belum berhasil. Cek koneksi lalu coba lagi.';
}

DateTime? _date(Object? value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  return null;
}

class RoomService {
  RoomService({FirebaseFirestore? firestore, FirebaseAuth? auth})
      : _db = firestore,
        _auth = auth;

  final FirebaseFirestore? _db;
  final FirebaseAuth? _auth;

  FirebaseFirestore get db => _db ?? FirebaseFirestore.instance;
  FirebaseAuth get auth => _auth ?? FirebaseAuth.instance;

  String? get uid => Firebase.apps.isEmpty ? null : auth.currentUser?.uid;

  Future<String> ensureUser() async {
    if (Firebase.apps.isEmpty) {
      throw const RoomException('Firebase belum tersambung pada APK ini.');
    }
    final current = auth.currentUser;
    if (current != null) return current.uid;
    try {
      final result = await auth.signInAnonymously();
      final user = result.user;
      if (user != null) return user.uid;
    } on FirebaseAuthException catch (error) {
      if (error.code != 'operation-not-allowed' &&
          error.code != 'admin-restricted-operation') {
        rethrow;
      }
      final result = await auth.signInWithProvider(GoogleAuthProvider());
      final user = result.user;
      if (user != null) return user.uid;
    }
    throw const RoomException('Belum bisa masuk ke ruang. Coba lagi.');
  }

  DocumentReference<Map<String, dynamic>> _room(String code) =>
      db.collection('rooms').doc(code);

  Future<String> createRoom(String name) async {
    final user = await ensureUser();
    final cleanName = _name(name);
    for (var attempt = 0; attempt < 5; attempt++) {
      final code = newRoomCode();
      final ref = _room(code);
      final created = await db.runTransaction<bool>((transaction) async {
        final current = await transaction.get(ref);
        if (current.exists) return false;
        transaction.set(ref, {
          'hostId': user,
          'members': {
            user: {'name': cleanName},
          },
          'video': null,
          'playback': {
            'playing': false,
            'position': 0,
            'duration': 0,
            'revision': 0,
            'updatedAt': FieldValue.serverTimestamp(),
          },
          'createdAt': FieldValue.serverTimestamp(),
          'closed': false,
        });
        return true;
      });
      if (created) return code;
    }
    throw const RoomException('Kode ruang belum bisa dibuat. Coba lagi.');
  }

  Future<void> joinRoom(String input, String name) async {
    final code = normalizeRoomCode(input);
    if (!validRoomCode(code)) {
      throw const RoomException('Kode ruang tidak valid. Masukkan 10 karakter.');
    }
    final user = await ensureUser();
    final cleanName = _name(name);
    await db.runTransaction<void>((transaction) async {
      final ref = _room(code);
      final snapshot = await transaction.get(ref);
      if (!snapshot.exists) {
        throw const RoomException('Ruang tidak ditemukan. Periksa kodenya.');
      }
      final data = snapshot.data()!;
      final room = RoomState.fromMap(code, data);
      if (room.closed) {
        throw const RoomException('Ruang ini sudah ditutup. Minta kode baru.');
      }
      if (!room.canJoin(user)) {
        throw const RoomException('Ruang ini sudah penuh. Hanya dua orang yang bisa masuk.');
      }
      if (room.members.containsKey(user)) {
        transaction.update(ref, {'members.$user.name': cleanName});
      } else {
        transaction.update(ref, {
          'members.$user': {'name': cleanName},
        });
      }
    });
  }

  Stream<RoomState?> watchRoom(String code) => _room(code).snapshots().map((doc) {
        if (!doc.exists) return null;
        final data = Map<String, dynamic>.from(doc.data()!);
        final playback = data['playback'];
        if (playback is Map) {
          final copy = Map<String, dynamic>.from(playback);
          copy['updatedAt'] = _date(copy['updatedAt']);
          data['playback'] = copy;
        }
        return RoomState.fromMap(code, data);
      });

  Future<void> setName(String code, String name) async {
    final user = uid;
    if (user == null) return;
    await _room(code).update({'members.$user.name': _name(name)});
  }

  Future<void> setVideo(String code, VideoItem video) async {
    await _room(code).update({
      'video': video.toMap(),
      'playback.playing': false,
      'playback.position': 0,
      'playback.duration': 0,
      'playback.updatedAt': FieldValue.serverTimestamp(),
      'playback.revision': FieldValue.increment(1),
    });
  }

  Future<void> setPlayback(
    String code, {
    required bool playing,
    required double position,
  }) async {
    await _room(code).update({
      'playback.playing': playing,
      'playback.position': position.isFinite && position >= 0 ? position : 0,
      'playback.updatedAt': FieldValue.serverTimestamp(),
      'playback.revision': FieldValue.increment(1),
    });
  }

  Future<void> setDuration(String code, double duration) async {
    if (!duration.isFinite || duration <= 0) return;
    await _room(code).update({'playback.duration': duration});
  }

  Future<void> closeRoom(String code) async {
    await _room(code).update({'closed': true});
  }

  Future<void> removePartner(String code, String partnerId) async {
    await _room(code).update({'members.$partnerId': FieldValue.delete()});
  }

  Stream<List<ChatMessage>> watchMessages(String code) => _room(code)
      .collection('messages')
      .orderBy('createdAt', descending: true)
      .limit(100)
      .snapshots()
      .map((snapshot) {
        final messages = snapshot.docs.map((doc) {
          final data = doc.data();
          return ChatMessage(
            id: doc.id,
            senderId: (data['senderId'] ?? '').toString(),
            text: (data['text'] ?? '').toString(),
            createdAt: _date(data['createdAt']) ?? DateTime.now(),
          );
        }).toList();
        messages.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return messages;
      });

  Future<void> sendMessage(String code, String text) async {
    final user = uid;
    final clean = text.trim();
    if (user == null || clean.isEmpty) return;
    if (clean.length > 500) {
      throw const RoomException('Pesan maksimal 500 karakter.');
    }
    await _room(code).collection('messages').add({
      'senderId': user,
      'text': clean,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Stream<Map<String, DateTime>> watchPresence(String code) => _room(code)
      .collection('presence')
      .snapshots()
      .map((snapshot) => {
            for (final doc in snapshot.docs)
              if (_date(doc.data()['at']) != null)
                doc.id: _date(doc.data()['at'])!,
          });

  Future<void> heartbeat(String code) async {
    final user = uid;
    if (user == null) return;
    await _room(code).collection('presence').doc(user).set({
      'at': FieldValue.serverTimestamp(),
    });
  }

  Future<void> offline(String code) async {
    final user = uid;
    if (user == null) return;
    await _room(code).collection('presence').doc(user).delete();
  }

  Stream<Map<String, dynamic>?> watchSignal(String code, String user) =>
      _room(code).collection('signals').doc(user).snapshots().map((doc) {
        if (!doc.exists) return null;
        return doc.data();
      });

  Future<void> writeSignal(String code, Map<String, dynamic> data) async {
    final user = uid;
    if (user == null) return;
    await _room(code)
        .collection('signals')
        .doc(user)
        .set({...data, 'updatedAt': FieldValue.serverTimestamp()}, SetOptions(merge: true));
  }

  Future<void> addCandidate(String code, Map<String, dynamic> candidate) async {
    final user = uid;
    if (user == null) return;
    await _room(code).collection('signals').doc(user).set({
      'candidates': FieldValue.arrayUnion([candidate]),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> clearSignal(String code) async {
    final user = uid;
    if (user == null) return;
    await _room(code).collection('signals').doc(user).delete();
  }

  String _name(String value) {
    final name = value.trim();
    if (name.isEmpty) return 'Aku';
    return name.length > 32 ? name.substring(0, 32) : name;
  }
}
