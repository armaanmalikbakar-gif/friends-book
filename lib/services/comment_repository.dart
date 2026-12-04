import 'package:cloud_firestore/cloud_firestore.dart';

class PostComment {
  const PostComment({
    required this.id,
    required this.authorId,
    required this.text,
    this.createdAt,
  });

  final String id;
  final String authorId;
  final String text;
  final DateTime? createdAt;

  factory PostComment.fromDocument(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
    return PostComment(
      id: doc.id,
      authorId: data['authorId'] as String? ?? '',
      text: data['text'] as String? ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}

class CommentRepository {
  CommentRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> _comments(String postId) =>
      _firestore.collection('posts').doc(postId).collection('comments');

  Stream<List<PostComment>> watchComments(String postId) {
    return _comments(postId)
        .orderBy('createdAt')
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map(PostComment.fromDocument)
            .toList(growable: false));
  }

  Future<void> addComment({
    required String postId,
    required String authorId,
    required String text,
  }) async {
    final cleanText = text.trim();
    if (cleanText.isEmpty || cleanText.length > 2000) return;
    await _comments(postId).add({
      'authorId': authorId,
      'text': cleanText,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
}
