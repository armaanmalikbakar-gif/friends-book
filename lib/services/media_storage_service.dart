import 'dart:io';

import 'package:firebase_storage/firebase_storage.dart';

class MediaStorageService {
  MediaStorageService({FirebaseStorage? storage})
      : _storage = storage ?? FirebaseStorage.instance;

  final FirebaseStorage _storage;

  Future<String> uploadPostMedia({
    required String userId,
    required File file,
    required String fileName,
  }) async {
    final safeName = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final reference = _storage.ref('posts/$userId/${DateTime.now().millisecondsSinceEpoch}_$safeName');
    final snapshot = await reference.putFile(file);
    return snapshot.ref.getDownloadURL();
  }

  Future<String> uploadProfilePhoto({
    required String userId,
    required File file,
  }) async {
    final reference = _storage.ref('profiles/$userId/avatar');
    final snapshot = await reference.putFile(
      file,
      SettableMetadata(contentType: 'image/jpeg'),
    );
    return snapshot.ref.getDownloadURL();
  }
}
