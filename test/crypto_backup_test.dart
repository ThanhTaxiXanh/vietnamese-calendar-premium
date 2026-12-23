import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:vietnamese_calendar_premium/core/backup/backup_service.dart';
import 'package:vietnamese_calendar_premium/core/models/event_models.dart';
import 'package:vietnamese_calendar_premium/core/models/note_models.dart';
import 'package:vietnamese_calendar_premium/core/security/crypto_service.dart';

void main() {
  group('CryptoService', () {
    test('Mã hóa và giải mã AES-256-GCM khứ hồi', () async {
      final key = CryptoService.randomSecretKey();
      final payload = {'title': 'Giỗ ông', 'note': 'Tiếng Việt có dấu', 'day': 15};
      final envelope = await CryptoService.encryptJson(payload, key, aad: 'record:acc1:personal_events:e1');
      expect(envelope.alg, 'AES-256-GCM');
      expect(envelope.cipherText, isNot(contains('Giỗ')));
      final decrypted = await CryptoService.decryptJson(envelope, key, aad: 'record:acc1:personal_events:e1');
      expect(decrypted, payload);
    });

    test('Nonce ngẫu nhiên: mã hóa hai lần cho kết quả khác nhau', () async {
      final key = CryptoService.randomSecretKey();
      final a = await CryptoService.encryptJson({'x': 1}, key, aad: 'a');
      final b = await CryptoService.encryptJson({'x': 1}, key, aad: 'a');
      expect(a.nonce, isNot(b.nonce));
      expect(a.cipherText, isNot(b.cipherText));
    });

    test('Sai khóa hoặc sai AAD thì giải mã thất bại', () async {
      final key = CryptoService.randomSecretKey();
      final otherKey = CryptoService.randomSecretKey();
      final envelope = await CryptoService.encryptJson({'x': 1}, key, aad: 'record:a:c1:e1');
      await expectLater(
        CryptoService.decryptJson(envelope, otherKey, aad: 'record:a:c1:e1'),
        throwsA(isA<Exception>()),
      );
      await expectLater(
        CryptoService.decryptJson(envelope, key, aad: 'record:a:c1:e2'),
        throwsA(isA<Exception>()),
      );
    });

    test('Dữ liệu mã hóa bị sửa thì phát hiện được', () async {
      final key = CryptoService.randomSecretKey();
      final envelope = await CryptoService.encryptJson({'x': 'hello'}, key, aad: 'a');
      final bytes = base64Decode(envelope.cipherText);
      bytes[0] = bytes[0] ^ 0xff;
      final tampered = EncryptedEnvelope(
        nonce: envelope.nonce,
        cipherText: base64Encode(bytes),
        mac: envelope.mac,
      );
      await expectLater(CryptoService.decryptJson(tampered, key, aad: 'a'), throwsA(isA<Exception>()));
    });

    test('Mã khôi phục: định dạng, sinh ngẫu nhiên, khóa dẫn xuất ổn định', () async {
      final key1 = CryptoService.generateRecoveryKey();
      final key2 = CryptoService.generateRecoveryKey();
      expect(key1, isNot(key2));
      expect(key1.replaceAll('-', '').length, 52); // 256 bit -> 52 ký tự base32
      final derivedA = await CryptoService.recoveryWrapKey(key1);
      final derivedB = await CryptoService.recoveryWrapKey(key1.toLowerCase().replaceAll('-', ' '));
      expect(await derivedA.extractBytes(), await derivedB.extractBytes());
      final other = await CryptoService.recoveryWrapKey(key2);
      expect(await derivedA.extractBytes(), isNot(await other.extractBytes()));
    });

    test('Verifier khôi phục phụ thuộc mã khôi phục và mã tài khoản', () async {
      final key = CryptoService.generateRecoveryKey();
      final v1 = await CryptoService.recoveryVerifier(key, 'acc1');
      final v2 = await CryptoService.recoveryVerifier(key, 'acc1');
      final v3 = await CryptoService.recoveryVerifier(key, 'acc2');
      final v4 = await CryptoService.recoveryVerifier(CryptoService.generateRecoveryKey(), 'acc1');
      expect(v1, v2);
      expect(v1, isNot(v3));
      expect(v1, isNot(v4));
    });

    test('Cấp khóa chính cho thiết bị mới bằng X25519 + HKDF + AES-GCM', () async {
      final deviceA = await CryptoService.generateIdentity();
      final deviceB = await CryptoService.generateIdentity();
      final masterKey = CryptoService.randomSecretKey();
      const aad = 'device-link:acc1:ABCD2345';
      final ephemeral = await CryptoService.newEphemeralKeyPair();
      final wrapped = await CryptoService.wrapMasterKey(
        masterKey: masterKey,
        senderKeyPair: ephemeral,
        recipientPublicKey: deviceB.encryptionPublicKey,
        aad: aad,
      );
      final unwrapped = await CryptoService.unwrapMasterKey(
        wrapped: wrapped,
        recipientKeyPair: deviceB.encryptionKeyPair,
        aad: aad,
      );
      expect(await unwrapped.extractBytes(), await masterKey.extractBytes());

      // Thiết bị khác không giải mã được.
      await expectLater(
        CryptoService.unwrapMasterKey(
          wrapped: wrapped,
          recipientKeyPair: deviceA.encryptionKeyPair,
          aad: aad,
        ),
        throwsA(isA<Exception>()),
      );
      // Sai AAD cũng không giải mã được.
      await expectLater(
        CryptoService.unwrapMasterKey(
          wrapped: wrapped,
          recipientKeyPair: deviceB.encryptionKeyPair,
          aad: 'device-link:acc1:OTHER123',
        ),
        throwsA(isA<Exception>()),
      );
      // Chữ ký Ed25519 của thiết bị A được xác thực bằng khóa công khai.
      final signature = await CryptoService.sign(deviceA, 'hello');
      expect(await CryptoService.verify('hello', signature, deviceA.signingPublicKey.bytes), true);
      expect(await CryptoService.verify('hello!', signature, deviceA.signingPublicKey.bytes), false);
      expect(await CryptoService.verify('hello', signature, deviceB.signingPublicKey.bytes), false);
    });
  });

  group('Sao lưu', () {
    BackupData sampleData() {
      final now = DateTime(2024, 7, 1);
      return BackupData(
        events: [
          PersonalEvent(id: 'e1', title: 'Giỗ bà', year: 1990, month: 10, day: 10, createdAt: now, updatedAt: now),
        ],
        notes: [NoteItem(id: 'n1', title: 'Ghi chú', content: 'Nội dung', createdAt: now, updatedAt: now)],
        favoritePrayerIds: const ['vk_001', 'vk_050'],
        settings: const {'theme_mode': 'dark', 'font_scale': '1.10'},
      );
    }

    test('Xuất và nhập JSON không mã hóa', () async {
      final jsonText = await BackupService.exportPlainJson(sampleData(), appVersion: '1.0.0');
      final validation = await BackupService.validatePlain(jsonText);
      expect(validation.valid, true);
      expect(validation.encrypted, false);
      expect(validation.eventCount, 1);
      expect(validation.noteCount, 1);
      final data = await BackupService.importPlain(jsonText);
      expect(data.events.first.title, 'Giỗ bà');
      expect(data.favoritePrayerIds, ['vk_001', 'vk_050']);
      expect(data.settings['theme_mode'], 'dark');
    });

    test('Phát hiện JSON bị sửa hoặc không đúng định dạng', () async {
      final jsonText = await BackupService.exportPlainJson(sampleData());
      final tampered = jsonText.replaceFirst('Giỗ bà', 'Giỗ ông');
      final validation = await BackupService.validatePlain(tampered);
      expect(validation.valid, false);
      expect(validation.message, contains('thay đổi'));
      await expectLater(BackupService.importPlain(tampered), throwsA(isA<FormatException>()));
      await expectLater(BackupService.importPlain('{"format":"other"}'), throwsA(isA<FormatException>()));
      await expectLater(BackupService.importPlain('not json'), throwsA(isA<FormatException>()));
    });

    test('Từ chối phiên bản định dạng mới hơn ứng dụng', () async {
      final jsonText = await BackupService.exportPlainJson(sampleData());
      final newer = jsonText.replaceFirst('"formatVersion": 1', '"formatVersion": 99');
      await expectLater(BackupService.importPlain(newer), throwsA(isA<FormatException>()));
    });

    test('Bản sao lưu mã hóa: cần đúng mật khẩu, kiểm tra toàn vẹn', () async {
      final jsonText = await BackupService.exportEncryptedJson(sampleData(), passphrase: 'mat-khau-manh-123');
      final parsed = BackupService.parse(jsonText);
      expect(parsed.encrypted, true);
      expect(parsed.kdf, 'PBKDF2-HMAC-SHA256');
      // Không lộ dữ liệu gốc trong tệp mã hóa.
      expect(jsonText.contains('Giỗ bà'), false);
      expect(jsonText.contains('mat-khau-manh-123'), false);
      expect((await BackupService.validatePlain(jsonText)).valid, false);

      final data = await BackupService.importEncrypted(jsonText, passphrase: 'mat-khau-manh-123');
      expect(data.events.first.title, 'Giỗ bà');
      expect(data.notes.first.title, 'Ghi chú');

      await expectLater(
        BackupService.importEncrypted(jsonText, passphrase: 'sai-mat-khau'),
        throwsA(isA<FormatException>()),
      );
      await expectLater(
        BackupService.exportEncryptedJson(sampleData(), passphrase: 'ngan'),
        throwsArgumentError,
      );
    });
  });
}
