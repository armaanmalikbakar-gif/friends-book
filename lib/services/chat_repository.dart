import 'package:cloud_firestore/cloud_firestore.dart';

class ChatConversation {
  const ChatConversation({
    required this.id,
    required this.memberIds,
    this.lastMessage = '',
    this.updatedAt,
  });

  final String id;
  final List<String> memberIds;
  final String lastMessage;
  final DateTime? updatedAt;

  factory ChatConversation.fromDocument(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
    return ChatConversation(
      id: doc.id,
      memberIds: List<String>.from(data['memberIds'] as List? ?? const []),
      lastMessage: data['lastMessage'] as String? ?? '',
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
    );
  }
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.authorId,
    required this.text,
    this.createdAt,
  });

  final String id;
  final String authorId;
  final String text;
  final DateTime? createdAt;

  factory ChatMessage.fromDocument(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
    return ChatMessage(
      id: doc.id,
      authorId: data['authorId'] as String? ?? '',
      text: data['text'] as String? ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}

class ChatRepository {
  ChatRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;
  CollectionReference<Map<String, dynamic>> get _conversations =>
      _firestore.collection('conversations');

  String conversationId(String firstUid, String secondUid) {
    final members = [firstUid, secondUid]..sort();
    return members.join('_');
  }

  Future<String> openConversation({
    required String currentUid,
    required String otherUid,
  }) async {
    if (currentUid == otherUid) {
      throw ArgumentError('You cannot message yourself.');
    }
    final id = conversationId(currentUid, otherUid);
    final ref = _conversations.doc(id);
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(ref);
      if (!snapshot.exists) {
        final members = [currentUid, otherUid]..sort();
        transaction.set(ref, {
          'memberIds': members,
          'lastMessage': '',
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    });
    return id;
  }

  Stream<List<ChatConversation>> watchConversations(String uid) {
    return _conversations
        .where('memberIds', arrayContains: uid)
        .snapshots()
        .map((snapshot) {
          final conversations = snapshot.docs
              .map(ChatConversation.fromDocument)
              .toList(growable: false);
          conversations.sort((a, b) =>
              (b.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0))
                  .compareTo(a.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0)));
          return conversations;
        });
  }

  Stream<List<ChatMessage>> watchMessages(String conversationId) {
    return _conversations
        .doc(conversationId)
        .collection('messages')
        .orderBy('createdAt')
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map(ChatMessage.fromDocument)
            .toList(growable: false));
  }

  Future<void> sendMessage({
    required String conversationId,
    required String authorId,
    required String text,
  }) async {
    final cleanText = text.trim();
    if (cleanText.isEmpty) return;
    if (cleanText.length > 5000) {
      throw ArgumentError('Message is too long.');
    }
    final conversation = _conversations.doc(conversationId);
    final message = conversation.collection('messages').doc();
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(conversation);
      if (!snapshot.exists ||
          !List<String>.from(snapshot.data()?['memberIds'] as List? ?? const [])
              .contains(authorId)) {
        throw StateError('You are not a member of this conversation.');
      }
      transaction.set(message, {
        'authorId': authorId,
        'text': cleanText,
        'createdAt': FieldValue.serverTimestamp(),
      });
      transaction.update(conversation, {
        'lastMessage': cleanText,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }
}
