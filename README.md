# Password Vault

Offline-first Android password manager built with Flutter.

**Tagline:** Your passwords. Your privacy. Your control.

## MVP features
- Master-password setup and unlock.
- Encrypted local vault using PBKDF2-HMAC-SHA256 and AES-256-GCM.
- Add, view, edit, delete and search saved accounts.
- Cryptographically secure random password generator.
- Encrypted backup export and import.
- Arabic/English interface toggle and light/dark themes.
- No account, cloud sync, telemetry or network API in the app source.

## Security notice
This is a starter MVP, not an audited password manager. The master password is not stored; if lost, the vault cannot be decrypted. Keep a separate encrypted backup. The decrypted vault exists in process memory while unlocked. Biometric unlock, auto-lock timer, clipboard clearing, autofill and independent security review remain future work. Do not use this initial build as the sole store for critical credentials until thoroughly tested.

## Build
```bash
flutter create --platforms=android --org com.passwordvault .
flutter pub get
flutter analyze
flutter test
flutter build apk --release
flutter build appbundle --release
```
GitHub Actions builds APK and AAB artifacts on push to `main` or manual dispatch.

Before Google Play publication configure final application ID, launcher/adaptive icon, signing key, target SDK, privacy policy, Data safety form, store listing and internal testing. Never commit signing keys or passwords.
