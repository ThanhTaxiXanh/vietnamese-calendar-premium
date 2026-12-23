import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

/// Encrypted envelope produced by [CryptoService.encryptJson].
class EncryptedEnvelope {
  final int version;
  final String alg;
  final String nonce; // base64
  final String cipherText; // base64
  final String mac; // base64

  const EncryptedEnvelope({
    this.version = 1,
    this.alg = 'AES-256-GCM',
    required this.nonce,
    required this.cipherText,
    required this.mac,
  });

  Map<String, dynamic> toJson() => {
        'v': version,
        'alg': alg,
        'nonce': nonce,
        'cipherText': cipherText,
        'mac': mac,
      };

  factory EncryptedEnvelope.fromJson(Map<String, dynamic> json) =>
      EncryptedEnvelope(
        version: json['v'] as int? ?? 1,
        alg: json['alg'] as String? ?? 'AES-256-GCM',
        nonce: json['nonce'] as String,
        cipherText: json['cipherText'] as String,
        mac: json['mac'] as String,
      );

  String toJsonString() => jsonEncode(toJson());
  factory EncryptedEnvelope.fromJsonString(String s) =>
      EncryptedEnvelope.fromJson(jsonDecode(s) as Map<String, dynamic>);
}

/// Device identity keys (not sent to any server; the public keys are
/// uploaded for device linking).
class DeviceIdentity {
  final String deviceId;
  final SimpleKeyPair encryptionKeyPair;
  final SimpleKeyPair signingKeyPair;
  final SimplePublicKey encryptionPublicKey;
  final SimplePublicKey signingPublicKey;

  const DeviceIdentity({
    required this.deviceId,
    required this.encryptionKeyPair,
    required this.signingKeyPair,
    required this.encryptionPublicKey,
    required this.signingPublicKey,
  });
}

/// Result of wrapping the account master key for another device.
class KeyEnvelope {
  final String ephemeralPublicKey; // base64 X25519 public key of the sender
  final EncryptedEnvelope envelope;
  const KeyEnvelope({required this.ephemeralPublicKey, required this.envelope});

  Map<String, dynamic> toJson() => {
        'ephemeralPublicKey': ephemeralPublicKey,
        'envelope': envelope.toJson(),
      };

  factory KeyEnvelope.fromJson(Map<String, dynamic> json) => KeyEnvelope(
        ephemeralPublicKey: json['ephemeralPublicKey'] as String,
        envelope:
            EncryptedEnvelope.fromJson(json['envelope'] as Map<String, dynamic>),
      );
}

/// End-to-end encryption primitives. Uses only the well-reviewed
/// implementations from package:cryptography (X25519, Ed25519,
/// AES-256-GCM, HKDF-SHA-256, PBKDF2-HMAC-SHA-256). No custom cipher is
/// implemented here.
///
/// Security notes:
/// - AES-256-GCM provides confidentiality and integrity; every encryption
///   uses a fresh 96-bit random nonce.
/// - Additional authenticated data (AAD) binds ciphertext to its context
///   (collection, record id, device ids), preventing record swapping.
/// - Metadata that a sync server can still observe: account id, device id,
///   collection name, record id, version, tombstone flag, timestamps,
///   ciphertext size and request timing. The plaintext content stays
///   encrypted on the device.
class CryptoService {
  CryptoService._();

  static final X25519 _x25519 = X25519();
  static final Ed25519 _ed25519 = Ed25519();
  static final AesGcm _aes = AesGcm.with256bits();
  static final Hkdf _hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32);
  static final Pbkdf2 _pbkdf2 = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: 50000,
    bits: 256,
  );
  static final Random _random = Random.secure();

  static Uint8List randomBytes(int length) {
    final out = Uint8List(length);
    for (var i = 0; i < length; i++) {
      out[i] = _random.nextInt(256);
    }
    return out;
  }

  static String randomHex(int bytes) =>
      randomBytes(bytes).map((b) => b.toRadixString(16).padLeft(2, '0')).join();

  static SecretKey randomSecretKey() => SecretKey(randomBytes(32));

  // ---------------------------------------------------------------- identity

  static Future<DeviceIdentity> generateIdentity() async {
    final enc = await _x25519.newKeyPair();
    final sign = await _ed25519.newKeyPair();
    return DeviceIdentity(
      deviceId: randomHex(16),
      encryptionKeyPair: enc,
      signingKeyPair: sign,
      encryptionPublicKey: await enc.extractPublicKey(),
      signingPublicKey: await sign.extractPublicKey(),
    );
  }

  static Future<String> sign(DeviceIdentity identity, String message) async {
    final sig = await _ed25519.sign(
      utf8.encode(message),
      keyPair: identity.signingKeyPair,
    );
    return base64Encode(sig.bytes);
  }

  static Future<bool> verify(
    String message,
    String signatureBase64,
    List<int> publicKeyBytes,
  ) async {
    try {
      return await _ed25519.verify(
        utf8.encode(message),
        signature: Signature(base64Decode(signatureBase64), publicKey: SimplePublicKey(publicKeyBytes, type: KeyPairType.ed25519)),
      );
    } catch (_) {
      return false;
    }
  }

  // ------------------------------------------------------------ recovery key

  static const String _base32Alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';

  /// Base32 (RFC 4648, no padding) without ambiguous digits.
  static String base32Encode(List<int> data) {
    final buffer = StringBuffer();
    var bits = 0;
    var value = 0;
    for (final byte in data) {
      value = (value << 8) | byte;
      bits += 8;
      while (bits >= 5) {
        buffer.write(_base32Alphabet[(value >> (bits - 5)) & 31]);
        bits -= 5;
      }
    }
    if (bits > 0) {
      buffer.write(_base32Alphabet[(value << (5 - bits)) & 31]);
    }
    return buffer.toString();
  }

  static Uint8List base32Decode(String input) {
    final cleaned = input.toUpperCase().replaceAll(RegExp(r'[^A-Z2-7]'), '');
    final out = <int>[];
    var bits = 0;
    var value = 0;
    for (final rune in cleaned.codeUnits) {
      final idx = _base32Alphabet.indexOf(String.fromCharCode(rune));
      if (idx < 0) throw const FormatException('Mã khôi phục không hợp lệ');
      value = (value << 5) | idx;
      bits += 5;
      if (bits >= 8) {
        out.add((value >> (bits - 8)) & 255);
        bits -= 8;
      }
    }
    return Uint8List.fromList(out);
  }

  /// Generates a 256-bit recovery key formatted as 13 groups of 4 characters.
  static String generateRecoveryKey() {
    final encoded = base32Encode(randomBytes(32));
    final groups = <String>[];
    for (var i = 0; i < encoded.length; i += 4) {
      groups.add(encoded.substring(i, i + 4 > encoded.length ? encoded.length : i + 4));
    }
    return groups.join('-');
  }

  static Uint8List _recoveryKeyBytes(String recoveryKey) {
    final bytes = base32Decode(recoveryKey);
    if (bytes.length < 32) {
      throw const FormatException('Mã khôi phục phải có ít nhất 32 byte');
    }
    return Uint8List.sublistView(bytes, 0, 32);
  }

  /// Derives the key that encrypts the master key in the recovery envelope.
  static Future<SecretKey> recoveryWrapKey(String recoveryKey) async {
    final derived = await _hkdf.deriveKey(
      secretKey: SecretKey(_recoveryKeyBytes(recoveryKey)),
      nonce: utf8.encode('lichviet-recovery-v1'),
      info: utf8.encode('recovery-wrap'),
    );
    return derived;
  }

  /// Verifier sent to the server so it can check a recovery key without
  /// learning it. It is an HMAC over the account id with a derived key.
  static Future<String> recoveryVerifier(
      String recoveryKey, String accountId) async {
    final verifyKey = await _hkdf.deriveKey(
      secretKey: SecretKey(_recoveryKeyBytes(recoveryKey)),
      nonce: utf8.encode('lichviet-recovery-v1'),
      info: utf8.encode('recovery-verify'),
    );
    final mac = await Hmac.sha256().calculateMac(
      utf8.encode('verify:$accountId'),
      secretKey: verifyKey,
    );
    return base64Encode(mac.bytes);
  }

  // ------------------------------------------------------------- encryption

  static Future<EncryptedEnvelope> encryptBytes(
    List<int> plainBytes,
    SecretKey key, {
    required String aad,
  }) async {
    final nonce = randomBytes(12);
    final box = await _aes.encrypt(
      plainBytes,
      secretKey: key,
      nonce: nonce,
      aad: utf8.encode(aad),
    );
    return EncryptedEnvelope(
      nonce: base64Encode(nonce),
      cipherText: base64Encode(box.cipherText),
      mac: base64Encode(box.mac.bytes),
    );
  }

  static Future<Uint8List> decryptBytes(
    EncryptedEnvelope envelope,
    SecretKey key, {
    required String aad,
  }) async {
    if (envelope.alg != 'AES-256-GCM' || envelope.version != 1) {
      throw const FormatException('Định dạng mã hóa không được hỗ trợ');
    }
    final box = SecretBox(
      base64Decode(envelope.cipherText),
      nonce: base64Decode(envelope.nonce),
      mac: Mac(base64Decode(envelope.mac)),
    );
    final clear = await _aes.decrypt(
      box,
      secretKey: key,
      aad: utf8.encode(aad),
    );
    return Uint8List.fromList(clear);
  }

  static Future<EncryptedEnvelope> encryptJson(
    Object json,
    SecretKey key, {
    required String aad,
  }) =>
      encryptBytes(utf8.encode(jsonEncode(json)), key, aad: aad);

  static Future<Map<String, dynamic>> decryptJson(
    EncryptedEnvelope envelope,
    SecretKey key, {
    required String aad,
  }) async {
    final clear = await decryptBytes(envelope, key, aad: aad);
    return jsonDecode(utf8.decode(clear)) as Map<String, dynamic>;
  }

  // ------------------------------------------------------------ device link

  /// Wraps [masterKey] for a recipient device using X25519 + HKDF + AES-GCM.
  /// [senderKeyPair] is a fresh ephemeral key pair of the linking device.
  static Future<KeyEnvelope> wrapMasterKey({
    required SecretKey masterKey,
    required SimpleKeyPair senderKeyPair,
    required SimplePublicKey recipientPublicKey,
    required String aad,
  }) async {
    final shared = await _x25519.sharedSecretKey(
      keyPair: senderKeyPair,
      remotePublicKey: recipientPublicKey,
    );
    final sharedBytes = await shared.extractBytes();
    final derived = await _hkdf.deriveKey(
      secretKey: SecretKey(sharedBytes),
      nonce: utf8.encode(aad),
      info: utf8.encode('device-link-v1'),
    );
    final mkBytes = await masterKey.extractBytes();
    final envelope = await encryptJson(
      {'masterKey': base64Encode(mkBytes)},
      derived,
      aad: aad,
    );
    final senderPublic = await senderKeyPair.extractPublicKey();
    return KeyEnvelope(
      ephemeralPublicKey: base64Encode(senderPublic.bytes),
      envelope: envelope,
    );
  }

  /// Unwraps a master key envelope addressed to [recipientKeyPair].
  static Future<SecretKey> unwrapMasterKey({
    required KeyEnvelope wrapped,
    required SimpleKeyPair recipientKeyPair,
    required String aad,
  }) async {
    final senderPublic = SimplePublicKey(
      base64Decode(wrapped.ephemeralPublicKey),
      type: KeyPairType.x25519,
    );
    final shared = await _x25519.sharedSecretKey(
      keyPair: recipientKeyPair,
      remotePublicKey: senderPublic,
    );
    final sharedBytes = await shared.extractBytes();
    final derived = await _hkdf.deriveKey(
      secretKey: SecretKey(sharedBytes),
      nonce: utf8.encode(aad),
      info: utf8.encode('device-link-v1'),
    );
    final json = await decryptJson(wrapped.envelope, derived, aad: aad);
    return SecretKey(base64Decode(json['masterKey'] as String));
  }

  static Future<SimpleKeyPair> newEphemeralKeyPair() => _x25519.newKeyPair();

  // ----------------------------------------------------------- passphrases

  static Future<SecretKey> deriveKeyFromPassphrase(
    String passphrase,
    List<int> salt,
  ) =>
      _pbkdf2.deriveKey(
        secretKey: SecretKey(utf8.encode(passphrase)),
        nonce: salt,
      );

  static Future<String> sha256Hex(List<int> data) async {
    final hash = await Sha256().hash(data);
    return hash.bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }
}
