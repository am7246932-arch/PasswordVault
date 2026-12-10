\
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
    final r = Random.secure();
    return List<int>.generate(n, (_) => r.nextInt(256));
  }

  Future<SecretKey> _derive(String password, List<int> salt) =>
      _kdf.deriveKey(secretKey: SecretKey(utf8.encode(password)), nonce: salt);

  Future<File> get _file async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/password_vault.pvlt');
  }

  Future<bool> exists() async => (await _file).exists();

  Future<void> create(String masterPassword) async {
    _salt = _randomBytes(16);
    _key = await _derive(masterPassword, _salt);
    _ready = true;
    await save([]);
  }

  Future<List<Map<String, dynamic>>> unlock(String masterPassword) async {
    final envelope = jsonDecode(await (await _file).readAsString()) as Map<String, dynamic>;
    final salt = base64Decode(envelope['salt'] as String);
    final key = await _derive(masterPassword, salt);
    final box = SecretBox(
      base64Decode(envelope['cipherText'] as String),
      nonce: base64Decode(envelope['nonce'] as String),
      mac: Mac(base64Decode(envelope['mac'] as String)),
    );
    final clear = await _aes.decrypt(box, secretKey: key);
    _salt = salt;
    _key = key;
    _ready = true;
    final list = jsonDecode(utf8.decode(clear)) as List<dynamic>;
    return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<void> save(List<Map<String, dynamic>> entries) async {
    if (!_ready) throw StateError('Vault is locked');
    final box = await _aes.encrypt(
      utf8.encode(jsonEncode(entries)),
      secretKey: _key,
      nonce: _randomBytes(12),
    );
    final envelope = {
      'format': 'password-vault',
      'version': 1,
      'kdf': 'PBKDF2-HMAC-SHA256',
      'iterations': iterations,
      'cipher': 'AES-256-GCM',
      'salt': base64Encode(_salt),
      'nonce': base64Encode(box.nonce),
      'cipherText': base64Encode(box.cipherText),
      'mac': base64Encode(box.mac.bytes),
    };
    await (await _file).writeAsString(jsonEncode(envelope), flush: true);
  }

  Future<void> importBackup(List<int> bytes, String masterPassword) async {
    final env = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    if (env['format'] != 'password-vault' || env['version'] != 1) {
      throw const FormatException('Unsupported backup format');
    }
    final salt = base64Decode(env['salt'] as String);
    final key = await _derive(masterPassword, salt);
    final box = SecretBox(
      base64Decode(env['cipherText'] as String),
      nonce: base64Decode(env['nonce'] as String),
      mac: Mac(base64Decode(env['mac'] as String)),
    );
    final clear = await _aes.decrypt(box, secretKey: key);
    final list = jsonDecode(utf8.decode(clear)) as List<dynamic>;
    _salt = salt;
    _key = key;
    _ready = true;
    await save(list.map((e) => Map<String, dynamic>.from(e as Map)).toList());
  }

  Future<File> backupFile() => _file;
  void lock() => _ready = false;
}
