import 'dart:convert';

import '../models/event_models.dart';
import '../models/note_models.dart';
import '../security/crypto_service.dart';

/// Supported backup format versions.
class BackupFormat {
  static const String formatName = 'lichviet-backup';
  static const int currentVersion = 1;
}

/// Plain (unencrypted) backup envelope.
class BackupFile {
  final String format;
  final int formatVersion;
  final DateTime exportedAt;
  final String appVersion;
  final bool encrypted;
  final String? kdf;
  final String? salt;
  final int? kdfIterations;

  /// For plain backups: the data map. For encrypted backups: null.
  final Map<String, dynamic>? data;

  /// For encrypted backups: the encrypted envelope.
  final EncryptedEnvelope? envelope;

  /// SHA-256 of the canonical plaintext payload (integrity check).
  final String checksum;

  const BackupFile({
    required this.format,
    required this.formatVersion,
    required this.exportedAt,
    required this.appVersion,
    required this.encrypted,
    required this.checksum,
    this.kdf,
    this.salt,
    this.kdfIterations,
    this.data,
    this.envelope,
  });

  Map<String, dynamic> toJson() => {
        'format': format,
        'formatVersion': formatVersion,
        'exportedAt': exportedAt.toIso8601String(),
        'appVersion': appVersion,
        'encrypted': encrypted,
        if (kdf != null) 'kdf': kdf,
        if (salt != null) 'salt': salt,
        if (kdfIterations != null) 'kdfIterations': kdfIterations,
        if (data != null) 'data': data,
        if (envelope != null) 'envelope': envelope!.toJson(),
        'checksum': checksum,
      };

  factory BackupFile.fromJson(Map<String, dynamic> json) {
    if (json['format'] != BackupFormat.formatName) {
      throw const FormatException('Tệp không phải bản sao lưu Lịch Việt Nam');
    }
    final version = json['formatVersion'];
    if (version is! int) {
      throw const FormatException('Thiếu phiên bản định dạng');
    }
    if (version > BackupFormat.currentVersion) {
      throw FormatException(
          'Phiên bản bản sao lưu $version mới hơn phiên bản ứng dụng hỗ trợ '
          '(${BackupFormat.currentVersion})');
    }
    return BackupFile(
      format: BackupFormat.formatName,
      formatVersion: version,
      exportedAt: DateTime.tryParse(json['exportedAt'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      appVersion: json['appVersion'] as String? ?? 'unknown',
      encrypted: json['encrypted'] == true,
      kdf: json['kdf'] as String?,
      salt: json['salt'] as String?,
      kdfIterations: json['kdfIterations'] as int?,
      data: json['data'] == null
          ? null
          : Map<String, dynamic>.from(json['data'] as Map),
      envelope: json['envelope'] == null
          ? null
          : EncryptedEnvelope.fromJson(
              Map<String, dynamic>.from(json['envelope'] as Map)),
      checksum: json['checksum'] as String? ?? '',
    );
  }
}

/// Data that goes into a backup. Only personal data is included; static
/// bundled data (prayers, festivals) is restored from the app itself.
class BackupData {
  final List<PersonalEvent> events;
  final List<NoteItem> notes;
  final List<String> favoritePrayerIds;
  final Map<String, String> settings;

  const BackupData({
    this.events = const [],
    this.notes = const [],
    this.favoritePrayerIds = const [],
    this.settings = const {},
  });

  Map<String, dynamic> toJson() => {
        'events': events.map((e) => e.toJson()).toList(),
        'notes': notes.map((e) => e.toJson()).toList(),
        'favoritePrayerIds': favoritePrayerIds,
        'settings': settings,
      };

  factory BackupData.fromJson(Map<String, dynamic> json) => BackupData(
        events: (json['events'] as List<dynamic>? ?? const [])
            .whereType<Map>()
            .map((e) => PersonalEvent.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        notes: (json['notes'] as List<dynamic>? ?? const [])
            .whereType<Map>()
            .map((e) => NoteItem.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        favoritePrayerIds:
            (json['favoritePrayerIds'] as List<dynamic>? ?? const [])
                .map((e) => e.toString())
                .toList(),
        settings: Map<String, String>.from(
            json['settings'] as Map? ?? const <String, String>{}),
      );
}

/// Result of validating a backup file before restore.
class BackupValidation {
  final bool valid;
  final String message;
  final bool encrypted;
  final int eventCount;
  final int noteCount;
  const BackupValidation({
    required this.valid,
    required this.message,
    this.encrypted = false,
    this.eventCount = 0,
    this.noteCount = 0,
  });
}

/// Backup, restore, integrity and version checks.
///
/// No method uploads data anywhere. Files are returned as strings and the
/// caller decides where to store or share them.
class BackupService {
  BackupService._();

  static String? _canonicalJson(Object? value) {
    // jsonEncode of maps built in a fixed order is deterministic; we encode
    // the data map as stored in the file.
    return jsonEncode(value);
  }

  static Future<BackupFile> buildPlainBackup(
    BackupData data, {
    String appVersion = '1.0.0',
  }) async {
    final dataMap = data.toJson();
    final checksum = await CryptoService.sha256Hex(utf8.encode(_canonicalJson(dataMap)!));
    return BackupFile(
      format: BackupFormat.formatName,
      formatVersion: BackupFormat.currentVersion,
      exportedAt: DateTime.now(),
      appVersion: appVersion,
      encrypted: false,
      data: dataMap,
      checksum: checksum,
    );
  }

  static Future<String> exportPlainJson(
    BackupData data, {
    String appVersion = '1.0.0',
  }) async {
    final file = await buildPlainBackup(data, appVersion: appVersion);
    return const JsonEncoder.withIndent('  ').convert(file.toJson());
  }

  /// Encrypted backup with a passphrase (PBKDF2-HMAC-SHA-256 + AES-256-GCM).
  static Future<String> exportEncryptedJson(
    BackupData data, {
    required String passphrase,
    String appVersion = '1.0.0',
  }) async {
    if (passphrase.length < 8) {
      throw ArgumentError('Mật khẩu bảo vệ cần tối thiểu 8 ký tự');
    }
    final dataMap = data.toJson();
    final checksum = await CryptoService.sha256Hex(utf8.encode(_canonicalJson(dataMap)!));
    final salt = CryptoService.randomBytes(16);
    final key = await CryptoService.deriveKeyFromPassphrase(passphrase, salt);
    final envelope = await CryptoService.encryptJson(
      {'data': dataMap, 'checksum': checksum},
      key,
      aad: 'lichviet-backup-v1',
    );
    final file = BackupFile(
      format: BackupFormat.formatName,
      formatVersion: BackupFormat.currentVersion,
      exportedAt: DateTime.now(),
      appVersion: appVersion,
      encrypted: true,
      kdf: 'PBKDF2-HMAC-SHA256',
      salt: base64Encode(salt),
      kdfIterations: 50000,
      envelope: envelope,
      checksum: checksum,
    );
    return const JsonEncoder.withIndent('  ').convert(file.toJson());
  }

  static BackupFile parse(String jsonText) {
    final decoded = jsonDecode(jsonText);
    if (decoded is! Map) {
      throw const FormatException('Tệp sao lưu không hợp lệ');
    }
    return BackupFile.fromJson(Map<String, dynamic>.from(decoded));
  }

  /// Validate structure, version and integrity of a plain backup.
  static Future<BackupValidation> validatePlain(String jsonText) async {
    try {
      final file = parse(jsonText);
      if (file.encrypted) {
        return const BackupValidation(
            valid: false, message: 'Bản sao lưu đã mã hóa, cần mật khẩu');
      }
      final data = file.data;
      if (data == null) {
        return const BackupValidation(
            valid: false, message: 'Thiếu dữ liệu sao lưu');
      }
      final checksum = await CryptoService.sha256Hex(
          utf8.encode(_canonicalJson(data)!));
      if (file.checksum.isNotEmpty && checksum != file.checksum) {
        return const BackupValidation(
            valid: false, message: 'Bản sao lưu bị thay đổi (sai mã kiểm tra)');
      }
      final parsed = BackupData.fromJson(data);
      return BackupValidation(
        valid: true,
        message: 'Bản sao lưu hợp lệ',
        eventCount: parsed.events.where((e) => !e.isDeleted).length,
        noteCount: parsed.notes.where((e) => !e.isDeleted).length,
      );
    } on FormatException catch (e) {
      return BackupValidation(valid: false, message: e.message);
    } catch (_) {
      return const BackupValidation(valid: false, message: 'Tệp sao lưu bị lỗi');
    }
  }

  /// Import a plain backup. Returns the data or throws [FormatException].
  static Future<BackupData> importPlain(String jsonText) async {
    final validation = await validatePlain(jsonText);
    if (!validation.valid) {
      throw FormatException(validation.message);
    }
    final file = parse(jsonText);
    return BackupData.fromJson(file.data!);
  }

  /// Decrypt an encrypted backup with [passphrase].
  static Future<BackupData> importEncrypted(
    String jsonText, {
    required String passphrase,
  }) async {
    final file = parse(jsonText);
    if (!file.encrypted || file.envelope == null || file.salt == null) {
      throw const FormatException('Tệp không phải bản sao lưu mã hóa');
    }
    if (file.kdf != 'PBKDF2-HMAC-SHA256') {
      throw const FormatException('Phương thức mã hóa không được hỗ trợ');
    }
    final key = await CryptoService.deriveKeyFromPassphrase(
      passphrase,
      base64Decode(file.salt!),
    );
    Map<String, dynamic> payload;
    try {
      payload = await CryptoService.decryptJson(
        file.envelope!,
        key,
        aad: 'lichviet-backup-v1',
      );
    } catch (_) {
      throw const FormatException('Mật khẩu không đúng hoặc tệp bị hỏng');
    }
    final data = Map<String, dynamic>.from(payload['data'] as Map);
    final checksum =
        await CryptoService.sha256Hex(utf8.encode(_canonicalJson(data)!));
    if (payload['checksum'] != checksum) {
      throw const FormatException('Bản sao lưu bị thay đổi (sai mã kiểm tra)');
    }
    return BackupData.fromJson(data);
  }
}
