import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/calendar/almanac.dart';
import '../../core/calendar/calendar_engine.dart';
import '../../core/calendar/lunar_core.dart';
import '../../core/festivals/festivals.dart';
import '../../core/models/event_models.dart';
import '../../core/models/weather_models.dart';
import '../../core/providers.dart';
import '../../shared/widgets.dart';

class CalendarPage extends ConsumerWidget {
  const CalendarPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(selectedDateProvider);
    final mode = ref.watch(calendarViewModeProvider);
    final day = CalendarEngine.fromSolarDate(selected);
    final theme = Theme.of(context);

    void shift(int direction) {
      if (mode == CalendarViewMode.week) {
        ref.read(selectedDateProvider.notifier).state = selected.addDays(7 * direction);
      } else if (mode == CalendarViewMode.year) {
        final year = (selected.year + direction).clamp(CalendarEngine.minYear, CalendarEngine.maxYear);
        final d = selected.day.clamp(1, DateTime(year, selected.month + 1, 0).day);
        ref.read(selectedDateProvider.notifier).state = SolarDate(year, selected.month, d);
      } else {
        var year = selected.year;
        var month = selected.month + direction;
        if (month < 1) {
          month = 12;
          year--;
        } else if (month > 12) {
          month = 1;
          year++;
        }
        if (year < CalendarEngine.minYear || year > CalendarEngine.maxYear) return;
        final d = selected.day.clamp(1, DateTime(year, month + 1, 0).day);
        ref.read(selectedDateProvider.notifier).state = SolarDate(year, month, d);
      }
    }

    final title = mode == CalendarViewMode.year
        ? 'Năm ${selected.year} (${day.yearCanChi})'
        : mode == CalendarViewMode.week
            ? 'Tuần ${CalendarEngine.weekOf(selected).first.solar.day}/${CalendarEngine.weekOf(selected).first.solar.month} – ${CalendarEngine.weekOf(selected).last.solar.day}/${CalendarEngine.weekOf(selected).last.solar.month}'
            : 'Tháng ${selected.month} năm ${selected.year}';

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Lịch Việt Nam', style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                    Text(title, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Chọn ngày',
                icon: const Icon(Icons.search),
                onPressed: () async {
                  final picked = await pickSolarDate(context, initial: selected, title: 'Tìm ngày');
                  if (picked != null) ref.read(selectedDateProvider.notifier).state = picked;
                },
              ),
              IconButton(
                tooltip: 'Hôm nay',
                icon: const Icon(Icons.today),
                onPressed: () {
                  ref.read(selectedDateProvider.notifier).state = SolarDate.fromDateTime(DateTime.now());
                },
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              IconButton(onPressed: () => shift(-1), tooltip: 'Trước', icon: const Icon(Icons.chevron_left)),
              Expanded(
                child: SegmentedButton<CalendarViewMode>(
                  showSelectedIcon: false,
                  style: const ButtonStyle(visualDensity: VisualDensity.compact),
                  segments: const [
                    ButtonSegment(value: CalendarViewMode.month, label: Text('Tháng')),
                    ButtonSegment(value: CalendarViewMode.week, label: Text('Tuần')),
                    ButtonSegment(value: CalendarViewMode.year, label: Text('Năm')),
                  ],
                  selected: {mode},
                  onSelectionChanged: (s) => ref.read(calendarViewModeProvider.notifier).state = s.first,
                ),
              ),
              IconButton(onPressed: () => shift(1), tooltip: 'Sau', icon: const Icon(Icons.chevron_right)),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: switch (mode) {
            CalendarViewMode.month => _MonthHome(selected: selected, day: day),
            CalendarViewMode.week => _WeekView(selected: selected),
            CalendarViewMode.year => _YearView(year: selected.year),
          },
        ),
      ],
    );
  }
}

class _MonthHome extends ConsumerWidget {
  final SolarDate selected;
  final CalendarDay day;
  const _MonthHome({required this.selected, required this.day});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider).value ?? const AppSettings();
    final order = settings.homeCardOrder;
    final cards = <String, Widget>{
      'day': _DayCard(day: day),
      'weather': const _WeatherCard(),
      'almanac': _AlmanacCard(day: day),
      'festivals': _FestivalsCard(day: day),
      'events': _UpcomingEventsCard(selected: selected),
      'month': _MonthGridCard(selected: selected),
    };
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
      itemCount: order.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, i) => cards[order[i]] ?? const SizedBox.shrink(),
    );
  }
}

class _DayCard extends ConsumerWidget {
  final CalendarDay day;
  const _DayCard({required this.day});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isToday = day.solar == SolarDate.fromDateTime(DateTime.now());
    return SectionCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 64,
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    Text('${day.solar.day}', style: theme.textTheme.headlineMedium?.copyWith(color: theme.colorScheme.onPrimary, fontWeight: FontWeight.w800, height: 1)),
                    Text('Tháng ${day.solar.month}', style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onPrimary)),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text('${weekdayName(day.weekday)}, ${day.solar.day}/${day.solar.month}/${day.solar.year}',
                            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                        if (isToday) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(color: theme.colorScheme.tertiary.withValues(alpha: 0.25), borderRadius: BorderRadius.circular(8)),
                            child: const Text('Hôm nay', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text('Âm lịch: ${lunarDateText(day.lunar)}',
                        style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600, color: theme.colorScheme.primary)),
                    const SizedBox(height: 2),
                    Text('Ngày ${day.dayCanChi} · Tháng ${day.monthCanChi} · Năm ${day.yearCanChi}',
                        style: theme.textTheme.bodySmall),
                    const SizedBox(height: 2),
                    Text('Tiết khí: ${day.solarTerm.name} — ${day.solarTerm.meaning}', style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => showEventEditor(context, ref, presetSolar: day.solar),
                icon: const Icon(Icons.add_alert_outlined, size: 18),
                label: const Text('Thêm sự kiện'),
              ),
              OutlinedButton.icon(
                onPressed: () => _showDayDetail(context, ref, day),
                icon: const Icon(Icons.info_outline, size: 18),
                label: const Text('Chi tiết ngày'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

void _showDayDetail(BuildContext context, WidgetRef ref, CalendarDay day) {
  final events = ref.read(eventsProvider).value ?? const <PersonalEvent>[];
  final occurrences = events
      .expand((e) => EventRecurrence.occurrencesBetween(e, day.solar, day.solar))
      .toList();
  final festivals = Festivals.onDay(day);
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.8,
      maxChildSize: 0.95,
      builder: (context, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          Text('${weekdayName(day.weekday)}, ${day.solar.day}/${day.solar.month}/${day.solar.year}',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          Text('Âm lịch: ${lunarDateText(day.lunar)} · ${day.yearCanChi}',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.primary)),
          const SizedBox(height: 12),
          SectionCard(
            title: 'Lịch vạn niên',
            icon: Icons.auto_awesome,
            child: Column(
              children: [
                InfoLine('Ngày Can Chi', day.dayCanChi),
                InfoLine('Tháng Can Chi', day.monthCanChi),
                InfoLine('Năm Can Chi', day.yearCanChi),
                InfoLine('Tiết khí', '${day.solarTerm.name} (${day.solarTerm.meaning})'),
                InfoLine('Trực', '${day.truc.name} — ${day.truc.note}'),
                InfoLine('Đánh giá', qualityLabel(day.quality)),
                InfoLine('Hỷ thần', day.hyThanDirection),
                InfoLine('Tài thần', day.taiThanDirection),
                if (day.isTamNuong) const InfoLine('Lưu ý', 'Ngày Tam nương (tham khảo)'),
                if (day.isNguyetKy) const InfoLine('Lưu ý', 'Ngày Nguyệt kỵ (tham khảo)'),
                if (day.isHoangDaoDay) const InfoLine('Hoàng đạo', 'Ngày Hoàng đạo (tham khảo)'),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: 'Giờ hoàng đạo',
            icon: Icons.schedule,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final h in day.goodHours)
                  Chip(
                    label: Text('${h.name} · ${h.range}'),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
          ),
          if (festivals.isNotEmpty) ...[
            const SizedBox(height: 12),
            SectionCard(
              title: 'Ngày lễ, ngày kỷ niệm',
              icon: Icons.celebration_outlined,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final f in festivals) _FestivalTile(festival: f.festival),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          SectionCard(
            title: 'Sự kiện của bạn trong ngày',
            icon: Icons.event_available,
            trailing: IconButton(
              icon: const Icon(Icons.add),
              tooltip: 'Thêm sự kiện ngày này',
              onPressed: () {
                Navigator.pop(context);
                showEventEditor(context, ref, presetSolar: day.solar);
              },
            ),
            child: occurrences.isEmpty
                ? const Text('Chưa có sự kiện nào trong ngày này.')
                : Column(
                    children: [
                      for (final o in occurrences)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(_categoryIcon(o.event.category), color: Theme.of(context).colorScheme.primary),
                          title: Text(o.event.title),
                          subtitle: Text([
                            o.event.category.label,
                            if (o.fallbackNote != null) o.fallbackNote!,
                            if (o.event.note.isNotEmpty) o.event.note,
                          ].join(' · ')),
                        ),
                    ],
                  ),
          ),
          const SizedBox(height: 8),
          Text(
            'Thông tin ngày tốt/xấu, giờ hoàng đạo, hướng xuất hành, sao tốt/xấu được tổng hợp theo tín ngưỡng dân gian, chỉ mang tính tham khảo.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    ),
  );
}

IconData _categoryIcon(EventCategory c) {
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

class _FestivalTile extends StatelessWidget {
  final Festival festival;
  const _FestivalTile({required this.festival});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(festival.name, style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w700))),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: festival.isPublicHoliday
                      ? theme.colorScheme.primary.withValues(alpha: 0.14)
                      : theme.colorScheme.tertiary.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  festival.isPublicHoliday ? 'Nghỉ chính thức' : 'Truyền thống / kỷ niệm',
                  style: theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          Text(festival.description, style: theme.textTheme.bodySmall),
          if (festival.legalNote != null)
            Text(festival.legalNote!, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}

class _AlmanacCard extends ConsumerWidget {
  final CalendarDay day;
  const _AlmanacCard({required this.day});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return SectionCard(
      title: 'Ngày tốt xấu & giờ hoàng đạo',
      icon: Icons.auto_awesome,
      trailing: IconButton(
        icon: const Icon(Icons.open_in_new, size: 18),
        tooltip: 'Xem chi tiết',
        onPressed: () => _showDayDetail(context, ref, day),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InfoLine(
            'Đánh giá',
            qualityLabel(day.quality),
            valueColor: day.quality == DayQuality.good
                ? Colors.green.shade700
                : day.quality == DayQuality.bad
                    ? theme.colorScheme.error
                    : null,
          ),
          InfoLine('Trực', day.truc.name),
          InfoLine('Hỷ thần', day.hyThanDirection),
          InfoLine('Tài thần', day.taiThanDirection),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final h in day.goodHours)
                Chip(
                  label: Text('${h.name} ${h.range}', style: const TextStyle(fontSize: 12)),
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text('Thông tin tham khảo theo tín ngưỡng dân gian.', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}

class _FestivalsCard extends ConsumerWidget {
  final CalendarDay day;
  const _FestivalsCard({required this.day});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = Festivals.onDay(day);
    final holidays = Festivals.publicHolidaysInYear(day.solar.year)
        .where((o) => o.date.compareTo(day.solar) >= 0)
        .take(4)
        .toList();
    return SectionCard(
      title: 'Ngày lễ & kỷ niệm',
      icon: Icons.celebration_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (today.isNotEmpty) ...[
            for (final f in today) _FestivalTile(festival: f.festival),
          ] else
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text('Ngày này không có ngày lễ, ngày kỷ niệm.'),
            ),
          if (holidays.isNotEmpty) ...[
            const Divider(height: 20),
            Text('Ngày nghỉ chính thức sắp tới', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 6),
            for (final o in holidays)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    SizedBox(
                      width: 86,
                      child: Text('${o.date.day}/${o.date.month}/${o.date.year}', style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    Expanded(child: Text(o.festival.name)),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _UpcomingEventsCard extends ConsumerWidget {
  final SolarDate selected;
  const _UpcomingEventsCard({required this.selected});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final upcoming = ref.watch(upcomingOccurrencesProvider);
    final eventsAsync = ref.watch(eventsProvider);
    final hasEvents = eventsAsync.value?.isNotEmpty ?? false;
    return SectionCard(
      title: 'Sự kiện sắp tới',
      icon: Icons.event_note_outlined,
      trailing: IconButton(
        icon: const Icon(Icons.add),
        tooltip: 'Thêm sự kiện',
        onPressed: () => showEventEditor(context, ref, presetSolar: selected),
      ),
      child: !hasEvents
          ? const Text('Chưa có sự kiện. Nhấn + để thêm sinh nhật, ngày giỗ, kỷ niệm.')
          : upcoming.isEmpty
              ? const Text('Không có sự kiện nào trong 60 ngày tới.')
              : Column(
                  children: [
                    for (final o in upcoming.take(6))
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        leading: Icon(_categoryIcon(o.event.category), color: Theme.of(context).colorScheme.primary),
                        title: Text(o.event.title),
                        subtitle: Text(
                          '${weekdayName(o.date.toDateTime().weekday)}, ${o.date.day}/${o.date.month}/${o.date.year}'
                          '${o.fallbackNote != null ? ' · ${o.fallbackNote}' : ''}',
                        ),
                        onTap: () => ref.read(selectedDateProvider.notifier).state = o.date,
                      ),
                  ],
                ),
    );
  }
}

class _WeatherCard extends ConsumerWidget {
  const _WeatherCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider).value ?? const AppSettings();
    final weather = ref.watch(weatherProvider);
    final theme = Theme.of(context);
    if (!settings.weatherEnabled) return const SizedBox.shrink();
    final state = weather.value;
    final snap = state?.snapshot;
    return SectionCard(
      title: 'Thời tiết · ${snap?.locationName ?? settings.weatherLocation.name}',
      icon: Icons.cloud_outlined,
      trailing: IconButton(
        icon: state?.loading == true
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.refresh),
        tooltip: 'Cập nhật thời tiết',
        onPressed: state?.loading == true ? null : () => ref.read(weatherProvider.notifier).refresh(),
      ),
      child: snap == null
          ? Text(state?.error ?? 'Chưa có dữ liệu thời tiết. Nhấn nút làm mới để tải.')
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (snap.error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(snap.error!, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error)),
                  ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('${snap.temperatureC.round()}°', style: theme.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(width: 10),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(snap.condition, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                          Text('Cảm nhận ${snap.apparentTemperatureC.round()}° · Độ ẩm ${snap.humidityPercent}% · Gió ${snap.windSpeedKmh.round()} km/h'),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (snap.daily.isNotEmpty)
                  Wrap(
                    spacing: 10,
                    runSpacing: 6,
                    children: [
                      for (final d in snap.daily)
                        Chip(
                          label: Text('${d.date.day}/${d.date.month}: ${d.tempMinC.round()}–${d.tempMaxC.round()}° ${weatherCodeLabel(d.weatherCode)}'),
                          visualDensity: VisualDensity.compact,
                        ),
                    ],
                  ),
                const SizedBox(height: 6),
                Text(
                  'Cập nhật: ${snap.fetchedAt.hour.toString().padLeft(2, '0')}:${snap.fetchedAt.minute.toString().padLeft(2, '0')} ${snap.fetchedAt.day}/${snap.fetchedAt.month}/${snap.fetchedAt.year}'
                  '${snap.fromCache ? (snap.isStale ? ' · Dữ liệu cũ (ngoại tuyến)' : ' · Dữ liệu lưu tạm') : ''}',
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
                Text('Nguồn: Open-Meteo (miễn phí, không cần tài khoản).', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              ],
            ),
    );
  }
}

class _MonthGridCard extends ConsumerWidget {
  final SolarDate selected;
  const _MonthGridCard({required this.selected});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final grid = CalendarEngine.monthGrid(selected.year, selected.month);
    final occurrences = ref.watch(monthOccurrencesProvider((year: selected.year, month: selected.month)));
    final eventDays = <int>{for (final o in occurrences) o.date.day};
    final today = SolarDate.fromDateTime(DateTime.now());
    const weekdays = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];

    return SectionCard(
      title: 'Lịch tháng ${selected.month}/${selected.year}',
      icon: Icons.calendar_month,
      padding: const EdgeInsets.fromLTRB(10, 16, 10, 12),
      child: Column(
        children: [
          Row(
            children: [
              for (final w in weekdays)
                Expanded(
                  child: Center(
                    child: Text(w, style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700, color: w == 'CN' ? theme.colorScheme.error : theme.colorScheme.onSurfaceVariant)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          for (final week in grid)
            Row(
              children: [
                for (final cell in week)
                  Expanded(
                    child: cell.day == null
                        ? const SizedBox(height: 58)
                        : _DayCell(
                            day: cell.day!,
                            isSelected: cell.day!.solar == selected,
                            isToday: cell.day!.solar == today,
                            hasEvent: eventDays.contains(cell.day!.solar.day),
                          ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _DayCell extends ConsumerWidget {
  final CalendarDay day;
  final bool isSelected;
  final bool isToday;
  final bool hasEvent;
  const _DayCell({required this.day, required this.isSelected, required this.isToday, required this.hasEvent});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final festivals = Festivals.onDay(day);
    final hasFestival = festivals.isNotEmpty;
    final isLeap = day.lunar.isLeapMonth;
    final lunarLabel = day.lunar.day == 1
        ? '${day.lunar.month}${isLeap ? 'N' : ''}'
        : '${day.lunar.day}';
    final highlight = day.lunar.day == 1 || day.lunar.day == 15;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => ref.read(selectedDateProvider.notifier).state = day.solar,
      child: Container(
        height: 58,
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: isSelected ? theme.colorScheme.primary : (isToday ? theme.colorScheme.primary.withValues(alpha: 0.1) : null),
          borderRadius: BorderRadius.circular(12),
          border: isToday && !isSelected ? Border.all(color: theme.colorScheme.primary, width: 1.2) : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '${day.solar.day}',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: isSelected ? theme.colorScheme.onPrimary : (day.weekday == 7 ? theme.colorScheme.error : theme.colorScheme.onSurface),
              ),
            ),
            Text(
              lunarLabel,
              style: theme.textTheme.labelSmall?.copyWith(
                fontSize: 10.5,
                fontWeight: highlight ? FontWeight.w700 : FontWeight.w500,
                color: isSelected
                    ? theme.colorScheme.onPrimary
                    : highlight
                        ? theme.colorScheme.primary
                        : theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 2),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (hasFestival) Container(width: 4, height: 4, decoration: BoxDecoration(color: isSelected ? theme.colorScheme.onPrimary : theme.colorScheme.tertiary, shape: BoxShape.circle)),
                if (hasFestival && hasEvent) const SizedBox(width: 2),
                if (hasEvent) Container(width: 4, height: 4, decoration: BoxDecoration(color: isSelected ? theme.colorScheme.onPrimary : theme.colorScheme.primary, shape: BoxShape.circle)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _WeekView extends ConsumerWidget {
  final SolarDate selected;
  const _WeekView({required this.selected});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final days = CalendarEngine.weekOf(selected);
    final events = ref.watch(eventsProvider).value ?? const <PersonalEvent>[];
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
      itemCount: days.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, i) {
        final day = days[i];
        final festivals = Festivals.onDay(day);
        final occurrences = events.expand((e) => EventRecurrence.occurrencesBetween(e, day.solar, day.solar)).toList();
        final isSelected = day.solar == selected;
        return InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => ref.read(selectedDateProvider.notifier).state = day.solar,
          child: Card(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(
                color: isSelected ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.6),
                width: isSelected ? 1.6 : 1,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 54,
                    child: Column(
                      children: [
                        Text(weekdayName(day.weekday), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                        Text('${day.solar.day}', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                        Text('${day.solar.month}/${day.solar.year}', style: const TextStyle(fontSize: 11)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Âm: ${lunarDateText(day.lunar)} · ${day.dayCanChi} · ${day.yearCanChi}', style: const TextStyle(fontWeight: FontWeight.w600)),
                        Text('Tiết khí: ${day.solarTerm.name} · Trực: ${day.truc.name}', style: Theme.of(context).textTheme.bodySmall),
                        for (final f in festivals) Text('• ${f.festival.name}', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.primary)),
                        for (final o in occurrences) Text('• ${o.event.title}', style: Theme.of(context).textTheme.bodySmall),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _YearView extends ConsumerWidget {
  final int year;
  const _YearView({required this.year});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = SolarDate.fromDateTime(DateTime.now());
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 220,
        mainAxisExtent: 190,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
      ),
      itemCount: 12,
      itemBuilder: (context, index) {
        final month = index + 1;
        final grid = CalendarEngine.monthGrid(year, month);
        return Card(
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () {
              ref.read(selectedDateProvider.notifier).state = SolarDate(year, month, 1);
              ref.read(calendarViewModeProvider.notifier).state = CalendarViewMode.month;
            },
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Tháng $month', style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Expanded(
                    child: Column(
                      children: [
                        for (final week in grid)
                          Expanded(
                            child: Row(
                              children: [
                                for (final cell in week)
                                  Expanded(
                                    child: cell.day == null
                                        ? const SizedBox.shrink()
                                        : GestureDetector(
                                            onTap: () {
                                              ref.read(selectedDateProvider.notifier).state = cell.day!.solar;
                                              ref.read(calendarViewModeProvider.notifier).state = CalendarViewMode.month;
                                            },
                                            child: Container(
                                              alignment: Alignment.center,
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                color: cell.day!.solar == today
                                                    ? Theme.of(context).colorScheme.primary
                                                    : cell.day!.lunar.month == 1 && cell.day!.lunar.day == 1
                                                        ? Theme.of(context).colorScheme.tertiary.withValues(alpha: 0.45)
                                                        : null,
                                              ),
                                              child: Text(
                                                '${cell.day!.solar.day}',
                                                style: TextStyle(
                                                  fontSize: 9.5,
                                                  fontWeight: (cell.day!.lunar.day == 1 || cell.day!.solar == today) ? FontWeight.w800 : FontWeight.w400,
                                                  color: cell.day!.solar == today ? Theme.of(context).colorScheme.onPrimary : null,
                                                ),
                                              ),
                                            ),
                                          ),
                                  ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
