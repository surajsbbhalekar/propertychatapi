# Spot365 mobile
Fresh Flutter foundation. Backend: propertychatbackend, spot365/phase1-chat-first.

Generate native platform scaffolding once: flutter create --project-name spot365 --platforms=android,ios .
Then flutter pub get and flutter run --dart-define=API_BASE_URL=https://YOUR_HOST/api
For Android emulator local testing use http://10.0.2.2:8000/api (debug cleartext configuration may be required).
Phase 1: mobile/password login, secure token storage, session restore, logout. Google sign-in and feature screens pending. No legacy app code reused.
