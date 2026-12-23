import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:vietnamese_calendar_premium/core/database/app_database.dart';
import 'package:vietnamese_calendar_premium/core/models/event_models.dart';
import 'package:vietnamese_calendar_premium/core/repositories/repositories.dart';
import 'package:vietnamese_calendar_premium/core/security/crypto_service.dart';
import 'package:vietnamese_calendar_premium/core/sync/sync_service.dart';

/// Minimal in-memory implementation of the sync Worker API used to test the
/// client: device registration, signed requests, link codes, encrypted
/// push/pull, version conflicts, revocation and recovery.
class FakeSyncServer {
  final Map<String, Map<String, dynamic>> accounts = {};
  final Map<String, Map<String, dynamic>> devices = {};
  final Map<String, Map<String, dynamic>> linkCodes = {};
  final Map<String, Map<String, dynamic>> records = {};
  final Set<String> usedNonces = {};
  int _seq = 0;
  int _deviceCounter = 0;
  int _codeCounter = 0;

  http.Client get client => MockClient((request) async {
        final path = request.url.path.replaceFirst('/v1', '');
        final body = request.body.isEmpty
            ? <String, dynamic>{}
            : jsonDecode(request.body) as Map<String, dynamic>;
        Map<String, dynamic>? auth;
        if (path == '/sync/register' || path == '/sync/recovery') {
          // no auth
        } else if (path == '/sync/device/link' && (body['action'] == 'join' || body['action'] == 'claim')) {
          // no auth
        } else {
          auth = await _authenticate(request, path, request.body);
          if (auth == null) return _error(401, 'unauthorized', 'Thiết bị chưa xác thực hoặc đã bị thu hồi');
        }
        switch (path) {
          case '/sync/register':
            return _register(body);
          case '/sync/device/link':
            return _link(body, auth);
          case '/sync/push':
            return _push(body, auth!);
          case '/sync/pull':
            return _pull(body, auth!);
          case '/sync/revoke':
            return _revoke(body, auth!);
          case '/sync/recovery':
            return _recovery(body);
          default:
            return _error(404, 'not_found', 'Unknown endpoint');
        }
      });

  http.Response _error(int status, String code, String message) => http.Response(
        jsonEncode({
          'error': {'code': code, 'message': message}
        }),
        status,
        headers: {'content-type': 'application/json'},
      );

  http.Response _ok(Map<String, dynamic> body) => http.Response(
        jsonEncode(body),
        200,
        headers: {'content-type': 'application/json'},
      );

  Future<Map<String, dynamic>?> _authenticate(http.Request request, String path, String body) async {
    final authHeader = request.headers['Authorization'] ?? '';
    final token = authHeader.startsWith('Bearer ') ? authHeader.substring(7) : '';
    final deviceId = request.headers['X-Device-Id'] ?? '';
    final device = devices[deviceId];
    if (device == null || device['token'] != token || device['status'] != 'active') return null;
    final timestamp = int.tryParse(request.headers['X-Timestamp'] ?? '') ?? 0;
    final nonce = request.headers['X-Nonce'] ?? '';
    final signature = request.headers['X-Signature'] ?? '';
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    if ((now - timestamp).abs() > 300) return null;
    if (nonce.isEmpty || usedNonces.contains(nonce)) return null;
    final bodyHash = await CryptoService.sha256Hex(utf8.encode(body));
    final canonical = 'POST\n/v1$path\n$timestamp\n$nonce\n$bodyHash';
    final valid = await CryptoService.verify(
      canonical,
      signature,
      base64Decode(device['signingPublicKey'] as String),
    );
    if (!valid) return null;
    usedNonces.add(nonce);
    return device;
  }

  http.Response _register(Map<String, dynamic> body) {
    final accountId = body['accountId'] as String;
    if (accounts.containsKey(accountId)) return _error(409, 'account_exists', 'Account exists');
    accounts[accountId] = {
      'recoveryVerifier': body['recoveryVerifier'],
      'recoveryWrap': body['recoveryWrap'],
    };
    final device = _newDevice(accountId, body['deviceName'] as String? ?? '', body['signingPublicKey'] as String);
    return _ok({'accountId': accountId, 'deviceId': device['id'], 'deviceToken': device['token']});
  }

  Map<String, dynamic> _newDevice(String accountId, String name, String signingPublicKey) {
    final id = 'dev_${++_deviceCounter}';
    final device = {
      'id': id,
      'accountId': accountId,
      'name': name,
      'token': 'tok_${_deviceCounter}_${accountId.substring(0, 4)}',
      'signingPublicKey': signingPublicKey,
      'status': 'active',
    };
    devices[id] = device;
    return device;
  }

  http.Response _link(Map<String, dynamic> body, Map<String, dynamic>? auth) {
    final action = body['action'] as String? ?? '';
    final code = (body['code'] as String? ?? '').toUpperCase();
    switch (action) {
      case 'begin':
        final accountId = auth!['accountId'] as String;
        final newCode = 'CODE${(++_codeCounter).toString().padLeft(4, '0')}';
        linkCodes[newCode] = {
          'accountId': accountId,
          'creatorDeviceId': auth['id'],
          'expiresAt': DateTime.now().add(const Duration(minutes: 10)).millisecondsSinceEpoch,
        };
        return _ok({'code': newCode, 'expiresAt': linkCodes[newCode]!['expiresAt']});
      case 'join':
        final link = linkCodes[code];
        if (link == null) return _error(404, 'link_not_found', 'Mã liên kết không tồn tại');
        if (link['wrappedKey'] != null || link['claimedDeviceId'] != null) {
          return _error(409, 'link_consumed', 'Mã đã được dùng');
        }
        if ((link['expiresAt'] as int) < DateTime.now().millisecondsSinceEpoch) {
          return _error(410, 'link_expired', 'Mã liên kết đã hết hạn');
        }
        link['pendingDevice'] = {
          'deviceName': body['deviceName'],
          'encryptionPublicKey': body['encryptionPublicKey'],
          'signingPublicKey': body['signingPublicKey'],
        };
        return _ok({'status': 'waiting'});
      case 'inspect':
        final link = linkCodes[code];
        if (link == null || link['accountId'] != auth!['accountId']) {
          return _error(404, 'link_not_found', 'Mã liên kết không tồn tại');
        }
        return _ok({
          'status': link['wrappedKey'] == null ? 'waiting' : 'ready',
          'pendingDevice': link['pendingDevice'],
        });
      case 'complete':
        final link = linkCodes[code];
        if (link == null || link['accountId'] != auth!['accountId']) {
          return _error(404, 'link_not_found', 'Mã liên kết không tồn tại');
        }
        if (link['pendingDevice'] == null) return _error(409, 'no_pending', 'Chưa có thiết bị mới');
        if ((link['expiresAt'] as int) < DateTime.now().millisecondsSinceEpoch) {
          return _error(410, 'link_expired', 'Mã liên kết đã hết hạn');
        }
        link['wrappedKey'] = {'aad': body['aad'], 'keyEnvelope': body['wrappedKey']};
        return _ok({'status': 'ready'});
      case 'claim':
        final link = linkCodes[code];
        if (link == null) return _error(404, 'link_not_found', 'Mã liên kết không tồn tại');
        if (link['wrappedKey'] == null) return _ok({'status': 'waiting'});
        if ((link['expiresAt'] as int) < DateTime.now().millisecondsSinceEpoch) {
          return _error(410, 'link_expired', 'Mã liên kết đã hết hạn');
        }
        final pending = link['pendingDevice'] as Map<String, dynamic>;
        final wrapped = Map<String, dynamic>.from(link['wrappedKey'] as Map);
        final device = _newDevice(
          link['accountId'] as String,
          body['deviceName'] as String? ?? pending['deviceName'] as String? ?? '',
          pending['signingPublicKey'] as String,
        );
        link['claimedDeviceId'] = device['id'];
        return _ok({
          'status': 'linked',
          'accountId': link['accountId'],
          'deviceId': device['id'],
          'deviceToken': device['token'],
          'wrappedKey': wrapped,
        });
      default:
        return _error(400, 'bad_action', 'Invalid action');
    }
  }

  http.Response _push(Map<String, dynamic> body, Map<String, dynamic> auth) {
    final accountId = auth['accountId'] as String;
    final incoming = (body['records'] as List<dynamic>? ?? const []);
    var accepted = 0;
    final conflicts = <Map<String, dynamic>>[];
    for (final raw in incoming.whereType<Map>()) {
      final rec = Map<String, dynamic>.from(raw);
      final key = '$accountId|${rec['collection']}|${rec['id']}';
      final existing = records[key];
      if (existing != null && (rec['version'] as int) <= (existing['version'] as int)) {
        conflicts.add(Map<String, dynamic>.from(existing));
        continue;
      }
      rec['accountId'] = accountId;
      rec['seq'] = ++_seq;
      records[key] = rec;
      accepted++;
    }
    return _ok({'accepted': accepted, 'conflicts': conflicts, 'serverTime': DateTime.now().millisecondsSinceEpoch});
  }

  http.Response _pull(Map<String, dynamic> body, Map<String, dynamic> auth) {
    final accountId = auth['accountId'] as String;
    final since = (body['since'] as num?)?.toInt() ?? 0;
    final list = records.values
        .where((r) => r['accountId'] == accountId && (r['seq'] as int) > since)
        .toList()
      ..sort((a, b) => (a['seq'] as int).compareTo(b['seq'] as int));
    final maxSeq = list.isEmpty ? since : list.last['seq'] as int;
    return _ok({
      'records': [
        for (final r in list)
          {
            'collection': r['collection'],
            'id': r['id'],
            'version': r['version'],
            'deleted': r['deleted'],
            'ciphertext': r['ciphertext'],
            'nonce': r['nonce'],
            'mac': r['mac'],
            'updatedAt': r['updatedAt'],
          }
      ],
      'nextSince': maxSeq,
      'hasMore': false,
    });
  }

  http.Response _revoke(Map<String, dynamic> body, Map<String, dynamic> auth) {
    final target = devices[body['deviceId']];
    if (target == null || target['accountId'] != auth['accountId']) {
      return _error(404, 'device_not_found', 'Thiết bị không tồn tại');
    }
    target['status'] = 'revoked';
    return _ok({'revoked': true});
  }

  http.Response _recovery(Map<String, dynamic> body) {
    final accountId = body['accountId'] as String;
    final account = accounts[accountId];
    if (account == null || account['recoveryVerifier'] != body['recoveryVerifier']) {
      return _error(403, 'bad_recovery', 'Mã khôi phục không đúng');
    }
    final device = _newDevice(accountId, body['deviceName'] as String? ?? '', body['signingPublicKey'] as String);
    return _ok({
      'accountId': accountId,
      'deviceId': device['id'],
      'deviceToken': device['token'],
      'recoveryWrap': account['recoveryWrap'],
    });
  }
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  late FakeSyncServer server;

  Future<({AppDatabase db, EventRepository events, NoteRepository notes, SyncRepository syncRepo, SyncService service})>
      makeDevice(String name) async {
    final dir = p.join(Directory.systemTemp.path, 'lichviet_sync_${name}_${DateTime.now().microsecondsSinceEpoch}');
    final db = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: p.join(dir, 'sync.db'),
      seedAssets: false,
    );
    final events = EventRepository(db);
    final notes = NoteRepository(db);
    final syncRepo = SyncRepository(db);
    final service = SyncService(
      baseUrl: 'https://sync.test',
      events: events,
      notes: notes,
      syncRepo: syncRepo,
      client: server.client,
    );
    return (db: db, events: events, notes: notes, syncRepo: syncRepo, service: service);
  }

  setUp(() {
    server = FakeSyncServer();
  });

  test('Đăng ký, mã hóa, liên kết thiết bị, đồng bộ hai chiều và xử lý xung đột', () async {
    final a = await makeDevice('a');
    final b = await makeDevice('b');
    final now = DateTime(2024, 8, 1, 9);

    final identityA = await CryptoService.generateIdentity();
    final masterKey = CryptoService.randomSecretKey();
    final recoveryKey = CryptoService.generateRecoveryKey();
    final sessionA = await a.service.register(
      identity: identityA,
      masterKey: masterKey,
      recoveryKey: recoveryKey,
      deviceName: 'Máy A',
    );
    expect(sessionA.accountId, isNotEmpty);
    expect(sessionA.token, isNotEmpty);

    // Máy chủ chỉ lưu bản ghi đã mã hóa.
    await a.events.upsert(PersonalEvent(
      id: 'e1', title: 'Giỗ ông nội', note: 'Nhà thờ họ', year: 2010, month: 10, day: 12,
      system: CalendarSystem.lunar, createdAt: now, updatedAt: now, version: 1,
    ));
    final push1 = await a.service.push(sessionA);
    expect(push1.pushed, 1);
    final stored = server.records.values.single;
    expect(stored['ciphertext'], isNotNull);
    expect(jsonEncode(stored).contains('Giỗ ông nội'), false);
    expect(jsonEncode(stored).contains('Nhà thờ họ'), false);

    // Máy B tham gia bằng mã liên kết.
    final identityB = await CryptoService.generateIdentity();
    final link = await a.service.createLinkCode(sessionA);
    await b.service.joinWithCode(code: link.code, deviceName: 'Máy B', identity: identityB);
    final pending = await a.service.inspectLink(sessionA, link.code);
    expect(pending, isNotNull);
    expect(pending!.deviceName, 'Máy B');
    await a.service.completeLink(sessionA, link.code, pending);
    final sessionB = await b.service.claimLink(code: link.code, deviceName: 'Máy B', identity: identityB);
    expect(sessionB, isNotNull);
    expect(sessionB!.accountId, sessionA.accountId);
    // Khóa chính được giải mã trên thiết bị B và trùng với khóa của A.
    expect(await sessionB.masterKey.extractBytes(), await masterKey.extractBytes());

    // B kéo dữ liệu về và giải mã được.
    final pullB = await b.service.pull(sessionB);
    expect(pullB.pulled, 1);
    final onB = await b.events.getById('e1');
    expect(onB, isNotNull);
    expect(onB!.title, 'Giỗ ông nội');
    expect(onB.version, 1);

    // B sửa và đẩy lên, A kéo về.
    await b.events.upsert(onB.copyWith(title: 'Giỗ ông nội (đã sửa)', version: 2, updatedAt: now.add(const Duration(minutes: 5))));
    final pushB = await b.service.push(sessionB);
    expect(pushB.pushed, 1);
    expect(pushB.conflicts, 0);
    final pullA = await a.service.pull(sessionA);
    expect(pullA.pulled, 1);
    expect((await a.events.getById('e1'))!.title, 'Giỗ ông nội (đã sửa)');

    // Xung đột: cả hai cùng sửa với cùng phiên bản 3.
    final localA = (await a.events.getById('e1'))!;
    await a.events.upsert(localA.copyWith(title: 'Bản của A', version: 3, updatedAt: now.add(const Duration(minutes: 10))));
    await b.events.upsert((await b.events.getById('e1'))!.copyWith(title: 'Bản của B', version: 3, updatedAt: now.add(const Duration(minutes: 11))));
    final pushConflict = await b.service.push(sessionB);
    expect(pushConflict.conflicts, 0);
    final pushA = await a.service.push(sessionA);
    expect(pushA.conflicts, 1);
    // Bản của B đã ở máy chủ với cùng phiên bản; A tăng phiên bản lên 4 để thắng.
    final afterA = (await a.events.getById('e1'))!;
    expect(afterA.title, 'Bản của A');
    expect(afterA.version, 4);
    expect(await a.syncRepo.unresolvedConflictCount(), 1);
    // B kéo về thì nhận bản của A (phiên bản 4).
    await b.service.pull(sessionB);
    final finalB = (await b.events.getById('e1'))!;
    expect(finalB.title, 'Bản của A');
    expect(finalB.version, 4);

    // Xóa mềm tạo tombstone và lan truyền sang thiết bị kia.
    await a.events.softDelete('e1', version: 5);
    final pushDelete = await a.service.push(sessionA);
    expect(pushDelete.pushed, 1);
    expect(server.records.values.single['deleted'], true);
    expect(jsonEncode(server.records.values.single).contains('Giỗ ông nội'), false);
    await b.service.pull(sessionB);
    expect(await b.events.listActive(), isEmpty);

    await a.db.close();
    await b.db.close();
  });

  test('Thu hồi thiết bị: thiết bị bị thu hồi không thể đồng bộ', () async {
    final a = await makeDevice('a');
    final b = await makeDevice('b');
    final identityA = await CryptoService.generateIdentity();
    final sessionA = await a.service.register(
      identity: identityA,
      masterKey: CryptoService.randomSecretKey(),
      recoveryKey: CryptoService.generateRecoveryKey(),
      deviceName: 'Máy A',
    );
    final identityB = await CryptoService.generateIdentity();
    final link = await a.service.createLinkCode(sessionA);
    await b.service.joinWithCode(code: link.code, deviceName: 'Máy B', identity: identityB);
    final pending = await a.service.inspectLink(sessionA, link.code);
    await a.service.completeLink(sessionA, link.code, pending!);
    final sessionB = await b.service.claimLink(code: link.code, deviceName: 'Máy B', identity: identityB);
    expect(sessionB, isNotNull);

    await a.service.revokeDevice(sessionA, sessionB!.serverDeviceId);
    await expectLater(
      b.service.pull(sessionB),
      throwsA(isA<SyncException>().having((e) => e.code, 'code', 'unauthorized')),
    );
    // Thiết bị A vẫn hoạt động.
    final pullA = await a.service.pull(sessionA);
    expect(pullA.pulled, 0);
    await a.db.close();
    await b.db.close();
  });

  test('Mã liên kết hết hạn hoặc sai mã bị từ chối', () async {
    final a = await makeDevice('a');
    final identityA = await CryptoService.generateIdentity();
    final sessionA = await a.service.register(
      identity: identityA,
      masterKey: CryptoService.randomSecretKey(),
      recoveryKey: CryptoService.generateRecoveryKey(),
      deviceName: 'Máy A',
    );
    final link = await a.service.createLinkCode(sessionA);
    // Giả lập hết hạn phía máy chủ.
    server.linkCodes[link.code]!['expiresAt'] = DateTime.now().subtract(const Duration(minutes: 1)).millisecondsSinceEpoch;
    final identityB = await CryptoService.generateIdentity();
    await expectLater(
      a.service.joinWithCode(code: 'WRONG123', deviceName: 'X', identity: identityB),
      throwsA(isA<SyncException>()),
    );
    await a.db.close();
  });

  test('Khôi phục bằng mã khôi phục trên thiết bị mới; sai mã bị từ chối', () async {
    final a = await makeDevice('a');
    final c = await makeDevice('c');
    final identityA = await CryptoService.generateIdentity();
    final masterKey = CryptoService.randomSecretKey();
    final recoveryKey = CryptoService.generateRecoveryKey();
    final sessionA = await a.service.register(
      identity: identityA,
      masterKey: masterKey,
      recoveryKey: recoveryKey,
      deviceName: 'Máy A',
    );
    final now = DateTime(2024, 9, 1);
    await a.events.upsert(PersonalEvent(id: 'e9', title: 'Sinh nhật con', year: 2020, month: 5, day: 5, createdAt: now, updatedAt: now));
    await a.service.push(sessionA);

    final identityC = await CryptoService.generateIdentity();
    // Sai mã khôi phục
    await expectLater(
      c.service.recover(
        accountId: sessionA.accountId,
        recoveryKey: CryptoService.generateRecoveryKey(),
        deviceName: 'Máy C',
        identity: identityC,
      ),
      throwsA(isA<SyncException>()),
    );
    // Đúng mã khôi phục
    final sessionC = await c.service.recover(
      accountId: sessionA.accountId,
      recoveryKey: recoveryKey,
      deviceName: 'Máy C',
      identity: identityC,
    );
    expect(await sessionC.masterKey.extractBytes(), await masterKey.extractBytes());
    final pull = await c.service.pull(sessionC);
    expect(pull.pulled, 1);
    expect((await c.events.getById('e9'))!.title, 'Sinh nhật con');
    await a.db.close();
    await c.db.close();
  });

  test('Yêu cầu bị chống phát lại (replay) và chống giả mạo chữ ký', () async {
    final a = await makeDevice('a');
    final identityA = await CryptoService.generateIdentity();
    final sessionA = await a.service.register(
      identity: identityA,
      masterKey: CryptoService.randomSecretKey(),
      recoveryKey: CryptoService.generateRecoveryKey(),
      deviceName: 'Máy A',
    );
    // Gửi trực tiếp một yêu cầu hợp lệ rồi phát lại đúng yêu cầu đó.
    final body = jsonEncode({'since': 0});
    final timestamp = (DateTime.now().millisecondsSinceEpoch ~/ 1000).toString();
    const nonce = 'abcdef1234567890';
    final bodyHash = await CryptoService.sha256Hex(utf8.encode(body));
    final canonical = 'POST\n/v1/sync/pull\n$timestamp\n$nonce\n$bodyHash';
    final signature = await CryptoService.sign(identityA, canonical);
    Future<http.Response> send(String sig, String usedNonce) => server.client.post(
          Uri.parse('https://sync.test/v1/sync/pull'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer ${sessionA.token}',
            'X-Device-Id': sessionA.serverDeviceId,
            'X-Timestamp': timestamp,
            'X-Nonce': usedNonce,
            'X-Signature': sig,
          },
          body: body,
        );
    expect((await send(signature, nonce)).statusCode, 200);
    // Phát lại cùng nonce: bị từ chối.
    expect((await send(signature, nonce)).statusCode, 401);
    // Chữ ký giả mạo với nonce mới: bị từ chối.
    final badSig = await CryptoService.sign(await CryptoService.generateIdentity(),
        'POST\n/v1/sync/pull\n$timestamp\nnewnonce12345678\n$bodyHash');
    expect((await send(badSig, 'newnonce12345678')).statusCode, 401);
    await a.db.close();
  });
}
