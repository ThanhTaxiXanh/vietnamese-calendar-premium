import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/models/prayer_models.dart';
import '../../core/providers.dart';
import '../../shared/widgets.dart';

/// Reader with font size control, reading mode, auto scroll, system TTS,
/// copy and share.
class PrayerReaderPage extends ConsumerStatefulWidget {
  final PrayerArticle article;
  const PrayerReaderPage({super.key, required this.article});

  @override
  ConsumerState<PrayerReaderPage> createState() => _PrayerReaderPageState();
}

class _PrayerReaderPageState extends ConsumerState<PrayerReaderPage> {
  final ScrollController _scroll = ScrollController();
  final FlutterTts _tts = FlutterTts();
  double _fontSize = 17;
  bool _autoScroll = false;
  bool _readingMode = false;
  bool _speaking = false;
  bool _ttsAvailable = true;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      try {
        await ref.read(prayerRepoProvider).recordRead(widget.article.id);
        ref.invalidate(prayerHistoryProvider);
      } catch (_) {
        // history is not critical
      }
    });
    _initTts();
  }

  Future<void> _initTts() async {
    try {
      await _tts.setLanguage('vi-VN');
      await _tts.setSpeechRate(0.45);
      await _tts.setVolume(1.0);
      await _tts.setPitch(1.0);
      _tts.setCompletionHandler(() {
        if (mounted) setState(() => _speaking = false);
      });
      _tts.setCancelHandler(() {
        if (mounted) setState(() => _speaking = false);
      });
    } catch (_) {
      _ttsAvailable = false;
    }
  }

  Future<void> _toggleSpeak() async {
    if (!_ttsAvailable) {
      showSnack(context, 'Thiết bị không hỗ trợ đọc văn bản (TTS).');
      return;
    }
    if (_speaking) {
      await _tts.stop();
      setState(() => _speaking = false);
      return;
    }
    final text = widget.article.content.replaceAll('## ', '');
    setState(() => _speaking = true);
    await _tts.speak(text);
  }

  void _toggleAutoScroll() {
    setState(() => _autoScroll = !_autoScroll);
    _timer?.cancel();
    if (_autoScroll) {
      _timer = Timer.periodic(const Duration(milliseconds: 60), (_) {
        if (!_scroll.hasClients) return;
        final max = _scroll.position.maxScrollExtent;
        final next = _scroll.offset + 1.2;
        if (next >= max) {
          _scroll.jumpTo(max);
          _timer?.cancel();
          if (mounted) setState(() => _autoScroll = false);
        } else {
          _scroll.jumpTo(next);
        }
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _scroll.dispose();
    _tts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final a = widget.article;
    final isFav = (ref.watch(prayerFavoritesProvider).value ?? const <String>{}).contains(a.id);
    final paragraphs = a.content.split('\n\n');
    final bg = _readingMode ? const Color(0xFFF4EEDC) : theme.scaffoldBackgroundColor;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        title: Text(_readingMode ? '' : 'Văn khấn', style: const TextStyle(fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            tooltip: isFav ? 'Bỏ yêu thích' : 'Yêu thích',
            icon: Icon(isFav ? Icons.favorite : Icons.favorite_border, color: isFav ? theme.colorScheme.error : null),
            onPressed: () => ref.read(prayerFavoritesProvider.notifier).toggle(a.id),
          ),
          IconButton(
            tooltip: _readingMode ? 'Thoát chế độ đọc' : 'Chế độ đọc',
            icon: Icon(_readingMode ? Icons.fullscreen_exit : Icons.chrome_reader_mode_outlined),
            onPressed: () => setState(() => _readingMode = !_readingMode),
          ),
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'copy') {
                await Clipboard.setData(ClipboardData(text: '${a.title}\n\n${a.content}'));
                if (context.mounted) showSnack(context, 'Đã sao chép bài văn khấn');
              } else if (v == 'share') {
                await SharePlus.instance.share(ShareParams(text: '${a.title}\n\n${a.content}'));
              } else if (v == 'info') {
                _showInfo(context);
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'copy', child: ListTile(leading: Icon(Icons.copy), title: Text('Sao chép'))),
              PopupMenuItem(value: 'share', child: ListTile(leading: Icon(Icons.share_outlined), title: Text('Chia sẻ'))),
              PopupMenuItem(value: 'info', child: ListTile(leading: Icon(Icons.info_outline), title: Text('Nguồn & bản quyền'))),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
              children: [
                if (_readingMode) const SizedBox(height: 8),
                Text(a.title, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800, color: const Color(0xFF1C2A27))),
                const SizedBox(height: 6),
                Text(
                  '${a.category} · ${a.region} · ${a.occasion}',
                  style: TextStyle(color: _readingMode ? const Color(0xFF0F6E5C) : theme.colorScheme.primary, fontWeight: FontWeight.w600),
                ),
                const Divider(height: 24),
                for (final p in paragraphs)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: p.startsWith('## ')
                        ? Text(
                            p.replaceFirst('## ', ''),
                            style: TextStyle(
                              fontSize: _fontSize + 1,
                              fontWeight: FontWeight.w800,
                              color: _readingMode ? const Color(0xFF1C2A27) : theme.colorScheme.onSurface,
                            ),
                          )
                        : Text(
                            p,
                            style: TextStyle(
                              fontSize: _fontSize,
                              height: 1.65,
                              color: _readingMode ? const Color(0xFF1C2A27) : theme.colorScheme.onSurface,
                            ),
                          ),
                  ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: (_readingMode ? const Color(0xFFFAF6EC) : theme.colorScheme.surfaceContainerHighest).withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Nguồn: ${a.source}', style: theme.textTheme.bodySmall?.copyWith(color: _readingMode ? const Color(0xFF1C2A27) : null)),
                      Text('Quyền sử dụng: ${a.license}', style: theme.textTheme.bodySmall?.copyWith(color: _readingMode ? const Color(0xFF1C2A27) : null)),
                      Text('Phiên bản: ${a.version} · Mã: ${a.id}', style: theme.textTheme.bodySmall?.copyWith(color: _readingMode ? const Color(0xFF1C2A27) : null)),
                      const SizedBox(height: 4),
                      Text('Nội dung mang tính tham khảo theo phong tục truyền thống.', style: theme.textTheme.bodySmall?.copyWith(color: _readingMode ? const Color(0xFF1C2A27) : null)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (!_readingMode)
            SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  border: Border(top: BorderSide(color: theme.colorScheme.outlineVariant.withValues(alpha: 0.6))),
                ),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Giảm chữ',
                      icon: const Icon(Icons.text_decrease),
                      onPressed: _fontSize > 13 ? () => setState(() => _fontSize -= 1) : null,
                    ),
                    IconButton(
                      tooltip: 'Tăng chữ',
                      icon: const Icon(Icons.text_increase),
                      onPressed: _fontSize < 30 ? () => setState(() => _fontSize += 1) : null,
                    ),
                    IconButton(
                      tooltip: _speaking ? 'Dừng đọc' : 'Đọc bằng TTS',
                      icon: Icon(_speaking ? Icons.stop_circle_outlined : Icons.record_voice_over_outlined),
                      onPressed: _toggleSpeak,
                    ),
                    IconButton(
                      tooltip: _autoScroll ? 'Dừng tự cuộn' : 'Tự cuộn',
                      icon: Icon(_autoScroll ? Icons.pause_circle_outline : Icons.swap_vert),
                      onPressed: _toggleAutoScroll,
                    ),
                    const Spacer(),
                    Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: Text('Chữ ${_fontSize.round()}', style: theme.textTheme.labelMedium),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _showInfo(BuildContext context) {
    final a = widget.article;
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(a.title),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InfoLine('Mã bài', a.id),
              InfoLine('Danh mục', a.category),
              InfoLine('Vùng miền', a.region),
              InfoLine('Dịp sử dụng', a.occasion),
              InfoLine('Nguồn', a.source),
              InfoLine('Quyền sử dụng', a.license),
              InfoLine('Phiên bản', a.version),
              InfoLine('Từ khóa', a.tags.join(', ')),
            ],
          ),
        ),
        actions: [
          FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Đóng')),
        ],
      ),
    );
  }
}
