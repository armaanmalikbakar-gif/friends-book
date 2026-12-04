import 'package:cloud_firestore/cloud_firestore.dart';
import 'notification_repository.dart';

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
    return Stream.multi((controller) {
      var sent = <FriendRequestRecord>[];
      var received = <FriendRequestRecord>[];
      void emit() {
        final combined = <String, FriendRequestRecord>{
          for (final item in [...sent, ...received]) item.id: item,
        }.values.toList(growable: false);
        controller.add(combined);
      }

      final sentSubscription = _requests
          .where('fromUid', isEqualTo: uid)
          .where('status', isEqualTo: 'accepted')
          .snapshots()
          .listen((snapshot) {
            sent = snapshot.docs.map(FriendRequestRecord.fromDocument).toList();
            emit();
          }, onError: controller.addError);

      final receivedSubscription = _requests
          .where('toUid', isEqualTo: uid)
          .where('status', isEqualTo: 'accepted')
          .snapshots()
          .listen((snapshot) {
            received = snapshot.docs.map(FriendRequestRecord.fromDocument).toList();
            emit();
          }, onError: controller.addError);

      controller.onCancel = () {
        sentSubscription.cancel();
        receivedSubscription.cancel();
      };
    });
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
    final request = await _requests.add({
      'fromUid': fromUid,
      'toUid': toUid,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    });
    await NotificationRepository(firestore: _firestore).create(
      recipientUid: toUid,
      actorUid: fromUid,
      title: 'New friend request',
      body: 'Someone wants to connect with you.',
      type: 'friend_request',
      targetId: request.id,
    );
  }

  Future<void> respond({
    required String requestId,
    required String status,
  }) async {
    if (status != 'accepted' && status != 'declined') {
      throw ArgumentError('Invalid friend request response.');
    }
    final requestRef = _requests.doc(requestId);
    final request = await requestRef.get();
    if (!request.exists || request.data()?['toUid'] == null) return;
    final data = request.data()!;
    await requestRef.update({
      'status': status,
      'respondedAt': FieldValue.serverTimestamp(),
    });
    if (status == 'accepted') {
      await NotificationRepository(firestore: _firestore).create(
        recipientUid: data['fromUid'] as String,
        actorUid: data['toUid'] as String,
        title: 'Friend request accepted',
        body: 'Your friend request was accepted.',
        type: 'friend_accepted',
        targetId: requestId,
      );
    }
  }
}
