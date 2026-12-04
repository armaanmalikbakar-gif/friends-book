# Friends Book

Friends Book is an Android-first social networking app, with iPhone support planned after Android.

## Implemented foundation
- Flutter project configuration and Material 3 theme
- Home feed, story row, post composer and local like interaction
- Explore, Friends, Notifications, Profile and Messages preview screens
- Light/dark theme toggle and five-tab navigation
- Initial widget tests and GitHub Actions workflow for Flutter analyze/test

## Run
Install Flutter SDK and Android Studio, then run `flutter pub get` and `flutter run`.

## Not production-ready yet
The current feed and people are demo data stored in memory. Firebase Authentication, Firestore persistence, Storage uploads, real-time chat, push notifications, calls, moderation, admin tools, Android platform packaging and iOS packaging remain to be implemented and tested. CI is configured, but no successful build/test run has been confirmed yet.
