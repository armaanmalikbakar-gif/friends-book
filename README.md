# Friends Book

Friends Book is an Android-first social networking app built with Flutter. iPhone support is planned after the Android release.

## Current implementation

- Flutter Material 3 app shell with Home, Explore, Friends, Alerts and Profile navigation.
- Light and dark themes.
- Email/password account creation and sign-in using Firebase Authentication.
- Password reset email flow.
- Firebase Auth session gate: signed-out users see the account screen; signed-in users enter the app.
- New account profile document created in Cloud Firestore.
- Registered Android Firebase app configuration for package `com.friendsbook.app`.
- Firestore live feed, post creation, likes, comments, and post reporting.
- Photo attachment for posts and profile photos through Firebase Storage.
- Explore search across registered profiles and Firestore friend requests with accept/decline.
- Real-time one-to-one text conversations and message history.
- In-app notifications for friend requests and accepted requests.
- Profile name, bio, and photo editing.
- Initial Firestore and Storage security rules, including recipient-scoped notifications and comment access.
- GitHub Actions workflow that generates the Android runner, runs analysis and widget tests, builds a release APK, and uploads the APK as an artifact.

## Firebase console setup required

The Android Firebase app is registered in project `friends-book-9c249`. Before signing in on a device:

1. In Firebase Console, open Authentication and enable the **Email/Password** sign-in provider.
2. Create the Cloud Firestore database.
3. Enable Firebase Storage if media upload is to be used.
4. Deploy `firestore.rules` and `storage.rules` from this repository.
5. Review the Firebase project’s allowed domains and app restrictions before public release.

The Android build workflow uses the registered Android app configuration and creates the native Android runner during CI. The generated APK is available from the successful GitHub Actions run under **Artifacts**.

## Not yet production-ready

This repository is still an active MVP build, not a finished public social network. The following work remains:

- Replace sample feed, Explore, Friends, Alerts and Messages content with live Firestore data.
- Complete friend requests, real-time conversations and message notifications.
- Complete photo selection, upload, profile editing and post media display.
- Add story creation/viewing, comments, saved posts and search.
- Add user blocking, reporting, moderation workflows, rate limits and abuse prevention.
- Add account deletion and data export.
- Review Firestore/Storage rules against every implemented operation and deploy them to Firebase.
- Complete Android device testing, release signing, privacy disclosures and store-readiness checks.
- Configure iOS separately before beginning the iPhone release.

Do not publish the app until the remaining backend, safety, privacy and device-testing work is complete.
