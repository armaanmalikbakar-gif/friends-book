# Friends Book website setup

The website frontend is in `web/`. It uses the existing Firebase project `friends-book-9c249`, separately from any other project.

## One-time Firebase Web App setup

1. Open Firebase Console and select **friends-book-9c249**.
2. Open Project settings → General → Your apps → Add app → Web.
3. Register the web app as **Friends Book Website**. Do not create a new Firebase project.
4. Copy the Web App ID (the value beginning with `1:` and containing `:web:`).
5. Open `web/firebase-config.js` in this repository and replace only `PASTE_FIREBASE_WEB_APP_ID_HERE` with that Web App ID. The other client configuration values are already filled in.
6. In Authentication → Settings → Authorized domains, ensure the eventual website domain is listed.
7. In Authentication → Sign-in method, enable Email/Password.
8. Ensure Cloud Firestore and Storage are enabled. Review and deploy the repository's Firestore and Storage rules only after reviewing them for the production use case.

## Deploy to Firebase Hosting

From a machine with Node.js and Firebase CLI installed, run:

```bash
npm install -g firebase-tools
firebase login
firebase use friends-book-9c249
firebase deploy --only hosting
```

The first successful Hosting deployment prints the public website URL.

## Current website functionality

- Responsive white / gray / navy-blue layout.
- Firebase email/password registration, sign-in, and password reset (after Web App ID setup).
- User profile document creation in Firestore.
- Live Firestore feed and text-only post publishing.
- Like/unlike with Firestore transactions.

## Still to build and verify

Photo/video uploads, comments and replies, friend requests and lists, messaging UI, stories, groups, pages, notifications, profile editing, privacy controls, moderation, admin tools, and full mobile/desktop testing. The website is not production-ready until these modules and security rules are tested.
