import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../shared/widgets.dart';
import 'prayer_reader_page.dart';

enum _PrayerFilter { all, favorites, recent }

class PrayersPage extends ConsumerStatefulWidget {
  const PrayersPage({super.key});

  @override
  ConsumerState<PrayersPage> createState() => _PrayersPageState();
}

class _PrayersPageState extends ConsumerState<PrayersPage> {
  String _query = '';
  String? _category;
  _PrayerFilter _filter = _PrayerFilter.all;

  @override
  Widget build(BuildContext context) {
    final prayersAsync = ref.watch(prayersProvider);
    final categories = ref.watch(prayerCategoriesProvider).value ?? const <String>[];
    final favorites = ref.watch(prayerFavoritesProvider).value ?? const <String>{};
    final recent = ref.watch(prayerHistoryProvider).value ?? const [];
    final recentIds = recent.map((e) => e.id).toSet();
    final all = prayersAsync.value ?? const [];

    var filtered = all.where((a) {
      if (_filter == _PrayerFilter.favorites && !favorites.contains(a.id)) return false;
      if (_filter == _PrayerFilter.recent && !recentIds.contains(a.id)) return false;
      if (_category != null && a.category != _category) return false;
      if (_query.isNotEmpty) {
        final q = _query.toLowerCase();
        final hay = '${a.title} ${a.category} ${a.occasion} ${a.region} ${a.tags.join(' ')} ${a.content}'.toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(
            children: [
              Expanded(
                child: Text('Văn khấn', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.tertiary.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text('${all.length} bài', style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: TextField(
            decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Tìm theo tên, dịp, nội dung...'),
            onChanged: (v) => setState(() => _query = v.trim()),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              for (final f in _PrayerFilter.values)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(switch (f) {
                      _PrayerFilter.all => 'Tất cả',
                      _PrayerFilter.favorites => 'Yêu thích',
                      _PrayerFilter.recent => 'Đã đọc gần đây',
                    }),
                    selected: _filter == f,
                    onSelected: (_) => setState(() => _filter = f),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: FilterChip(
                  label: const Text('Mọi danh mục'),
                  selected: _category == null,
                  onSelected: (_) => setState(() => _category = null),
                ),
              ),
              for (final c in categories)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilterChip(
                    label: Text(c),
                    selected: _category == c,
                    onSelected: (_) => setState(() => _category = _category == c ? null : c),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: prayersAsync.isLoading && all.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : filtered.isEmpty
                  ? EmptyHint(
                      icon: Icons.menu_book_outlined,
                      text: all.isEmpty
                          ? 'Chưa có dữ liệu văn khấn.'
                          : 'Không tìm thấy bài văn khấn phù hợp.',
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, i) {
                        final a = filtered[i];
                        final isFav = favorites.contains(a.id);
                        return Card(
                          child: ListTile(
                            contentPadding: const EdgeInsets.fromLTRB(14, 6, 4, 6),
                            title: Text(a.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                            subtitle: Text('${a.category} · ${a.region}\n${a.occasion}', maxLines: 2, overflow: TextOverflow.ellipsis),
                            isThreeLine: true,
                            onTap: () {
                              Navigator.of(context).push(MaterialPageRoute<void>(
                                builder: (_) => PrayerReaderPage(article: a),
                              ));
                            },
                            trailing: IconButton(
                              tooltip: isFav ? 'Bỏ yêu thích' : 'Yêu thích',
                              icon: Icon(isFav ? Icons.favorite : Icons.favorite_border,
                                  color: isFav ? Theme.of(context).colorScheme.error : null),
                              onPressed: () => ref.read(prayerFavoritesProvider.notifier).toggle(a.id),
                            ),
                          ),
                        );
                      },
                    ),
        ),
      ],
    );
  }
}
