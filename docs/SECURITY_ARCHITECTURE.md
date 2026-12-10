# Security architecture

## Implemented
- Vault JSON is encrypted before writing to app-private storage.
- Key derivation: PBKDF2-HMAC-SHA256, 210,000 iterations, 256-bit output.
- Encryption: AES-256-GCM with a fresh 96-bit nonce for each save.
- Salt, nonce and authentication tag are stored with ciphertext.
- Master password is not persisted.
- Export shares the encrypted vault envelope.

## Hardening required
This is not an audited password manager. Master password and decrypted entries exist in process memory while unlocked. Add background auto-lock, clipboard clearing, secure-screen protection and biometric unlock after threat-model review. Add schema migration, corrupted-backup tests, fuzzing and independent security review before production.
