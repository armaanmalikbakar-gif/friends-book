import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Firebase project configuration for Friends Book.
/// Values are the non-secret app identifiers from the registered Android app.
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      throw UnsupportedError('Friends Book is currently configured for Android only.');
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      default:
        throw UnsupportedError(
          'Friends Book Firebase configuration is currently available for Android only.',
        );
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyC0c8KEyHpNquG-uHa7be4IhnmhNzA6pDA',
    appId: '1:709388382550:android:9597deda5a6238657a26f7',
    messagingSenderId: '709388382550',
    projectId: 'friends-book-9c249',
    storageBucket: 'friends-book-9c249.firebasestorage.app',
  );
}
