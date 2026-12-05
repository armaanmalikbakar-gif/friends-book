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
- Firestore and Storage security rules for the implemented collections; these still require emulator/security-rule tests and production review.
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

- Remove the local demo feed fallback and complete profile discovery, friend-state indicators, and account privacy controls.
- Verify accepted-friend-only conversation creation and add message safety/report/block workflows.
- Add story creation/viewing, saved posts, and richer discovery.
- Add trusted server-side push delivery; current notifications are in-app and device-token registration only.
- Add moderation/admin workflows, rate limits, spam prevention, and account deletion/data export.
- Add account deletion and data export.
- Review and deploy Firestore/Storage rules to Firebase after emulator tests.
- Complete Android device testing, production release signing, privacy disclosures, age-appropriate safety/moderation, and store-readiness checks.
- Configure iOS separately before beginning the iPhone release.

Do not publish the app until the remaining backend, safety, privacy and device-testing work is complete.


## Website

The responsive website lives in `web/` and uses the existing Firebase project `friends-book-9c249`. The current web implementation includes email/password authentication, profiles and photo uploads, text/photo/video posts, live feed, likes, comments, stories, friends, requests, messaging, notifications, saved posts, groups, pages, events, video discovery, post reporting, and member blocking/unblocking.

Firebase Hosting configuration and a GitHub Actions deployment workflow are included. See [web/SETUP.md](web/SETUP.md) for Firebase Console checks, the required GitHub Actions deployment secret, rule deployment, testing, and the remaining launch checklist.

**The website is not yet confirmed live or production-ready.** Hosting deployment, Firebase rules publication, emulator security tests, two-account end-to-end testing, admin moderation, privacy controls, account deletion/data export, and server-side abuse prevention still require completion.
