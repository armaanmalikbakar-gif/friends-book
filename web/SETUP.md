# Friends Book website

The frontend is in `web/` and uses the Firebase project `friends-book-9c249`.

## Firebase services to verify in Console

1. Authentication → Sign-in method → enable Email/Password.
2. Firestore Database → create the database and publish the repository's `firestore.rules`.
3. Storage → enable the default bucket (if available on your Firebase plan) and publish `storage.rules`.
4. Authentication → Settings → Authorized domains → add the Hosting domain after the first deployment.

The web app configuration is already present in `web/firebase-config.js`. It contains public client identifiers only; never add service-account keys or private credentials to this repository.

## Deploy to Firebase Hosting

From a computer with Node.js and Firebase CLI:

```bash
npm install -g firebase-tools
firebase login
firebase use friends-book-9c249
firebase deploy --only hosting
```

To publish the database and Storage rules after reviewing them:

```bash
firebase deploy --only firestore:rules,storage
```

The CLI prints the public Hosting URL after a successful deployment. No deployment is implied by committing code to GitHub.

## Implemented in the current codebase

- Responsive white, gray and navy-blue layout.
- Email/password registration, sign-in and password reset.
- Firestore profiles and profile editing.
- Text and image/video posts.
- Live feed, likes and comments.
- People search and friend requests/list.
- One-to-one messaging between accepted friends.
- Notifications and 24-hour image stories.
- Save/remove saved posts and native share/copy fallback.
- Groups: create and join communities.
- Pages: create and follow pages.
- Events: create events and RSVP interest.
- Firestore rules for profiles, posts, social connections, chats, stories, saved posts, groups, pages, events, reports and blocks; Storage rules for profile, story and post media.

## Not yet production-ready

Cover photos, account/privacy settings, block/report user interfaces, admin moderation, robust post discovery, production indexes if prompted by Firestore, accessibility review, abuse prevention, and end-to-end mobile/desktop testing still need implementation and verification. This repository has not been deployed or runtime-tested in production.
