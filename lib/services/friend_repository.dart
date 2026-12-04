import 'package:cloud_firestore/cloud_firestore.dart';

class FriendRequestRecord {
  const FriendRequestRecord({
    required this.id,
    required this.fromUid,
    required this.toUid,
    required this.status,
    this.createdAt,
  });

  final String id;
  final String fromUid;
  final String toUid;
  final String status;
  final DateTime? createdAt;

  factory FriendRequestRecord.fromDocument(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
    return FriendRequestRecord(
      id: doc.id,
      fromUid: data['fromUid'] as String? ?? '',
      toUid: data['toUid'] as String? ?? '',
      status: data['status'] as String? ?? 'pending',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}

class FriendRepository {
  FriendRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _requests =>
      _firestore.collection('friendRequests');

  Stream<List<FriendRequestRecord>> watchIncoming(String uid) {
    return _requests
        .where('toUid', isEqualTo: uid)
        .where('status', isEqualTo: 'pending')
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map(FriendRequestRecord.fromDocument)
            .toList(growable: false));
  }

  Stream<List<FriendRequestRecord>> watchAccepted(String uid) {
    return _requests
        .where('status', isEqualTo: 'accepted')
        .snapshots()
        .map((snapshot) => snapshot.docs
            .where((doc) =>
                doc.data()['fromUid'] == uid || doc.data()['toUid'] == uid)
            .map(FriendRequestRecord.fromDocument)
            .toList(growable: false));
  }

  Future<void> sendRequest({required String fromUid, required String toUid}) async {
    if (fromUid == toUid) throw ArgumentError('You cannot add yourself.');
    final existing = await _requests
        .where('fromUid', isEqualTo: fromUid)
        .where('toUid', isEqualTo: toUid)
        .where('status', isEqualTo: 'pending')
        .limit(1)
        .get();
    if (existing.docs.isNotEmpty) return;
    await _requests.add({
      'fromUid': fromUid,
      'toUid': toUid,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> respond({
    required String requestId,
    required String status,
  }) async {
    if (status != 'accepted' && status != 'declined') {
      throw ArgumentError('Invalid friend request response.');
    }
    await _requests.doc(requestId).update({
      'status': status,
      'respondedAt': FieldValue.serverTimestamp(),
    });
  }
}
