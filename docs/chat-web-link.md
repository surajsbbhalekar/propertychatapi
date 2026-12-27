# Spot365: chat synchronization, push and device linking

Apply this after the Phase 1 Flutter chat-first patch (or use the combined patch on the original repository). Matching backend is the spot365/phase1-chat-first PR. Do not deploy only the Flutter update against the old API.

- Run flutter pub get, flutter analyze and flutter test; regenerate pubspec.lock on your installed Flutter version. Device-test camera permissions and QR scan on Android/iOS. QR icon in Chats → Link web device → scan only a code opened on your own Spot365 browser → Approve.
- Background / paused app stops chat sync and heartbeat. Active sync sends only incremental message IDs and foreground typing status. An FCM hint triggers a bounded cursor refresh; messages never read from Firebase.
- FCM is disabled by default. Configure your own Firebase project with the real Android applicationId and iOS bundle ID. Add native Firebase configuration (Android google-services.json, Google Services Gradle plugin; iOS GoogleService-Info.plist and APNs capabilities/key). Configure Firebase via FlutterFire tooling for platform builds, then run flutter with --dart-define=SPOT365_FCM_ENABLED=true. Native Firebase.initializeApp uses native default configuration; verify it initializes on each device. Never commit service account JSON/private credentials. The Laravel server needs FIREBASE_CREDENTIALS pointing to its protected service account file.
- App registers its FCM token with Laravel and listens for token refresh and generic message pushes. Sign out revokes backend session and its associated device token. If FCM is disabled/unavailable, foreground polling still works; background phone notifications require FCM configuration and user permission.
- Foreground push hints do not guarantee delivery and are never treated as message authority. Verify delayed/reordered pushes, resume, network interruption, multiple devices, and logout. Google OAuth is supported on Android and Flutter Web when the OAuth configuration is supplied.

## Flutter Web Google login

Deploy the matching Laravel Flutter Web Google-auth change first. It adds `POST /api/auth/google/web-id-token` and preserves the existing Android Google endpoint and Next.js Google exchange.

Configure a Google Cloud OAuth **Web application** client and add the exact browser origin under Authorized JavaScript origins: `http://localhost:8080` for this local example; use your actual HTTPS origin in production. Laravel needs the same `GOOGLE_CLIENT_ID` and `CORS_ALLOWED_ORIGINS` including that origin. Never put the Google client secret in the Flutter app. Use a trusted HTTPS API endpoint.

```cmd
flutter pub get
flutter analyze
flutter test
flutter run -d chrome --web-port=8080 --dart-define=API_BASE_URL=https://YOUR_API_HOST/api --dart-define=APP_BASE_URL=https://YOUR_API_HOST
```

For controlled LAN debug with disposable test accounts only, the existing `--dart-define=ALLOW_LOCAL_GOOGLE_HTTP=true` opt-in permits the exact configured LAN API origin. Do not use it for real accounts or production; use HTTPS instead. Google Web login uses the official SDK button and browser event stream, then stores only the Laravel session token in the existing app session storage. Browser sessions expire after 12 hours. Test a new Google account, repeat login, legacy-email collision, blocked user, logout, canceled login and a real Chrome run. Regenerate pubspec.lock with the installed Flutter SDK (the baseline lock was already stale).

## Local two-user QA without Google

Run `php artisan spot365:qa-users` once in the matching Laravel repository, using an isolated local development database with APP_ENV=local and APP_DEBUG=true. It creates two distinct accounts with generated passwords. Keep credentials local.

```cmd
flutter pub get
flutter run -d web-server --web-port=8080 --dart-define=API_BASE_URL=http://192.168.1.6:8000/api --dart-define=APP_BASE_URL=http://192.168.1.6:8000 --dart-define=SPOT365_QA_LOGIN=true
```

Open `http://localhost:8080` in regular Chrome and an independent incognito/profile window. Choose QA User 1 in the first and QA User 2 in the second; enter each generated password once. Normal Flutter sessions and Laravel permissions are used, not fake authentication. Accounts start without precreated group memberships. Create a group, request/join/approve as applicable, and test messages with the independent users.

The panel is available only in web debug builds with explicit opt-in and the exact existing LAN API origin. It replaces the Google button only in that QA mode. Never use real credentials or a production database for this HTTP-only development mode. Omit SPOT365_QA_LOGIN to restore the normal Google sign-in screen.
