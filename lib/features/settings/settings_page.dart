import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/backup/backup_service.dart';
import '../../core/models/weather_models.dart';
import '../../core/providers.dart';
import '../../shared/widgets.dart';

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  final TextEditingController _syncUrl = TextEditingController();
  bool _syncUrlInit = false;

  @override
  void dispose() {
    _syncUrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider).value ?? const AppSettings();
    final sync = ref.watch(syncProvider).value ?? const SyncState();
    if (!_syncUrlInit) {
      _syncUrl.text = settings.syncBaseUrl;
      _syncUrlInit = true;
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
          child: Text('Cài đặt', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
        ),
        SectionCard(
          title: 'Giao diện',
          icon: Icons.palette_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Chế độ hiển thị'),
              const SizedBox(height: 8),
              SegmentedButton<ThemeMode>(
                segments: const [
                  ButtonSegment(value: ThemeMode.system, label: Text('Hệ thống')),
                  ButtonSegment(value: ThemeMode.light, label: Text('Sáng')),
                  ButtonSegment(value: ThemeMode.dark, label: Text('Tối')),
                ],
                selected: {settings.themeMode},
                onSelectionChanged: (s) => ref.read(settingsProvider.notifier).setThemeMode(s.first),
              ),
              const SizedBox(height: 14),
              Text('Cỡ chữ: ${(settings.fontScale * 100).round()}%'),
              Slider(
                value: settings.fontScale,
                min: 0.85,
                max: 1.4,
                divisions: 11,
                label: '${(settings.fontScale * 100).round()}%',
                onChanged: (v) => ref.read(settingsProvider.notifier).setFontScale(v),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: 'Thông báo & nhắc lịch',
          icon: Icons.notifications_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Bật nhắc lịch'),
                subtitle: const Text('Nhắc sinh nhật, ngày giỗ, kỷ niệm đã bật nhắc. Hoạt động ngoại tuyến.'),
                value: settings.notificationsEnabled,
                onChanged: (v) async {
                  final controller = ref.read(settingsProvider.notifier);
                  if (v) {
                    final ok = await ref.read(notificationServiceProvider).requestPermissions();
                    if (!ok && context.mounted) {
                      showSnack(context, 'Chưa được cấp quyền thông báo. Hãy bật trong Cài đặt hệ thống.');
                    }
                  }
                  await controller.setNotificationsEnabled(v);
                  if (v) await ref.read(eventsProvider.notifier).rescheduleAll();
                },
              ),
              Text('Mặc định nhắc vào 08:00 ngày diễn ra, trừ thời gian nhắc đã đặt.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: 'Thời tiết (tùy chọn)',
          icon: Icons.cloud_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Hiển thị thời tiết'),
                subtitle: const Text('Dùng Open-Meteo miễn phí, không cần tài khoản. Tắt hoàn toàn được.'),
                value: settings.weatherEnabled,
                onChanged: (v) async {
                  await ref.read(settingsProvider.notifier).setWeatherEnabled(v);
                  ref.invalidate(weatherProvider);
                  if (v) await ref.read(weatherProvider.notifier).refresh();
                },
              ),
              if (settings.weatherEnabled) ...[
                InfoLine('Vị trí', '${settings.weatherLocation.name} (${settings.weatherLocation.latitude.toStringAsFixed(3)}, ${settings.weatherLocation.longitude.toStringAsFixed(3)})'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _searchLocation,
                      icon: const Icon(Icons.search, size: 18),
                      label: const Text('Chọn vị trí thủ công'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _useCurrentLocation,
                      icon: const Icon(Icons.my_location, size: 18),
                      label: const Text('Dùng vị trí hiện tại'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        await ref.read(weatherCacheProvider).clear();
                        ref.invalidate(weatherProvider);
                        if (context.mounted) showSnack(context, 'Đã xóa dữ liệu thời tiết lưu tạm');
                      },
                      icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                      label: const Text('Xóa dữ liệu tạm'),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: 'Trang chủ',
          icon: Icons.dashboard_customize_outlined,
          trailing: TextButton(onPressed: _editHomeCards, child: const Text('Sắp xếp thẻ')),
          child: Text('Thứ tự thẻ: ${settings.homeCardOrder.map((e) => AppSettings.homeCardLabels[e] ?? e).join(' → ')}',
              style: Theme.of(context).textTheme.bodySmall),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: 'Sao lưu & khôi phục',
          icon: Icons.backup_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Dữ liệu cá nhân (sự kiện, sổ tay, yêu thích, cài đặt) chỉ được xuất khi bạn yêu cầu. Ứng dụng không tự động gửi bản sao lưu lên Internet.'),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(onPressed: _exportPlain, icon: const Icon(Icons.file_download_outlined, size: 18), label: const Text('Xuất JSON')),
                  OutlinedButton.icon(onPressed: _importPlain, icon: const Icon(Icons.file_upload_outlined, size: 18), label: const Text('Nhập JSON')),
                  OutlinedButton.icon(onPressed: _exportEncrypted, icon: const Icon(Icons.lock_outline, size: 18), label: const Text('Xuất bản sao lưu mã hóa')),
                  OutlinedButton.icon(onPressed: _importEncrypted, icon: const Icon(Icons.lock_open_outlined, size: 18), label: const Text('Khôi phục bản sao lưu mã hóa')),
                ],
              ),
              const SizedBox(height: 8),
              Text('Bản sao lưu mã hóa dùng mật khẩu (PBKDF2-HMAC-SHA256 + AES-256-GCM). Hãy nhớ kỹ mật khẩu: không ai khôi phục được nếu quên.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: 'Đồng bộ thiết bị (tùy chọn, mã hóa đầu cuối)',
          icon: Icons.sync_lock_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Không cần email hay số điện thoại. Dữ liệu được mã hóa trên thiết bị trước khi gửi. Máy chủ chỉ thấy mã tài khoản, mã thiết bị, loại bản ghi, mã bản ghi, phiên bản, thời gian và kích thước dữ liệu đã mã hóa.'),
              const SizedBox(height: 10),
              TextField(
                controller: _syncUrl,
                decoration: const InputDecoration(labelText: 'Địa chỉ máy chủ đồng bộ (Cloudflare Worker)', hintText: 'https://ten-worker.workers.dev'),
              ),
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () async {
                    await ref.read(settingsProvider.notifier).setSyncBaseUrl(_syncUrl.text);
                    if (context.mounted) showSnack(context, 'Đã lưu địa chỉ máy chủ đồng bộ');
                  },
                  child: const Text('Lưu địa chỉ'),
                ),
              ),
              InfoLine('Trạng thái', sync.registered ? 'Đã bật đồng bộ' : 'Chưa bật đồng bộ'),
              if (sync.accountId != null) InfoLine('Mã tài khoản', sync.accountId!),
              if (sync.busy) const Padding(padding: EdgeInsets.symmetric(vertical: 6), child: LinearProgressIndicator()),
              if (sync.message != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text(sync.message!,
                      style: TextStyle(color: sync.isError ? Theme.of(context).colorScheme.error : Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w600)),
                ),
              if (sync.createdRecoveryKey != null) _recoveryKeyBox(sync.createdRecoveryKey!),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (!sync.registered)
                    FilledButton.icon(onPressed: () => _registerDevice(), icon: const Icon(Icons.cloud_upload_outlined, size: 18), label: const Text('Bật đồng bộ trên thiết bị này')),
                  if (sync.registered) ...[
                    FilledButton.icon(
                      onPressed: sync.busy ? null : () => ref.read(syncProvider.notifier).syncNow(),
                      icon: const Icon(Icons.sync, size: 18),
                      label: const Text('Đồng bộ ngay'),
                    ),
                    OutlinedButton.icon(onPressed: sync.busy ? null : _createLinkCode, icon: const Icon(Icons.devices_outlined, size: 18), label: const Text('Cấp khóa cho thiết bị mới')),
                  ],
                  OutlinedButton.icon(onPressed: sync.busy ? null : _joinWithCode, icon: const Icon(Icons.link, size: 18), label: const Text('Nhập mã liên kết')),
                  OutlinedButton.icon(onPressed: sync.busy ? null : _recoverAccount, icon: const Icon(Icons.key, size: 18), label: const Text('Khôi phục bằng mã khôi phục')),
                ],
              ),
              const SizedBox(height: 10),
              const Text('Thiết bị đã biết', style: TextStyle(fontWeight: FontWeight.w700)),
              _devicesList(sync),
              if (sync.registered)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () async {
                      final ok = await confirmDialog(context,
                          title: 'Ngắt kết nối trên thiết bị này',
                          message: 'Khóa đồng bộ và mã thiết bị sẽ bị xóa khỏi máy này. Dữ liệu cục bộ vẫn còn. Nếu chưa lưu Mã khôi phục, bạn sẽ không thể mở lại tài khoản đồng bộ.',
                          confirm: 'Ngắt kết nối');
                      if (ok) await ref.read(syncProvider.notifier).unlinkLocally();
                    },
                    icon: const Icon(Icons.link_off),
                    label: const Text('Ngắt kết nối trên thiết bị này'),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const _AboutCard(),
      ],
    );
  }

  Widget _recoveryKeyBox(String key) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.tertiary.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Mã khôi phục (chỉ hiển thị một lần)', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          SelectableText(key, style: const TextStyle(fontFamily: 'monospace', fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          const Text('Hãy ghi lại và cất giữ an toàn. Máy chủ không lưu mã này và không thể khôi phục thay bạn.'),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: key));
                  if (mounted) showSnack(context, 'Đã sao chép mã khôi phục');
                },
                icon: const Icon(Icons.copy, size: 16),
                label: const Text('Sao chép'),
              ),
              OutlinedButton.icon(
                onPressed: () => SharePlus.instance.share(ShareParams(text: 'Mã khôi phục Lịch Việt Nam: $key')),
                icon: const Icon(Icons.share_outlined, size: 16),
                label: const Text('Chia sẻ'),
              ),
              TextButton(
                onPressed: () => ref.read(syncProvider.notifier).clearRecoveryKeyFromScreen(),
                child: const Text('Tôi đã lưu'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _devicesList(SyncState sync) {
    final devicesAsync = ref.watch(syncDevicesProvider);
    final devices = devicesAsync.value ?? const <Map<String, dynamic>>[];
    if (devices.isEmpty) return const Text('Chưa có thiết bị nào được liên kết.');
    return Column(
      children: [
        for (final d in devices)
          ListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            leading: Icon(d['status'] == 'revoked' ? Icons.block : Icons.phone_android, size: 20),
            title: Text('${d['name']}'),
            subtitle: Text([
              (d['status'] as String? ?? '').replaceAll('_', ' '),
              if (d['id'] == sync.accountId) 'máy chủ'
              else 'ID: ${d['id']}',
              if (d['last_sync_at'] != null)
                'Đồng bộ: ${DateTime.fromMillisecondsSinceEpoch(d['last_sync_at'] as int).day}/${DateTime.fromMillisecondsSinceEpoch(d['last_sync_at'] as int).month} '
                    '${DateTime.fromMillisecondsSinceEpoch(d['last_sync_at'] as int).hour}:${DateTime.fromMillisecondsSinceEpoch(d['last_sync_at'] as int).minute.toString().padLeft(2, '0')}',
            ].join(' · ')),
            trailing: (d['status'] == 'active' && d['id'] != sync.serverDeviceId)
                ? TextButton(
                    onPressed: () async {
                      final ok = await confirmDialog(context, title: 'Thu hồi thiết bị', message: 'Thu hồi "${d['name']}"? Thiết bị đó sẽ không đồng bộ được nữa.', confirm: 'Thu hồi');
                      if (ok) await ref.read(syncProvider.notifier).revokeDevice(d['id'] as String);
                    },
                    child: const Text('Thu hồi'),
                  )
                : null,
          ),
      ],
    );
  }

  // ------------------------------------------------------------- appearance

  Future<void> _editHomeCards() async {
    final settings = ref.read(settingsProvider).value ?? const AppSettings();
    final order = [...settings.homeCardOrder];
    final result = await showDialog<List<String>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Sắp xếp thẻ trang chủ'),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < order.length; i++)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(AppSettings.homeCardLabels[order[i]] ?? order[i]),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.arrow_upward, size: 20),
                          onPressed: i == 0
                              ? null
                              : () => setState(() {
                                    final item = order.removeAt(i);
                                    order.insert(i - 1, item);
                                  }),
                        ),
                        IconButton(
                          icon: const Icon(Icons.arrow_downward, size: 20),
                          onPressed: i == order.length - 1
                              ? null
                              : () => setState(() {
                                    final item = order.removeAt(i);
                                    order.insert(i + 1, item);
                                  }),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Hủy')),
            FilledButton(onPressed: () => Navigator.pop(context, order), child: const Text('Lưu')),
          ],
        ),
      ),
    );
    if (result != null) {
      await ref.read(settingsProvider.notifier).setHomeCardOrder(result);
      if (mounted) showSnack(context, 'Đã cập nhật thứ tự thẻ trang chủ');
    }
  }

  // ----------------------------------------------------------------- backup

  Future<void> _exportPlain() async {
    final data = await ref.read(backupRepoProvider).collect();
    final json = await BackupService.exportPlainJson(data);
    if (!mounted) return;
    await _showExportDialog(
      context,
      title: 'Bản sao lưu JSON (không mã hóa)',
      text: json,
      warning: 'Bản sao lưu này chứa dữ liệu cá nhân ở dạng đọc được. Hãy cất giữ cẩn thận và không gửi cho người lạ.',
    );
  }

  Future<void> _exportEncrypted() async {
    final passphrase = await promptText(
      context,
      title: 'Đặt mật khẩu bảo vệ',
      label: 'Mật khẩu (tối thiểu 8 ký tự)',
      obscure: true,
    );
    if (passphrase == null) return;
    if (passphrase.length < 8) {
      if (mounted) showSnack(context, 'Mật khẩu cần tối thiểu 8 ký tự');
      return;
    }
    final data = await ref.read(backupRepoProvider).collect();
    final json = await BackupService.exportEncryptedJson(data, passphrase: passphrase);
    if (!mounted) return;
    await _showExportDialog(
      context,
      title: 'Bản sao lưu mã hóa',
      text: json,
      warning: 'Tệp được mã hóa bằng mật khẩu của bạn. Không có mật khẩu thì không thể khôi phục.',
    );
  }

  Future<void> _showExportDialog(BuildContext context, {required String title, required String text, required String warning}) async {
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(warning, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              const SizedBox(height: 8),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(10)),
                  child: SingleChildScrollView(child: SelectableText(text, style: const TextStyle(fontFamily: 'monospace', fontSize: 11))),
                ),
              ),
            ],
          ),
        ),
        actions: [
          OutlinedButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: text));
              if (context.mounted) showSnack(context, 'Đã sao chép bản sao lưu');
            },
            icon: const Icon(Icons.copy, size: 16),
            label: const Text('Sao chép'),
          ),
          OutlinedButton.icon(
            onPressed: () => SharePlus.instance.share(ShareParams(text: text)),
            icon: const Icon(Icons.share_outlined, size: 16),
            label: const Text('Chia sẻ'),
          ),
          FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Đóng')),
        ],
      ),
    );
  }

  Future<void> _importPlain() async {
    final text = await _askBackupText(context, title: 'Nhập bản sao lưu JSON', encrypted: false);
    if (text == null) return;
    final validation = await BackupService.validatePlain(text);
    if (!mounted) return;
    if (!validation.valid) {
      showSnack(context, validation.message);
      return;
    }
    final ok = await confirmDialog(
      context,
      title: 'Khôi phục dữ liệu',
      message: 'Bản sao lưu hợp lệ: ${validation.eventCount} sự kiện, ${validation.noteCount} mục sổ tay. Khôi phục sẽ thêm/cập nhật dữ liệu (bản ghi có cùng mã: bản mới hơn thắng).',
      confirm: 'Khôi phục',
    );
    if (!ok) return;
    final data = await BackupService.importPlain(text);
    final result = await ref.read(backupRepoProvider).restore(data);
    _refreshAfterRestore();
    if (mounted) showSnack(context, 'Đã khôi phục ${result.events} sự kiện, ${result.notes} mục sổ tay');
  }

  Future<void> _importEncrypted() async {
    final text = await _askBackupText(context, title: 'Khôi phục bản sao lưu mã hóa', encrypted: true);
    if (text == null || !mounted) return;
    final passphrase = await promptText(context, title: 'Nhập mật khẩu', label: 'Bảo vệ bằng mật khẩu', obscure: true);
    if (passphrase == null || passphrase.isEmpty || !mounted) return;
    try {
      final data = await BackupService.importEncrypted(text, passphrase: passphrase);
      final result = await ref.read(backupRepoProvider).restore(data);
      _refreshAfterRestore();
      if (mounted) showSnack(context, 'Đã khôi phục ${result.events} sự kiện, ${result.notes} mục sổ tay');
    } on FormatException catch (e) {
      if (mounted) showSnack(context, e.message);
    } catch (_) {
      if (mounted) showSnack(context, 'Không khôi phục được bản sao lưu');
    }
  }

  Future<String?> _askBackupText(BuildContext context, {required String title, required bool encrypted}) {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: 480,
          child: TextField(
            controller: controller,
            maxLines: 10,
            minLines: 6,
            decoration: InputDecoration(
              labelText: 'Dán nội dung bản sao lưu',
              hintText: encrypted ? 'Dán nội dung bản sao lưu mã hóa' : 'Dán nội dung JSON',
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Hủy')),
          FilledButton(onPressed: () => Navigator.pop(context, controller.text.trim()), child: const Text('Tiếp tục')),
        ],
      ),
    );
  }

  void _refreshAfterRestore() {
    ref.invalidate(eventsProvider);
    ref.invalidate(notesProvider);
    ref.invalidate(prayerFavoritesProvider);
    ref.invalidate(prayerHistoryProvider);
    ref.invalidate(settingsProvider);
  }

  // ------------------------------------------------------------------- sync

  Future<void> _registerDevice() async {
    final ok = await confirmDialog(
      context,
      title: 'Bật đồng bộ',
      message: 'Thiết bị này sẽ tạo tài khoản đồng bộ mới với một khóa chính chỉ nằm trên thiết bị. Bạn sẽ nhận được Mã khôi phục để dùng khi mất máy hoặc thêm thiết bị. Tiếp tục?',
      confirm: 'Bật đồng bộ',
    );
    if (!ok) return;
    await ref.read(syncProvider.notifier).register(deviceName: _deviceName());
  }

  String _deviceName() {
    final now = DateTime.now();
    return 'Thiết bị ${now.day}/${now.month} ${now.hour}:${now.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _createLinkCode() async {
    final code = await ref.read(syncProvider.notifier).createLinkCode();
    if (!mounted) return;
    if (code == null) {
      showSnack(context, 'Không tạo được mã liên kết. Hãy kiểm tra địa chỉ máy chủ và mạng.');
      return;
    }
    final done = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Mã liên kết thiết bị mới'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Trên thiết bị mới: vào Cài đặt → Đồng bộ → "Nhập mã liên kết" và nhập mã này. Mã có hiệu lực trong 10 phút.'),
            const SizedBox(height: 10),
            Center(
              child: SelectableText(code, style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: 3)),
            ),
            const SizedBox(height: 10),
            const Text('Sau khi thiết bị mới nhập mã, nhấn "Kiểm tra & cấp khóa". Khóa chính được mã hóa đầu cuối, chỉ thiết bị mới giải mã được.'),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Đóng')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Kiểm tra & cấp khóa')),
        ],
      ),
    );
    if (done == true && mounted) {
      await ref.read(syncProvider.notifier).completeLink(code);
      ref.invalidate(syncDevicesProvider);
    }
  }

  Future<void> _joinWithCode() async {
    final code = await promptText(context, title: 'Nhập mã liên kết', label: 'Mã liên kết (8 ký tự)', hint: 'Ví dụ: ABCD2345');
    if (code == null || code.trim().length < 6) return;
    await ref.read(syncProvider.notifier).joinAndClaim(code.trim().toUpperCase(), _deviceName());
    ref.invalidate(syncDevicesProvider);
  }

  Future<void> _recoverAccount() async {
    final accountId = await promptText(context, title: 'Khôi phục tài khoản', label: 'Mã tài khoản', hint: 'Mã tài khoản đã ghi lại');
    if (accountId == null || accountId.isEmpty) return;
    if (!mounted) return;
    final recoveryKey = await promptText(context, title: 'Nhập mã khôi phục', label: 'Mã khôi phục', hint: 'XXXX-XXXX-XXXX-...');
    if (recoveryKey == null || recoveryKey.isEmpty) return;
    await ref.read(syncProvider.notifier).recover(
          accountId: accountId,
          recoveryKey: recoveryKey,
          deviceName: _deviceName(),
        );
    ref.invalidate(syncDevicesProvider);
  }

  // ---------------------------------------------------------------- weather

  Future<void> _searchLocation() async {
    final query = await promptText(context, title: 'Tìm thành phố', label: 'Tên thành phố', hint: 'Hà Nội, Đà Nẵng, Cần Thơ...');
    if (query == null || query.trim().isEmpty) return;
    try {
      final results = await ref.read(weatherServiceProvider).searchLocations(query.trim());
      if (!mounted) return;
      if (results.isEmpty) {
        showSnack(context, 'Không tìm thấy địa điểm');
        return;
      }
      final picked = await showDialog<GeoLocation>(
        context: context,
        builder: (context) => SimpleDialog(
          title: const Text('Chọn địa điểm'),
          children: [
            for (final r in results)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(context, r),
                child: Text(r.name),
              ),
          ],
        ),
      );
      if (picked != null) {
        await ref.read(settingsProvider.notifier).setWeatherLocation(picked);
        await ref.read(weatherProvider.notifier).refresh();
      }
    } catch (e) {
      if (mounted) showSnack(context, 'Không tìm được địa điểm. Kiểm tra kết nối mạng.');
    }
  }

  Future<void> _useCurrentLocation() async {
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) {
        if (mounted) showSnack(context, 'Dịch vụ vị trí đang tắt');
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
        if (mounted) showSnack(context, 'Chưa được cấp quyền vị trí');
        return;
      }
      final pos = await Geolocator.getCurrentPosition();
      final loc = GeoLocation(pos.latitude, pos.longitude, 'Vị trí hiện tại');
      await ref.read(settingsProvider.notifier).setWeatherLocation(loc);
      await ref.read(weatherProvider.notifier).refresh();
      if (mounted) showSnack(context, 'Đã dùng vị trí hiện tại');
    } catch (_) {
      if (mounted) showSnack(context, 'Không lấy được vị trí hiện tại. Hãy chọn vị trí thủ công.');
    }
  }
}

final syncDevicesProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  return ref.watch(syncRepoProvider).listDevices();
});

class _AboutCard extends ConsumerWidget {
  const _AboutCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(appDatabaseProvider);
    return FutureBuilder<Map<String, Object>>(
      future: () async {
        final meta = await ref.read(syncRepoProvider).calendarMetadata();
        final prayers = await ref.read(prayerRepoProvider).count();
        final events = (await ref.read(eventRepoProvider).listActive()).length;
        final notes = (await ref.read(noteRepoProvider).listActive()).length;
        return {
          'prayers': prayers,
          'events': events,
          'notes': notes,
          ...meta,
        };
      }(),
      builder: (context, snapshot) {
        final data = snapshot.data ?? const <String, Object>{};
        return SectionCard(
          title: 'Về ứng dụng & quyền riêng tư',
          icon: Icons.privacy_tip_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const InfoLine('Ứng dụng', 'Lịch Việt Nam Premium 1.0.0'),
              const InfoLine('Phạm vi lịch', '01/01/1800 – 31/12/2199'),
              InfoLine('Quy tắc múi giờ', 'UTC+8 trước 1968, UTC+7 từ 1968'),
              if (data['prayers'] != null) InfoLine('Thư viện văn khấn', '${data['prayers']} bài'),
              InfoLine('Sự kiện cá nhân', '${data['events'] ?? 0}'),
              InfoLine('Mục sổ tay', '${data['notes'] ?? 0}'),
              const SizedBox(height: 8),
              const Text(
                'Hoạt động ngoại tuyến, không cần tài khoản. Không có quảng cáo, không có theo dõi. '
                'Dữ liệu cá nhân nằm trong SQLite trên thiết bị; khóa đồng bộ nằm trong Secure Storage. '
                'Chỉ khi bạn bật thời tiết, ứng dụng mới gọi Open-Meteo; chỉ khi bạn bật đồng bộ, ứng dụng mới gửi dữ liệu đã mã hóa. '
                'Nội dung ngày tốt/xấu, giờ hoàng đạo, văn khấn mang tính tham khảo theo phong tục truyền thống.',
              ),
              const SizedBox(height: 6),
              Text('Cơ sở dữ liệu: ${db.db.path.isEmpty ? 'trên thiết bị' : 'SQLite cục bộ'}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ],
          ),
        );
      },
    );
  }
}
