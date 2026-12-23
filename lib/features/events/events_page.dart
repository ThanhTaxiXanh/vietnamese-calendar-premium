import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/calendar/lunar_core.dart';
import '../../core/models/event_models.dart';
import '../../core/models/note_models.dart';
import '../../core/providers.dart';
import '../../shared/widgets.dart';

/// Tab "Sự kiện" + "Sổ tay".
class EventsPage extends StatelessWidget {
  const EventsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text('Sự kiện & Sổ tay',
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                ),
              ],
            ),
          ),
          const TabBar(
            tabs: [
              Tab(text: 'Sự kiện'),
              Tab(text: 'Sổ tay'),
            ],
          ),
          const Expanded(
            child: TabBarView(
              children: [
                _EventsTab(),
                _NotesTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EventsTab extends ConsumerStatefulWidget {
  const _EventsTab();

  @override
  ConsumerState<_EventsTab> createState() => _EventsTabState();
}

class _EventsTabState extends ConsumerState<_EventsTab> {
  String _query = '';
  EventCategory? _category;

  @override
  Widget build(BuildContext context) {
    final eventsAsync = ref.watch(eventsProvider);
    final events = eventsAsync.value ?? const <PersonalEvent>[];
    final filtered = events.where((e) {
      if (_category != null && e.category != _category) return false;
      if (_query.isNotEmpty) {
        final q = _query.toLowerCase();
        if (!e.title.toLowerCase().contains(q) && !e.note.toLowerCase().contains(q)) return false;
      }
      return true;
    }).toList();
    filtered.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Tìm sự kiện...',
                  ),
                  onChanged: (v) => setState(() => _query = v.trim()),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: () => showEventEditor(context, ref),
                icon: const Icon(Icons.add),
                label: const Text('Thêm'),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: const Text('Tất cả'),
                  selected: _category == null,
                  onSelected: (_) => setState(() => _category = null),
                ),
              ),
              for (final c in EventCategory.values)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(c.label),
                    selected: _category == c,
                    onSelected: (_) => setState(() => _category = c),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: eventsAsync.isLoading && events.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : filtered.isEmpty
                  ? EmptyHint(
                      icon: Icons.event_busy_outlined,
                      text: events.isEmpty
                          ? 'Chưa có sự kiện nào.\nNhấn "Thêm" để tạo sinh nhật, ngày giỗ, kỷ niệm.'
                          : 'Không tìm thấy sự kiện phù hợp.',
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, i) => _EventTile(event: filtered[i]),
                    ),
        ),
      ],
    );
  }
}

class _EventTile extends ConsumerWidget {
  final PersonalEvent event;
  const _EventTile({required this.event});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final next = EventRecurrence.nextOccurrence(
      event,
      SolarDate.fromDateTime(DateTime.now()),
      maxYears: event.repeatAnnually ? 4 : 200,
    );
    final summary = event.system == CalendarSystem.lunar
        ? 'Âm lịch: ${event.day}/${event.month}${event.isLeapMonth ? ' nhuận' : ''}'
        : 'Dương lịch: ${event.day}/${event.month}';
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(14, 6, 4, 6),
        leading: CircleAvatar(
          backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.14),
          child: Icon(_iconFor(event.category), color: theme.colorScheme.primary),
        ),
        title: Text(event.title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${event.category.label} · $summary${event.repeatAnnually ? ' · Lặp hằng năm' : ''}'),
            if (event.system == CalendarSystem.lunar)
              Text(
                _safeLunarToSolar(event).isEmpty
                    ? 'Năm âm lịch ${event.year}'
                    : 'Năm ${event.year}: ${_safeLunarToSolar(event)}',
              ),
            if (next != null)
              Text(
                'Lần tới: ${weekdayName(next.date.toDateTime().weekday)}, ${next.date.day}/${next.date.month}/${next.date.year}'
                '${next.fallbackNote != null ? ' · ${next.fallbackNote}' : ''}',
                style: TextStyle(color: theme.colorScheme.primary, fontWeight: FontWeight.w600),
              ),
            if (event.reminderEnabled) Text('Nhắc trước ${_reminderLabel(event.reminderMinutes)}'),
            if (event.note.isNotEmpty) Text(event.note, maxLines: 2, overflow: TextOverflow.ellipsis),
          ],
        ),
        isThreeLine: true,
        trailing: PopupMenuButton<String>(
          onSelected: (action) async {
            if (action == 'edit') {
              await showEventEditor(context, ref, event: event);
            } else if (action == 'delete') {
              final ok = await confirmDialog(context,
                  title: 'Xóa sự kiện',
                  message: 'Xóa "${event.title}"? Sự kiện sẽ được giữ dưới dạng đã xóa để đồng bộ.',
                  confirm: 'Xóa');
              if (ok) {
                await ref.read(eventsProvider.notifier).delete(event);
                if (context.mounted) showSnack(context, 'Đã xóa sự kiện');
              }
            }
          },
          itemBuilder: (context) => const [
            PopupMenuItem(value: 'edit', child: ListTile(leading: Icon(Icons.edit_outlined), title: Text('Sửa'))),
            PopupMenuItem(value: 'delete', child: ListTile(leading: Icon(Icons.delete_outline), title: Text('Xóa'))),
          ],
        ),
      ),
    );
  }

  static String _safeLunarToSolar(PersonalEvent e) {
    try {
      if (!e.repeatAnnually) return 'Dương lịch: ${LunarCalendar.toSolar(year: e.year, month: e.month, day: e.day, isLeapMonth: e.isLeapMonth).iso}';
      return '';
    } on ArgumentError {
      return '';
    }
  }

  static String _reminderLabel(int minutes) {
    if (minutes == 0) return 'vào ngày diễn ra';
    if (minutes % 1440 == 0) return '${minutes ~/ 1440} ngày';
    if (minutes % 60 == 0) return '${minutes ~/ 60} giờ';
    return '$minutes phút';
  }

  static IconData _iconFor(EventCategory c) {
    switch (c) {
      case EventCategory.birthday:
        return Icons.cake_outlined;
      case EventCategory.deathAnniversary:
        return Icons.local_florist_outlined;
      case EventCategory.anniversary:
        return Icons.favorite_border;
      case EventCategory.holiday:
        return Icons.celebration_outlined;
      case EventCategory.other:
        return Icons.push_pin_outlined;
    }
  }
}

class _NotesTab extends ConsumerStatefulWidget {
  const _NotesTab();

  @override
  ConsumerState<_NotesTab> createState() => _NotesTabState();
}

class _NotesTabState extends ConsumerState<_NotesTab> {
  String _query = '';
  NoteType? _type;

  @override
  Widget build(BuildContext context) {
    final notesAsync = ref.watch(notesProvider);
    final notes = notesAsync.value ?? const <NoteItem>[];
    final filtered = notes.where((n) {
      if (_type != null && n.type != _type) return false;
      if (_query.isNotEmpty) {
        final q = _query.toLowerCase();
        if (!n.title.toLowerCase().contains(q) && !n.content.toLowerCase().contains(q)) return false;
      }
      return true;
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Tìm trong sổ tay...'),
                  onChanged: (v) => setState(() => _query = v.trim()),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: () => _editNote(context, null),
                icon: const Icon(Icons.add),
                label: const Text('Thêm'),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: const Text('Tất cả'),
                  selected: _type == null,
                  onSelected: (_) => setState(() => _type = null),
                ),
              ),
              for (final t in NoteType.values)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(t.label),
                    selected: _type == t,
                    onSelected: (_) => setState(() => _type = t),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: notesAsync.isLoading && notes.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : filtered.isEmpty
                  ? const EmptyHint(
                      icon: Icons.sticky_note_2_outlined,
                      text: 'Sổ tay trống.\nThêm ghi chú, việc cần làm hoặc ngày quan trọng.',
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, i) {
                        final n = filtered[i];
                        return Card(
                          child: ListTile(
                            leading: n.type == NoteType.todo
                                ? Checkbox(
                                    value: n.isDone,
                                    onChanged: (_) => ref.read(notesProvider.notifier).toggleDone(n),
                                  )
                                : Icon(
                                    n.type == NoteType.importantDate ? Icons.event_available_outlined : Icons.notes,
                                    color: Theme.of(context).colorScheme.primary,
                                  ),
                            title: Text(
                              n.title,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                decoration: n.isDone ? TextDecoration.lineThrough : null,
                              ),
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${n.type.label}${n.dueDate != null ? ' · Hạn: ${n.dueDate}' : ''}'),
                                if (n.content.isNotEmpty)
                                  Text(n.content, maxLines: 3, overflow: TextOverflow.ellipsis),
                              ],
                            ),
                            trailing: PopupMenuButton<String>(
                              onSelected: (a) async {
                                if (a == 'edit') {
                                  await _editNote(context, n);
                                } else if (a == 'delete') {
                                  final ok = await confirmDialog(context, title: 'Xóa mục', message: 'Xóa "${n.title}"?', confirm: 'Xóa');
                                  if (ok) {
                                    await ref.read(notesProvider.notifier).delete(n);
                                    if (context.mounted) showSnack(context, 'Đã xóa');
                                  }
                                }
                              },
                              itemBuilder: (context) => const [
                                PopupMenuItem(value: 'edit', child: ListTile(leading: Icon(Icons.edit_outlined), title: Text('Sửa'))),
                                PopupMenuItem(value: 'delete', child: ListTile(leading: Icon(Icons.delete_outline), title: Text('Xóa'))),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
        ),
      ],
    );
  }

  Future<void> _editNote(BuildContext context, NoteItem? note) async {
    final titleCtrl = TextEditingController(text: note?.title ?? '');
    final contentCtrl = TextEditingController(text: note?.content ?? '');
    var type = note?.type ?? NoteType.note;
    var dueDate = note?.dueDate;
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(note == null ? 'Thêm vào sổ tay' : 'Sửa mục'),
          content: SingleChildScrollView(
            child: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Tiêu đề')),
                  const SizedBox(height: 8),
                  TextField(controller: contentCtrl, maxLines: 4, decoration: const InputDecoration(labelText: 'Nội dung')),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<NoteType>(
                    initialValue: type,
                    decoration: const InputDecoration(labelText: 'Loại'),
                    items: [for (final t in NoteType.values) DropdownMenuItem(value: t, child: Text(t.label))],
                    onChanged: (v) => setState(() => type = v ?? type),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: Text(dueDate == null ? 'Không đặt ngày' : 'Ngày: $dueDate')),
                      TextButton(
                        onPressed: () async {
                          final picked = await pickSolarDate(context);
                          if (picked != null) setState(() => dueDate = picked.iso);
                        },
                        child: const Text('Chọn ngày'),
                      ),
                      if (dueDate != null)
                        IconButton(icon: const Icon(Icons.close), onPressed: () => setState(() => dueDate = null)),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
            FilledButton(
              onPressed: () async {
                final title = titleCtrl.text.trim();
                if (title.isEmpty) return;
                final now = DateTime.now();
                final item = NoteItem(
                  id: note?.id ?? 'note_${now.microsecondsSinceEpoch}_${CryptoRandom.idSuffix()}',
                  title: title,
                  content: contentCtrl.text.trim(),
                  type: type,
                  isDone: note?.isDone ?? false,
                  dueDate: dueDate,
                  createdAt: note?.createdAt ?? now,
                  updatedAt: now,
                  version: (note?.version ?? 0) + 1,
                );
                await ref.read(notesProvider.notifier).save(item);
                if (context.mounted) Navigator.pop(context, true);
              },
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    );
    if (saved == true && context.mounted) showSnack(context, 'Đã lưu sổ tay');
  }
}
