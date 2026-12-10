# Build guide
1. Install Flutter stable and Android SDK.
2. Run `flutter create --platforms=android --org com.passwordvault .` once.
3. Run `flutter pub get`.
4. Run `flutter analyze` and `flutter test`.
5. Run `flutter build apk --release`.
6. Run `flutter build appbundle --release`.

GitHub Actions generates Android platform files in the runner. Configure production signing separately; never store keystores or passwords in this repository.
