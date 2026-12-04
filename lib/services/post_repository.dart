import 'package:cloud_firestore/cloud_firestore.dart';

class PostRecord {
  const PostRecord({
    required this.id,
    required this.authorId,
    required this.text,
    required this.createdAt,
    this.mediaUrl,
    this.likeCount = 0,
  });

  final String id;
  final String authorId;
  final String text;
  final DateTime? createdAt;
  final String? mediaUrl;
  final int likeCount;

  factory PostRecord.fromDocument(
    QueryDocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();
    return PostRecord(
      id: document.id,
      authorId: data['authorId'] as String? ?? '',
      text: data['text'] as String? ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      mediaUrl: data['mediaUrl'] as String?,
      likeCount: data['likeCount'] as int? ?? 0,
    );
  }
}

class PostRepository {
  PostRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _posts =>
      _firestore.collection('posts');

  Stream<List<PostRecord>> watchFeed({int limit = 30}) {
    return _posts
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map(PostRecord.fromDocument)
            .toList(growable: false));
  }

  Future<String> createPost({
    required String authorId,
    required String text,
    String? mediaUrl,
  }) async {
    final cleanText = text.trim();
    if (cleanText.isEmpty && (mediaUrl == null || mediaUrl.isEmpty)) {
      throw ArgumentError('A post needs text or media.');
    }
    final reference = await _posts.add({
      'authorId': authorId,
      'text': cleanText,
      'mediaUrl': mediaUrl,
      'likeCount': 0,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return reference.id;
  }

  Future<void> toggleLike({
    required String postId,
    required String userId,
    required bool currentlyLiked,
  }) async {
    final post = _posts.doc(postId);
    final like = post.collection('likes').doc(userId);
    await _firestore.runTransaction((transaction) async {
      final likeSnapshot = await transaction.get(like);
      final postSnapshot = await transaction.get(post);
      if (!postSnapshot.exists) return;
      if (currentlyLiked && likeSnapshot.exists) {
        transaction.delete(like);
        transaction.update(post, {'likeCount': FieldValue.increment(-1)});
      } else if (!currentlyLiked && !likeSnapshot.exists) {
        transaction.set(like, {'userId': userId, 'createdAt': FieldValue.serverTimestamp()});
        transaction.update(post, {'likeCount': FieldValue.increment(1)});
      }
    });
  }
}
