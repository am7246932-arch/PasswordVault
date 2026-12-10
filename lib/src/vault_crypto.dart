
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:path_provider/path_provider.dart';

class VaultCrypto {
  static const int iterations = 210000;

  final AesGcm _aes = AesGcm.with256bits();

  final Pbkdf2 _kdf = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: iterations,
    bits: 256,
  );

  late List<int> _salt;
  late SecretKey _key;
  bool _ready = false;

  List<int> _randomBytes(int n) {
    final random = Random.secure();
    return List<int>.generate(n, (_) => random.nextInt(256));
  }

  Future<SecretKey> _derive(
    String password,
    List<int> salt,
  ) {
    return _kdf.deriveKey(
      secretKey: SecretKey(utf8.encode(password)),
      nonce: salt,
    );
  }

  Future<File> get _file async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/password_vault.pvlt');
  }

  Future<bool> exists() async {
    return (await _file).exists();
  }

  Map<String, dynamic> _createEnvelope(
    SecretBox box,
    List<int> salt,
  ) {
    return {
      'format': 'password-vault',
      'version': 1,
      'kdf': 'PBKDF2-HMAC-SHA256',
      'iterations': iterations,
      'cipher': 'AES-256-GCM',
      'salt': base64Encode(salt),
      'nonce': base64Encode(box.nonce),
      'cipherText': base64Encode(box.cipherText),
      'mac': base64Encode(box.mac.bytes),
    };
  }

  Future<void> create(String masterPassword) async {
    _salt = _randomBytes(16);
    _key = await _derive(masterPassword, _salt);
    _ready = true;

    await save([]);
  }

  Future<List<Map<String, dynamic>>> unlock(
    String masterPassword,
  ) async {
    final envelope = jsonDecode(
      await (await _file).readAsString(),
    ) as Map<String, dynamic>;

    final salt = base64Decode(envelope['salt'] as String);
    final key = await _derive(masterPassword, salt);

    final box = SecretBox(
      base64Decode(envelope['cipherText'] as String),
      nonce: base64Decode(envelope['nonce'] as String),
      mac: Mac(base64Decode(envelope['mac'] as String)),
    );

    final clear = await _aes.decrypt(
      box,
      secretKey: key,
    );

    final list = jsonDecode(
      utf8.decode(clear),
    ) as List<dynamic>;

    _salt = salt;
    _key = key;
    _ready = true;

    return list
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  Future<void> save(
    List<Map<String, dynamic>> entries,
  ) async {
    if (!_ready) {
      throw StateError('Vault is locked');
    }

    final box = await _aes.encrypt(
      utf8.encode(jsonEncode(entries)),
      secretKey: _key,
      nonce: _randomBytes(12),
    );

    final envelope = _createEnvelope(box, _salt);

    await (await _file).writeAsString(
      jsonEncode(envelope),
      flush: true,
    );
  }

  /// Changes the master password while preserving all vault data.
  Future<void> changeMasterPassword(
    String oldPassword,
    String newPassword,
  ) async {
    if (!_ready) {
      throw StateError('Vault is locked');
    }

    final vaultFile = await _file;

    if (!await vaultFile.exists()) {
      throw const FormatException('Vault file not found');
    }

    final envelope = jsonDecode(
      await vaultFile.readAsString(),
    ) as Map<String, dynamic>;

    if (envelope['format'] != 'password-vault' ||
        envelope['version'] != 1) {
      throw const FormatException('Unsupported vault format');
    }

    final oldSalt = base64Decode(envelope['salt'] as String);
    final oldKey = await _derive(oldPassword, oldSalt);

    final oldBox = SecretBox(
      base64Decode(envelope['cipherText'] as String),
      nonce: base64Decode(envelope['nonce'] as String),
      mac: Mac(base64Decode(envelope['mac'] as String)),
    );

    final clearData = await _aes.decrypt(
      oldBox,
      secretKey: oldKey,
    );

    final newSalt = _randomBytes(16);
    final newKey = await _derive(newPassword, newSalt);

    final newBox = await _aes.encrypt(
      clearData,
      secretKey: newKey,
      nonce: _randomBytes(12),
    );

    final newEnvelope = _createEnvelope(
      newBox,
      newSalt,
    );

    final tempFile = File('${vaultFile.path}.tmp');
    final backupFile = File('${vaultFile.path}.backup');

    await tempFile.writeAsString(
      jsonEncode(newEnvelope),
      flush: true,
    );

    var originalMoved = false;

    try {
      if (await backupFile.exists()) {
        await backupFile.delete();
      }

      await vaultFile.rename(backupFile.path);
      originalMoved = true;

      await tempFile.rename(vaultFile.path);

      if (await backupFile.exists()) {
        await backupFile.delete();
      }
    } catch (_) {
      if (originalMoved &&
          !await vaultFile.exists() &&
          await backupFile.exists()) {
        await backupFile.rename(vaultFile.path);
      }

      rethrow;
    } finally {
      if (await tempFile.exists()) {
        await tempFile.delete();
      }
    }

    _salt = newSalt;
    _key = newKey;
    _ready = true;
  }

  Future<void> importBackup(
    List<int> bytes,
    String masterPassword,
  ) async {
    final envelope = jsonDecode(
      utf8.decode(bytes),
    ) as Map<String, dynamic>;

    if (envelope['format'] != 'password-vault' ||
        envelope['version'] != 1) {
      throw const FormatException(
        'Unsupported backup format',
      );
    }

    final salt = base64Decode(envelope['salt'] as String);
    final key = await _derive(masterPassword, salt);

    final box = SecretBox(
      base64Decode(envelope['cipherText'] as String),
      nonce: base64Decode(envelope['nonce'] as String),
      mac: Mac(base64Decode(envelope['mac'] as String)),
    );

    final clear = await _aes.decrypt(
      box,
      secretKey: key,
    );

    final list = jsonDecode(
      utf8.decode(clear),
    ) as List<dynamic>;

    _salt = salt;
    _key = key;
    _ready = true;

    await save(
      list.map((e) => Map<String, dynamic>.from(e as Map)).toList(),
    );
  }

  Future<File> backupFile() => _file;

  // --------------------------------------------------
  // Encrypted password recovery
  // --------------------------------------------------

  /// Generates a strong random recovery code.
  String generateRecoveryCode() {
    const chars =
        'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789';

    final random = Random.secure();

    return List.generate(
      32,
      (_) => chars[random.nextInt(chars.length)],
    ).join();
  }

  /// Encrypts a password using a separate recovery code.
  /// Returns the generated .pvrec file.
  Future<File> createRecoveryFile(
    String password,
    String recoveryCode,
  ) async {
    if (password.isEmpty) {
      throw ArgumentError('Password cannot be empty');
    }

    if (recoveryCode.length < 12) {
      throw ArgumentError(
        'Recovery code must contain at least 12 characters',
      );
    }

    final salt = _randomBytes(16);
    final key = await _derive(recoveryCode, salt);

    final box = await _aes.encrypt(
      utf8.encode(password),
      secretKey: key,
      nonce: _randomBytes(12),
    );

    final envelope = {
      'format': 'password-recovery',
      'version': 1,
      'kdf': 'PBKDF2-HMAC-SHA256',
      'iterations': iterations,
      'cipher': 'AES-256-GCM',
      'salt': base64Encode(salt),
      'nonce': base64Encode(box.nonce),
      'cipherText': base64Encode(box.cipherText),
      'mac': base64Encode(box.mac.bytes),
    };

    final dir = await getApplicationDocumentsDirectory();

    final file = File(
      '${dir.path}/password_recovery_${DateTime.now().microsecondsSinceEpoch}.pvrec',
    );

    await file.writeAsString(
      jsonEncode(envelope),
      flush: true,
    );

    return file;
  }

  /// Decrypts a recovery file and returns the recovered password.
  Future<String> restoreRecoveryPassword(
    List<int> bytes,
    String recoveryCode,
  ) async {
    final decoded = jsonDecode(
      utf8.decode(bytes),
    );

    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid recovery file');
    }

    final envelope = decoded;

    if (envelope['format'] != 'password-recovery' ||
        envelope['version'] != 1 ||
        envelope['kdf'] != 'PBKDF2-HMAC-SHA256' ||
        envelope['cipher'] != 'AES-256-GCM' ||
        envelope['iterations'] != iterations) {
      throw const FormatException(
        'Unsupported recovery file',
      );
    }

    final salt = base64Decode(envelope['salt'] as String);
    final key = await _derive(recoveryCode, salt);

    final box = SecretBox(
      base64Decode(envelope['cipherText'] as String),
      nonce: base64Decode(envelope['nonce'] as String),
      mac: Mac(base64Decode(envelope['mac'] as String)),
    );

    final clear = await _aes.decrypt(
      box,
      secretKey: key,
    );

    return utf8.decode(clear);
  }

  void lock() {
    _ready = false;
  }
}
