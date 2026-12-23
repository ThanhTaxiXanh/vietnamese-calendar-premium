import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:http/http.dart' as http;

import '../models/event_models.dart';
import '../models/note_models.dart';
import '../repositories/repositories.dart';
import '../security/crypto_service.dart';

class SyncException implements Exception {
  final String message;
  final String code;
  final int statusCode;
  const SyncException(this.message, {this.code = 'sync_error', this.statusCode = 0});
  @override
  String toString() => message;
}

/// Local device keys derived from secure storage.
class SyncSession {
  final DeviceIdentity identity;
  final SecretKey masterKey;
  final String accountId;
  final String serverDeviceId;
  final String token;

  const SyncSession({
    required this.identity,
    required this.masterKey,
    required this.accountId,
    required this.serverDeviceId,
    required this.token,
  });
}

class LinkingCode {
  final String code;
  final DateTime expiresAt;
  const LinkingCode(this.code, this.expiresAt);
}

class PendingLinkDevice {
  final String deviceName;
  final SimplePublicKey encryptionPublicKey;
  final SimplePublicKey signingPublicKey;
  const PendingLinkDevice({
    required this.deviceName,
    required this.encryptionPublicKey,
    required this.signingPublicKey,
  });
}

class SyncSummary {
  final int pushed;
  final int pulled;
  final int conflicts;
  const SyncSummary({this.pushed = 0, this.pulled = 0, this.conflicts = 0});
}

/// End-to-end encrypted sync client.
///
/// The server stores only encrypted records. Personal data is encrypted on
/// the device with AES-256-GCM before upload; the server sees only record
/// ids, versions, tombstones, timestamps, sizes and request times.
class SyncService {
  SyncService({
    required this.baseUrl,
    required this.events,
    required this.notes,
    required this.syncRepo,
    http.Client? client,
  }) : _client = client ?? http.Client();

  final String baseUrl;
  final EventRepository events;
  final NoteRepository notes;
  final SyncRepository syncRepo;
  final http.Client _client;

  static const String apiVersion = 'v1';

  String _url(String path) {
    final base = baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;
    return '$base/$apiVersion$path';
  }

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, dynamic> body, {
    DeviceIdentity? signer,
    String? token,
    String? deviceId,
    bool authenticated = true,
  }) async {
    final bodyJson = jsonEncode(body);
    final headers = <String, String>{'Content-Type': 'application/json'};
    if (token != null && deviceId != null && signer != null && authenticated) {
      final timestamp = (DateTime.now().millisecondsSinceEpoch ~/ 1000).toString();
      final nonce = CryptoService.randomHex(16);
      final bodyHash = await CryptoService.sha256Hex(utf8.encode(bodyJson));
      final canonical = 'POST\n/$apiVersion$path\n$timestamp\n$nonce\n$bodyHash';
      final signature = await CryptoService.sign(signer, canonical);
      headers['Authorization'] = 'Bearer $token';
      headers['X-Device-Id'] = deviceId;
      headers['X-Timestamp'] = timestamp;
      headers['X-Nonce'] = nonce;
      headers['X-Signature'] = signature;
    }
    late http.Response response;
    try {
      response = await _client
          .post(Uri.parse(_url(path)), headers: headers, body: bodyJson)
          .timeout(const Duration(seconds: 20));
    } catch (e) {
      throw SyncException('Không kết nối được máy chủ đồng bộ', code: 'network');
    }
    Map<String, dynamic> decoded;
    try {
      decoded = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      throw SyncException('Phản hồi máy chủ không hợp lệ',
          code: 'bad_response', statusCode: response.statusCode);
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final err = decoded['error'];
      final code = err is Map ? (err['code'] as String? ?? 'error') : 'error';
      final message =
          err is Map ? (err['message'] as String? ?? 'Lỗi đồng bộ') : 'Lỗi đồng bộ';
      throw SyncException(message, code: code, statusCode: response.statusCode);
    }
    return decoded;
  }

  // --------------------------------------------------------------- register

  Future<SyncSession> register({
    required DeviceIdentity identity,
    required SecretKey masterKey,
    required String recoveryKey,
    required String deviceName,
  }) async {
    final accountId = CryptoService.randomHex(16);
    final wrapKey = await CryptoService.recoveryWrapKey(recoveryKey);
    final mkBytes = await masterKey.extractBytes();
    final recoveryWrap = await CryptoService.encryptJson(
      {'masterKey': base64Encode(mkBytes)},
      wrapKey,
      aad: 'recovery-wrap:$accountId',
    );
    final verifier = await CryptoService.recoveryVerifier(recoveryKey, accountId);
    final signingPub = identity.signingPublicKey;
    final body = {
      'accountId': accountId,
      'deviceName': deviceName,
      'encryptionPublicKey': base64Encode(identity.encryptionPublicKey.bytes),
      'signingPublicKey': base64Encode(signingPub.bytes),
      'recoveryVerifier': verifier,
      'recoveryWrap': recoveryWrap.toJson(),
    };
    final res = await _post('/sync/register', body, authenticated: false);
    final session = SyncSession(
      identity: identity,
      masterKey: masterKey,
      accountId: accountId,
      serverDeviceId: res['deviceId'] as String,
      token: res['deviceToken'] as String,
    );
    await _persistSessionMeta(session);
    await syncRepo.upsertDevice(
      id: session.serverDeviceId,
      name: deviceName,
      accountId: accountId,
      publicKey: base64Encode(identity.encryptionPublicKey.bytes),
      status: 'active',
      linkedAt: DateTime.now().millisecondsSinceEpoch,
    );
    return session;
  }

  Future<void> _persistSessionMeta(SyncSession session) async {
    await syncRepo.setMeta('account_id', session.accountId);
    await syncRepo.setMeta('server_device_id', session.serverDeviceId);
    await syncRepo.setMeta('device_token', session.token);
  }

  // ------------------------------------------------------------ device link

  Future<LinkingCode> createLinkCode(SyncSession session) async {
    final res = await _post(
      '/sync/device/link',
      {'action': 'begin'},
      signer: session.identity,
      token: session.token,
      deviceId: session.serverDeviceId,
    );
    return LinkingCode(
      res['code'] as String,
      DateTime.fromMillisecondsSinceEpoch((res['expiresAt'] as num).toInt()),
    );
  }

  /// Called on the new device: sends its public keys to the link code.
  Future<void> joinWithCode({
    required String code,
    required String deviceName,
    required DeviceIdentity identity,
  }) async {
    final signingPub = identity.signingPublicKey;
    try {
      await _post(
        '/sync/device/link',
        {
          'action': 'join',
          'code': code,
          'deviceName': deviceName,
          'encryptionPublicKey': base64Encode(identity.encryptionPublicKey.bytes),
          'signingPublicKey': base64Encode(signingPub.bytes),
        },
        authenticated: false,
      );
    } on SyncException catch (e) {
      if (e.code == 'link_consumed') {
        // The other device already completed the link; claiming is fine.
        return;
      }
      rethrow;
    }
  }

  /// Called on the device that owns the account: reads the pending device.
  Future<PendingLinkDevice?> inspectLink(SyncSession session, String code) async {
    final res = await _post(
      '/sync/device/link',
      {'action': 'inspect', 'code': code},
      signer: session.identity,
      token: session.token,
      deviceId: session.serverDeviceId,
    );
    final pending = res['pendingDevice'];
    if (pending is! Map) return null;
    return PendingLinkDevice(
      deviceName: pending['deviceName'] as String? ?? '',
      encryptionPublicKey: SimplePublicKey(
        base64Decode(pending['encryptionPublicKey'] as String),
        type: KeyPairType.x25519,
      ),
      signingPublicKey: SimplePublicKey(
        base64Decode(pending['signingPublicKey'] as String),
        type: KeyPairType.ed25519,
      ),
    );
  }

  /// Called on the device that owns the account: wraps the master key for
  /// the new device and completes the link.
  Future<void> completeLink(
    SyncSession session,
    String code,
    PendingLinkDevice pending,
  ) async {
    final aad = 'device-link:${session.accountId}:$code';
    final ephemeral = await CryptoService.newEphemeralKeyPair();
    final wrapped = await CryptoService.wrapMasterKey(
      masterKey: session.masterKey,
      senderKeyPair: ephemeral,
      recipientPublicKey: pending.encryptionPublicKey,
      aad: aad,
    );
    await _post(
      '/sync/device/link',
      {
        'action': 'complete',
        'code': code,
        'aad': aad,
        'wrappedKey': wrapped.toJson(),
      },
      signer: session.identity,
      token: session.token,
      deviceId: session.serverDeviceId,
    );
    await syncRepo.upsertDevice(
      id: 'pending_$code',
      name: pending.deviceName.isEmpty ? 'Thiết bị mới' : pending.deviceName,
      status: 'linked_pending',
      linkedAt: DateTime.now().millisecondsSinceEpoch,
    );
  }

  /// Called on the new device: claims the link result and unwraps the
  /// master key locally. Returns null while the other device has not
  /// completed the link yet.
  Future<SyncSession?> claimLink({
    required String code,
    required String deviceName,
    required DeviceIdentity identity,
  }) async {
    final res = await _post(
      '/sync/device/link',
      {'action': 'claim', 'code': code, 'deviceName': deviceName},
      authenticated: false,
    );
    if (res['status'] != 'linked') return null;
    final wrappedRaw = res['wrappedKey'] as Map<String, dynamic>;
    final aad = wrappedRaw['aad'] as String;
    final envelope = KeyEnvelope.fromJson(
        Map<String, dynamic>.from(wrappedRaw['keyEnvelope'] as Map));
    final masterKey = await CryptoService.unwrapMasterKey(
      wrapped: envelope,
      recipientKeyPair: identity.encryptionKeyPair,
      aad: aad,
    );
    final session = SyncSession(
      identity: identity,
      masterKey: masterKey,
      accountId: res['accountId'] as String,
      serverDeviceId: res['deviceId'] as String,
      token: res['deviceToken'] as String,
    );
    await _persistSessionMeta(session);
    await syncRepo.upsertDevice(
      id: session.serverDeviceId,
      name: deviceName,
      accountId: session.accountId,
      publicKey: base64Encode(identity.encryptionPublicKey.bytes),
      status: 'active',
      linkedAt: DateTime.now().millisecondsSinceEpoch,
    );
    return session;
  }

  // ---------------------------------------------------------------- recover

  Future<SyncSession> recover({
    required String accountId,
    required String recoveryKey,
    required String deviceName,
    required DeviceIdentity identity,
  }) async {
    final verifier = await CryptoService.recoveryVerifier(recoveryKey, accountId);
    final signingPub = identity.signingPublicKey;
    final res = await _post(
      '/sync/recovery',
      {
        'accountId': accountId,
        'recoveryVerifier': verifier,
        'deviceName': deviceName,
        'encryptionPublicKey': base64Encode(identity.encryptionPublicKey.bytes),
        'signingPublicKey': base64Encode(signingPub.bytes),
      },
      authenticated: false,
    );
    final wrap = EncryptedEnvelope.fromJson(
        Map<String, dynamic>.from(res['recoveryWrap'] as Map));
    final wrapKey = await CryptoService.recoveryWrapKey(recoveryKey);
    Map<String, dynamic> payload;
    try {
      payload = await CryptoService.decryptJson(
        wrap,
        wrapKey,
        aad: 'recovery-wrap:$accountId',
      );
    } catch (_) {
      throw const SyncException('Mã khôi phục không đúng', code: 'bad_recovery_key');
    }
    final masterKey = SecretKey(base64Decode(payload['masterKey'] as String));
    final session = SyncSession(
      identity: identity,
      masterKey: masterKey,
      accountId: accountId,
      serverDeviceId: res['deviceId'] as String,
      token: res['deviceToken'] as String,
    );
    await _persistSessionMeta(session);
    await syncRepo.upsertDevice(
      id: session.serverDeviceId,
      name: deviceName,
      accountId: accountId,
      publicKey: base64Encode(identity.encryptionPublicKey.bytes),
      status: 'active',
      linkedAt: DateTime.now().millisecondsSinceEpoch,
    );
    return session;
  }

  // ------------------------------------------------------------------ push

  Future<SyncSummary> push(SyncSession session) async {
    final lastPushed = int.tryParse(await syncRepo.getMeta('last_pushed_at') ?? '0') ?? 0;
    final allEvents = await events.listAllIncludingDeleted();
    final allNotes = await notes.listAllIncludingDeleted();
    final dirtyEvents = allEvents
        .where((e) => e.updatedAt.millisecondsSinceEpoch > lastPushed)
        .toList();
    final dirtyNotes = allNotes
        .where((n) => n.updatedAt.millisecondsSinceEpoch > lastPushed)
        .toList();
    if (dirtyEvents.isEmpty && dirtyNotes.isEmpty) {
      return const SyncSummary();
    }

    final records = <Map<String, dynamic>>[];
    var maxUpdatedAt = lastPushed;
    for (final e in dirtyEvents) {
      records.add(await _encryptRecord(
        session,
        collection: 'personal_events',
        id: e.id,
        version: e.version,
        deleted: e.isDeleted,
        payload: e.toJson(),
        updatedAt: e.updatedAt.millisecondsSinceEpoch,
      ));
      if (e.updatedAt.millisecondsSinceEpoch > maxUpdatedAt) {
        maxUpdatedAt = e.updatedAt.millisecondsSinceEpoch;
      }
    }
    for (final n in dirtyNotes) {
      records.add(await _encryptRecord(
        session,
        collection: 'notes',
        id: n.id,
        version: n.version,
        deleted: n.isDeleted,
        payload: n.toJson(),
        updatedAt: n.updatedAt.millisecondsSinceEpoch,
      ));
      if (n.updatedAt.millisecondsSinceEpoch > maxUpdatedAt) {
        maxUpdatedAt = n.updatedAt.millisecondsSinceEpoch;
      }
    }

    final res = await _post(
      '/sync/push',
      {'records': records},
      signer: session.identity,
      token: session.token,
      deviceId: session.serverDeviceId,
    );
    var conflicts = 0;
    final conflictList = res['conflicts'] as List<dynamic>? ?? const [];
    final retry = <Map<String, dynamic>>[];
    for (final raw in conflictList.whereType<Map>()) {
      final remote = Map<String, dynamic>.from(raw);
      conflicts++;
      final remoteVersion = (remote['version'] as num).toInt();
      final collection = remote['collection'] as String;
      final id = remote['id'] as String;
      final remotePayload = await _decryptRecord(session, remote);
      final local = collection == 'personal_events'
          ? await events.getById(id)
          : await notes.listAllIncludingDeleted().then(
              (l) => l.where((n) => n.id == id).isEmpty ? null : l.firstWhere((n) => n.id == id));
      final localVersion = collection == 'personal_events'
          ? (local as PersonalEvent?)?.version ?? 0
          : (local as NoteItem?)?.version ?? 0;
      if (remoteVersion > localVersion) {
        await _applyRemote(session, collection, id, remote);
      } else {
        // Local changes win: bump version and try again once.
        final now = DateTime.now();
        if (collection == 'personal_events' && local is PersonalEvent) {
          final bumped = local.copyWith(
            version: remoteVersion + 1,
            updatedAt: now,
          );
          await events.upsert(bumped);
          retry.add(await _encryptRecord(
            session,
            collection: collection,
            id: id,
            version: bumped.version,
            deleted: bumped.isDeleted,
            payload: bumped.toJson(),
            updatedAt: now.millisecondsSinceEpoch,
          ));
        } else if (collection == 'notes' && local is NoteItem) {
          final bumped = local.copyWith(version: remoteVersion + 1, updatedAt: now);
          await notes.upsert(bumped);
          retry.add(await _encryptRecord(
            session,
            collection: collection,
            id: id,
            version: bumped.version,
            deleted: bumped.isDeleted,
            payload: bumped.toJson(),
            updatedAt: now.millisecondsSinceEpoch,
          ));
        }
        final localJson = local is PersonalEvent
            ? local.toJson()
            : local is NoteItem
                ? local.toJson()
                : <String, dynamic>{};
        await syncRepo.addConflict(
          collection: collection,
          recordId: id,
          local: localJson,
          remote: remotePayload,
        );
      }
    }
    if (retry.isNotEmpty) {
      final res2 = await _post(
        '/sync/push',
        {'records': retry},
        signer: session.identity,
        token: session.token,
        deviceId: session.serverDeviceId,
      );
      conflicts += (res2['conflicts'] as List<dynamic>? ?? const []).length;
    }
    await syncRepo.setMeta('last_pushed_at', '$maxUpdatedAt');
    await _touchDevice(session);
    return SyncSummary(pushed: records.length, conflicts: conflicts);
  }

  // ------------------------------------------------------------------ pull

  Future<SyncSummary> pull(SyncSession session) async {
    final since = int.tryParse(await syncRepo.getMeta('last_pulled_at') ?? '0') ?? 0;
    var cursor = since;
    var pulled = 0;
    var conflicts = 0;
    var hasMore = true;
    while (hasMore) {
      final res = await _post(
        '/sync/pull',
        {'since': cursor},
        signer: session.identity,
        token: session.token,
        deviceId: session.serverDeviceId,
      );
      final records = (res['records'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      for (final r in records) {
        final collection = r['collection'] as String;
        final id = r['id'] as String;
        final result = await _applyRemote(session, collection, id, r);
        pulled++;
        if (result == 'conflict') {
          conflicts++;
          final local = collection == 'personal_events'
              ? await events.getById(id)
              : await notes.listAllIncludingDeleted().then(
                  (l) => l.where((n) => n.id == id).isEmpty ? null : l.firstWhere((n) => n.id == id));
          final localJson = local is PersonalEvent
              ? local.toJson()
              : local is NoteItem
                  ? local.toJson()
                  : <String, dynamic>{};
          await syncRepo.addConflict(
            collection: collection,
            recordId: id,
            local: localJson,
            remote: await _decryptRecord(session, r),
          );
        }
      }
      cursor = (res['nextSince'] as num?)?.toInt() ?? cursor;
      hasMore = res['hasMore'] == true && records.isNotEmpty;
      if (!hasMore) break;
    }
    await syncRepo.setMeta('last_pulled_at', '$cursor');
    await _touchDevice(session);
    return SyncSummary(pulled: pulled, conflicts: conflicts);
  }

  Future<void> _touchDevice(SyncSession session) async {
    try {
      await syncRepo.upsertDevice(
        id: session.serverDeviceId,
        name: (await syncRepo.listDevices())
                .where((d) => d['id'] == session.serverDeviceId)
                .map((d) => d['name'] as String)
                .firstOrNull ??
            'Thiết bị này',
        accountId: session.accountId,
        status: 'active',
        lastSyncAt: DateTime.now().millisecondsSinceEpoch,
      );
    } catch (_) {
      // non-critical
    }
  }

  Future<Map<String, dynamic>> _encryptRecord(
    SyncSession session, {
    required String collection,
    required String id,
    required int version,
    required bool deleted,
    required Map<String, dynamic> payload,
    required int updatedAt,
  }) async {
    final aad = 'record:${session.accountId}:$collection:$id';
    final envelope = await CryptoService.encryptJson(payload, session.masterKey, aad: aad);
    return {
      'collection': collection,
      'id': id,
      'version': version,
      'deleted': deleted,
      'ciphertext': envelope.cipherText,
      'nonce': envelope.nonce,
      'mac': envelope.mac,
      'updatedAt': updatedAt,
    };
  }

  Future<Map<String, dynamic>> _decryptRecord(
    SyncSession session,
    Map<String, dynamic> record,
  ) async {
    final collection = record['collection'] as String;
    final id = record['id'] as String;
    final aad = 'record:${session.accountId}:$collection:$id';
    final envelope = EncryptedEnvelope(
      nonce: record['nonce'] as String,
      cipherText: record['ciphertext'] as String,
      mac: record['mac'] as String,
    );
    return CryptoService.decryptJson(envelope, session.masterKey, aad: aad);
  }

  Future<String> _applyRemote(
    SyncSession session,
    String collection,
    String id,
    Map<String, dynamic> record,
  ) async {
    final payload = await _decryptRecord(session, record);
    final version = (record['version'] as num).toInt();
    final deleted = record['deleted'] == true;
    final updatedAt = DateTime.fromMillisecondsSinceEpoch(
        (record['updatedAt'] as num?)?.toInt() ?? DateTime.now().millisecondsSinceEpoch);
    if (collection == 'personal_events') {
      final remote = PersonalEvent.fromJson(payload).copyWith(
        version: version,
        updatedAt: updatedAt,
        deletedAt: deleted
            ? (payload['deleted_at'] != null
                ? DateTime.fromMillisecondsSinceEpoch(payload['deleted_at'] as int)
                : updatedAt)
            : null,
        clearDeletedAt: !deleted,
      );
      return events.mergeRemote(remote);
    } else if (collection == 'notes') {
      final remote = NoteItem.fromJson(payload).copyWith(
        version: version,
        updatedAt: updatedAt,
        deletedAt: deleted
            ? (payload['deleted_at'] != null
                ? DateTime.fromMillisecondsSinceEpoch(payload['deleted_at'] as int)
                : updatedAt)
            : null,
      );
      return notes.mergeRemote(remote);
    }
    return 'skipped';
  }

  // ---------------------------------------------------------------- revoke

  Future<void> revokeDevice(SyncSession session, String targetDeviceId) async {
    await _post(
      '/sync/revoke',
      {'deviceId': targetDeviceId},
      signer: session.identity,
      token: session.token,
      deviceId: session.serverDeviceId,
    );
    await syncRepo.setDeviceStatus(targetDeviceId, 'revoked');
  }

  Future<Map<String, dynamic>> health() async {
    final base = baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;
    final res = await _client
        .get(Uri.parse('$base/$apiVersion/health'))
        .timeout(const Duration(seconds: 10));
    return jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
  }
}
