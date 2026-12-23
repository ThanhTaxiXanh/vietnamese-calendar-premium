import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/calendar/almanac.dart';
import '../core/calendar/calendar_engine.dart';
import '../core/calendar/lunar_core.dart';
import '../core/models/event_models.dart';
import '../core/providers.dart';

class SectionCard extends StatelessWidget {
  final String? title;
  final IconData? icon;
  final Widget? trailing;
  final Widget child;
  final EdgeInsetsGeometry padding;

  const SectionCard({
    super.key,
    this.title,
    this.icon,
    this.trailing,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (title != null) ...[
              Row(
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 20, color: theme.colorScheme.primary),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Text(
                      title!,
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  ?trailing,
                ],
              ),
              const SizedBox(height: 12),
            ],
            child,
          ],
        ),
      ),
    );
  }
}

class InfoLine extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;
  const InfoLine(this.label, this.value, {super.key, this.valueColor});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 132,
            child: Text(label, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ),
          Expanded(
            child: Text(
              value,
              style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600, color: valueColor),
            ),
          ),
        ],
      ),
    );
  }
}

class EmptyHint extends StatelessWidget {
  final IconData icon;
  final String text;
  const EmptyHint({super.key, required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 40, color: theme.colorScheme.primary.withValues(alpha: 0.6)),
            const SizedBox(height: 10),
            Text(text, textAlign: TextAlign.center, style: theme.textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}

String weekdayName(int weekday) {
  const names = ['Thứ Hai', 'Thứ Ba', 'Thứ Tư', 'Thứ Năm', 'Thứ Sáu', 'Thứ Bảy', 'Chủ Nhật'];
  return names[(weekday - 1).clamp(0, 6)];
}

String lunarDateText(LunarDate l) => '${l.day}/${l.month}${l.isLeapMonth ? ' nhuận' : ''}/${l.year}';

String qualityLabel(DayQuality q) {
  switch (q) {
    case DayQuality.good:
      return 'Ngày tốt (tham khảo)';
    case DayQuality.neutral:
      return 'Ngày bình hòa (tham khảo)';
    case DayQuality.bad:
      return 'Ngày xấu (tham khảo)';
  }
}

void showSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

Future<String?> promptText(
  BuildContext context, {
  required String title,
  String? label,
  String initial = '',
  String? hint,
  bool obscure = false,
  bool multiline = false,
  int maxLines = 1,
}) {
  final controller = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        autofocus: true,
        obscureText: obscure,
        maxLines: multiline ? maxLines : 1,
        minLines: multiline ? 3 : 1,
        decoration: InputDecoration(labelText: label, hintText: hint),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Hủy')),
        FilledButton(
          onPressed: () => Navigator.pop(context, controller.text.trim()),
          child: const Text('Đồng ý'),
        ),
      ],
    ),
  );
}

Future<bool> confirmDialog(BuildContext context, {required String title, required String message, String confirm = 'Đồng ý'}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(confirm)),
      ],
    ),
  );
  return result ?? false;
}

/// Picks a Gregorian date within the supported range 1800–2199.
Future<SolarDate?> pickSolarDate(BuildContext context, {SolarDate? initial, String title = 'Chọn ngày dương lịch'}) async {
  final picked = await showDatePicker(
    context: context,
    initialDate: (initial ?? SolarDate.fromDateTime(DateTime.now())).toDateTime(),
    firstDate: DateTime(CalendarEngine.minYear, 1, 1),
    lastDate: DateTime(CalendarEngine.maxYear, 12, 31),
    helpText: title,
  );
  return picked == null ? null : SolarDate.fromDateTime(picked);
}

/// Picks a lunar date (year, month with leap support, day).
Future<LunarDate?> pickLunarDate(BuildContext context, {LunarDate? initial, String title = 'Chọn ngày âm lịch'}) async {
  final now = CalendarEngine.solarToLunar(DateTime.now().year, DateTime.now().month, DateTime.now().day);
  var year = initial?.year ?? now.year;
  var month = initial?.month ?? now.month;
  var day = initial?.day ?? now.day;
  var leap = initial?.isLeapMonth ?? false;
  final result = await showDialog<LunarDate>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) {
        final leapMonth = LunarCalendar.leapMonthInYear(year);
        if (!(leap && leapMonth == month)) leap = false;
        final maxDay = LunarCalendar.daysInMonth(year: year, month: month, isLeapMonth: leap);
        if (day > maxDay) day = maxDay;
        return AlertDialog(
          title: Text(title),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    const Text('Năm'),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButton<int>(
                        isExpanded: true,
                        value: year,
                        items: [
                          for (var y = CalendarEngine.minYear; y <= CalendarEngine.maxYear; y++)
                            DropdownMenuItem(value: y, child: Text('$y (${CalendarEngine.solarToLunar(y, 6, 1).canChiYear})')),
                        ],
                        onChanged: (v) => setState(() => year = v ?? year),
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    const Text('Tháng'),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButton<int>(
                        isExpanded: true,
                        value: month,
                        items: [
                          for (var m = 1; m <= 12; m++) DropdownMenuItem(value: m, child: Text('Tháng $m')),
                        ],
                        onChanged: (v) {
                          setState(() {
                            month = v ?? month;
                            if (leapMonth != month) leap = false;
                          });
                        },
                      ),
                    ),
                  ],
                ),
                if (leapMonth == month)
                  Row(
                    children: [
                      const Expanded(child: Text('Tháng nhuận')),
                      Switch(
                        value: leap,
                        onChanged: (v) => setState(() => leap = v),
                      ),
                    ],
                  ),
                Row(
                  children: [
                    const Text('Ngày'),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButton<int>(
                        isExpanded: true,
                        value: day,
                        items: [
                          for (var d = 1; d <= maxDay; d++) DropdownMenuItem(value: d, child: Text('Ngày $d')),
                        ],
                        onChanged: (v) => setState(() => day = v ?? day),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Dương lịch: ${LunarCalendar.toSolar(year: year, month: month, day: day, isLeapMonth: leap).iso}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Hủy')),
            FilledButton(
              onPressed: () => Navigator.pop(context, LunarDate(year: year, month: month, day: day, isLeapMonth: leap)),
              child: const Text('Chọn'),
            ),
          ],
        );
      },
    ),
  );
  return result;
}

/// Asks for a lunar or solar date for utility screens. Returns a SolarDate.
Future<SolarDate?> pickAnyDate(BuildContext context, {required bool lunar, SolarDate? initial}) async {
  if (!lunar) return pickSolarDate(context, initial: initial);
  final lunarInitial = initial == null ? null : CalendarEngine.solarToLunar(initial.year, initial.month, initial.day);
  final picked = await pickLunarDate(context, initial: lunarInitial);
  if (picked == null) return null;
  try {
    return LunarCalendar.toSolar(
      year: picked.year,
      month: picked.month,
      day: picked.day,
      isLeapMonth: picked.isLeapMonth,
    );
  } on ArgumentError catch (e) {
    if (context.mounted) showSnack(context, e.message.toString());
    return null;
  }
}

/// Adds/edits an event and saves it through [EventsController].
Future<void> showEventEditor(
  BuildContext context,
  WidgetRef ref, {
  PersonalEvent? event,
  SolarDate? presetSolar,
}) async {
  final created = await showDialog<bool>(
    context: context,
    builder: (context) => _EventEditorDialog(ref: ref, event: event, presetSolar: presetSolar),
  );
  if (created == true && context.mounted) {
    showSnack(context, event == null ? 'Đã thêm sự kiện' : 'Đã cập nhật sự kiện');
  }
}

class _EventEditorDialog extends StatefulWidget {
  final WidgetRef ref;
  final PersonalEvent? event;
  final SolarDate? presetSolar;
  const _EventEditorDialog({required this.ref, this.event, this.presetSolar});

  @override
  State<_EventEditorDialog> createState() => _EventEditorDialogState();
}

class _EventEditorDialogState extends State<_EventEditorDialog> {
  late final TextEditingController _title;
  late final TextEditingController _note;
  late EventCategory _category;
  late bool _lunar;
  late bool _repeat;
  late bool _reminder;
  late int _reminderMinutes;
  late int _year;
  late int _month;
  late int _day;
  bool _leap = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.event;
    final preset = widget.presetSolar ?? SolarDate.fromDateTime(DateTime.now());
    _title = TextEditingController(text: e?.title ?? '');
    _note = TextEditingController(text: e?.note ?? '');
    _category = e?.category ?? EventCategory.birthday;
    _lunar = e?.system == CalendarSystem.lunar;
    _repeat = e?.repeatAnnually ?? true;
    _reminder = e?.reminderEnabled ?? false;
    _reminderMinutes = e?.reminderMinutes ?? 0;
    if (e != null) {
      _year = e.year;
      _month = e.month;
      _day = e.day;
      _leap = e.isLeapMonth;
    } else {
      // Default to the selected day in the chosen calendar system.
      _lunar = false;
      _year = preset.year;
      _month = preset.month;
      _day = preset.day;
    }
  }

  void _switchSystem(bool lunar) {
    setState(() {
      if (lunar == _lunar) return;
      if (lunar) {
        final lunarDate = CalendarEngine.solarToLunar(_year, _month, _day);
        _year = lunarDate.year;
        _month = lunarDate.month;
        _day = lunarDate.day;
        _leap = lunarDate.isLeapMonth;
      } else {
        final solar = LunarCalendar.toSolar(
          year: _year,
          month: _month,
          day: _day,
          isLeapMonth: _leap,
        );
        _year = solar.year;
        _month = solar.month;
        _day = solar.day;
        _leap = false;
      }
      _lunar = lunar;
    });
  }

  Future<void> _pickDate() async {
    if (_lunar) {
      final picked = await pickLunarDate(
        context,
        initial: LunarDate(year: _year, month: _month, day: _day, isLeapMonth: _leap),
        title: 'Chọn ngày âm lịch',
      );
      if (picked != null) {
        setState(() {
          _year = picked.year;
          _month = picked.month;
          _day = picked.day;
          _leap = picked.isLeapMonth;
        });
      }
    } else {
      final picked = await pickSolarDate(
        context,
        initial: SolarDate(_year, _month, _day),
        title: 'Chọn ngày dương lịch',
      );
      if (picked != null) {
        setState(() {
          _year = picked.year;
          _month = picked.month;
          _day = picked.day;
        });
      }
    }
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _error = 'Vui lòng nhập tiêu đề sự kiện');
      return;
    }
    final now = DateTime.now();
    final existing = widget.event;
    final event = PersonalEvent(
      id: existing?.id ?? 'ev_${now.microsecondsSinceEpoch}_${CryptoRandom.idSuffix()}',
      title: title,
      note: _note.text.trim(),
      category: _category,
      system: _lunar ? CalendarSystem.lunar : CalendarSystem.solar,
      year: _year,
      month: _month,
      day: _day,
      isLeapMonth: _lunar && _leap,
      repeatAnnually: _repeat,
      reminderMinutes: _reminderMinutes,
      reminderEnabled: _reminder,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
      version: (existing?.version ?? 0) + 1,
    );
    await widget.ref.read(eventsProvider.notifier).save(event);
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final leapMonth = _lunar ? LunarCalendar.leapMonthInYear(_year) : 0;
    final canLeap = _lunar && leapMonth == _month;
    return AlertDialog(
      title: Text(widget.event == null ? 'Thêm sự kiện' : 'Sửa sự kiện'),
      content: SingleChildScrollView(
        child: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _title,
                decoration: const InputDecoration(labelText: 'Tiêu đề', hintText: 'Sinh nhật mẹ, giỗ ông nội...'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _note,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Ghi chú'),
              ),
              const SizedBox(height: 12),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('Dương lịch'), icon: Icon(Icons.calendar_today, size: 16)),
                  ButtonSegment(value: true, label: Text('Âm lịch'), icon: Icon(Icons.nightlight_round, size: 16)),
                ],
                selected: {_lunar},
                onSelectionChanged: (s) => _switchSystem(s.first),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _pickDate,
                icon: const Icon(Icons.event),
                label: Text(
                  _lunar
                      ? 'Ngày ${_day.toString().padLeft(2, '0')}/${_month.toString().padLeft(2, '0')}${_leap ? ' nhuận' : ''}/$_year'
                      : 'Ngày ${_day.toString().padLeft(2, '0')}/${_month.toString().padLeft(2, '0')}/$_year',
                ),
              ),
              if (_lunar) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        canLeap ? 'Tháng $_month năm $_year là tháng nhuận' : 'Tháng $_month năm $_year là tháng thường',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    if (canLeap)
                      FilterChip(
                        label: const Text('Tháng nhuận'),
                        selected: _leap,
                        onSelected: (v) => setState(() => _leap = v),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 10),
              DropdownButtonFormField<EventCategory>(
                initialValue: _category,
                decoration: const InputDecoration(labelText: 'Phân loại'),
                items: [
                  for (final c in EventCategory.values)
                    DropdownMenuItem(value: c, child: Text(c.label)),
                ],
                onChanged: (v) => setState(() => _category = v ?? _category),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Lặp lại hằng năm'),
                value: _repeat,
                onChanged: (v) => setState(() => _repeat = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Nhắc trước'),
                subtitle: const Text('Thông báo vào 08:00 ngày diễn ra trừ thời gian nhắc'),
                value: _reminder,
                onChanged: (v) => setState(() => _reminder = v),
              ),
              if (_reminder)
                DropdownButtonFormField<int>(
                  initialValue: _reminderMinutes,
                  decoration: const InputDecoration(labelText: 'Nhắc trước bao lâu'),
                  items: const [
                    DropdownMenuItem(value: 0, child: Text('Đúng ngày (08:00)')),
                    DropdownMenuItem(value: 60, child: Text('Trước 1 giờ')),
                    DropdownMenuItem(value: 1440, child: Text('Trước 1 ngày')),
                    DropdownMenuItem(value: 2880, child: Text('Trước 2 ngày')),
                    DropdownMenuItem(value: 10080, child: Text('Trước 1 tuần')),
                  ],
                  onChanged: (v) => setState(() => _reminderMinutes = v ?? 0),
                ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
        FilledButton(onPressed: _save, child: const Text('Lưu')),
      ],
    );
  }
}

class CryptoRandom {
  static int _counter = 0;
  static String idSuffix() {
    _counter = (_counter + 1) & 0xffff;
    return _counter.toRadixString(16).padLeft(4, '0');
  }
}
