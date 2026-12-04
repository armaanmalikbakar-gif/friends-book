import 'package:cloud_firestore/cloud_firestore.dart';

class AppNotification {
  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    this.createdAt,
    this.read = false,
  });

  final String id;
  final String title;
  final String body;
  final String type;
  final DateTime? createdAt;
  final bool read;

  factory AppNotification.fromDocument(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
    return AppNotification(
      id: doc.id,
      title: data['title'] as String? ?? 'Friends Book',
      body: data['body'] as String? ?? '',
      type: data['type'] as String? ?? 'update',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      read: data['read'] as bool? ?? false,
    );
  }
}

class NotificationRepository {
  NotificationRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  Stream<List<AppNotification>> watchForUser(String uid) {
    return _firestore.collection('notifications')
        .where('recipientUid', isEqualTo: uid)
        .snapshots()
        .map((snapshot) {
          final items = snapshot.docs.map(AppNotification.fromDocument).toList();
          items.sort((a, b) =>
              (b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0))
                  .compareTo(a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0)));
          return items;
        });
  }

  Future<void> create({
    required String recipientUid,
    required String actorUid,
    required String title,
    required String body,
    required String type,
    String? targetId,
  }) async {
    if (recipientUid == actorUid) return;
    await _firestore.collection('notifications').add({
      'recipientUid': recipientUid,
      'actorUid': actorUid,
      'title': title,
      'body': body,
      'type': type,
      'targetId': targetId,
      'read': false,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> markRead(String notificationId) {
    return _firestore.collection('notifications').doc(notificationId).update({
      'read': true,
    });
  }
}
