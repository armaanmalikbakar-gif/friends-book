# Friends Book

Friends Book is an Android-first social networking app. iPhone support follows the Android release.

## Implemented in this repository

- Flutter Material 3 foundation with five-tab navigation and light/dark themes.
- Home feed, story row, post composer and local like interaction.
- Explore, Friends, Notifications, Profile and Messages preview screens.
- Firebase SDK dependencies for Core, Authentication, Firestore, Storage and Messaging.
- Service layer for email registration/sign-in/password reset, feed stream/post creation/likes, media uploads and push-token permission.
- Initial Firestore and Storage security rules.
- GitHub Actions workflow for Flutter analyze and widget tests.

## Firebase setup required before backend services can run

A Firebase project and its platform app credentials are project-specific. They must not be fabricated or committed from another app.

1. Create a dedicated Firebase project named **Friends Book** in the Firebase Console.
2. Register the Android application using the final Android application ID.
3. Install FlutterFire CLI in a Flutter development environment and run `flutterfire configure`.
4. Keep the generated `lib/firebase_options.dart` and platform configuration files in the app's private build environment; do not paste private service credentials into chat.
5. Enable Email/Password under Firebase Authentication.
6. Create a Cloud Firestore database and deploy `firestore.rules`.
7. Enable Firebase Storage and deploy `storage.rules`.
8. Enable Firebase Cloud Messaging and configure Android notification channels.
9. Run `flutter pub get`, `flutter analyze`, `flutter test`, then build and test on a physical Android device.

## Current limitations — not production-ready

The visible app still displays sample people and demo feed items in local memory. The Firebase service layer is present but is not yet wired into the UI or initialized because the real Firebase project credentials and Android application ID have not been provisioned. Stories, friend graph, real-time conversations, voice/video calling, moderation/report review, admin dashboard, account deletion/data export, rate limiting, abuse prevention and end-to-end device testing remain outstanding. Do not deploy this build publicly until these are implemented and security rules are reviewed.
