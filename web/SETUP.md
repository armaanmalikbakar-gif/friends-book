# Friends Book website

The responsive website lives in `web/` and uses Firebase project `friends-book-9c249`. The web client configuration is committed in `web/firebase-config.js`; it contains public Firebase client identifiers only. Never commit service-account JSON, private keys, or admin credentials.

## Website features now present

- Responsive white, gray and navy-blue interface.
- Email/password registration, sign-in and password reset.
- Profile editing with profile-photo upload and visible post avatars.
- Text, photo and video posts; live feed; likes; comments; sharing and saved posts.
- Stories that expire after 24 hours.
- People search, friend requests, friends list and accepted-friend messaging.
- In-app notifications.
- Groups, pages and events.
- Video discovery screen.
- Post reporting and member blocking/unblocking controls.
- Firestore rules that restrict reports, block records, and prevent friend requests and chat access when either member has blocked the other.

## Required Firebase Console checks

Before launch, the project owner must verify these in Firebase Console:

1. **Authentication → Sign-in method:** enable Email/Password.
2. **Firestore Database:** create the database in the intended region if it does not exist.
3. **Storage:** enable the default bucket if photo/video uploads are required. Check current plan and billing limits first.
4. **Authentication → Settings → Authorized domains:** add the final Firebase Hosting domain and any custom domain.
5. **Hosting:** ensure Firebase Hosting is enabled and the default Hosting site exists.
6. Review billing alerts, quotas, abuse protections and project ownership.

## Publish database and Storage rules

The latest rules are in the repository root as `firestore.rules` and `storage.rules`. Review them and test them with the Firebase Emulator Suite before publishing. From a trusted computer with Node.js and Firebase CLI:

```bash
npm install -g firebase-tools
firebase login
firebase use friends-book-9c249
firebase deploy --only firestore:rules,storage --project friends-book-9c249
```

Do not replace production rules until the test project or emulator checks pass.

## Website deployment

The repository includes `.firebaserc` and a GitHub Actions workflow at `.github/workflows/firebase-hosting.yml`. After authentication is configured, it validates the website JavaScript and deploys Hosting plus the current Firestore and Storage rules when relevant files change on `main`.

**One owner-only step is still required:** add a GitHub Actions repository secret named `FIREBASE_SERVICE_ACCOUNT_FRIENDS_BOOK_9C249` containing a deployment service-account JSON key for project `friends-book-9c249`. The service account must have the project permissions needed to deploy Firebase Hosting, Firestore rules and Storage rules. Create/manage it through the project's Google Cloud IAM settings, then paste the JSON directly into GitHub → repository Settings → Secrets and variables → Actions → New repository secret. Never send the key in chat, paste it into an issue, or commit it to the repository. If you do not want a long-lived key in GitHub, deploy from a trusted computer using Firebase CLI while signed in as an authorized project owner instead.

The workflow has already run its JavaScript syntax check successfully, but deployment stopped because this secret is not configured yet. After the secret is added, run the workflow manually from GitHub Actions. The workflow must finish successfully before a public URL can be considered live. Confirm the actual Hosting URL in Firebase Console → Hosting.

## Still required before calling the website production-ready

- Run the website against the real Firebase project and test registration, sign-in, reset, profile/photo upload, posts, likes, comments, stories, friend requests, chats, reports, blocks, groups, pages, events and video feed with two separate test accounts.
- Run Firestore and Storage security-rule tests in the Firebase Emulator Suite, including unauthorized access and blocked-user cases.
- Confirm required Firestore indexes from actual runtime queries and deploy them if needed.
- Add an administrator-only moderation process for reports. Reports are currently write-only to ordinary users; there is no admin moderation dashboard or automated review service.
- Add account privacy controls, account deletion and data export. These are not implemented yet.
- Add server-side push notifications, abuse/rate limiting, spam protection and an operational support/contact process.
- Complete accessibility, responsive browser, performance and privacy-policy/legal review.

The code changes in GitHub do not themselves deploy Hosting or publish Firebase rules. Do not announce the website as launched until the live deployment and end-to-end tests have passed.
