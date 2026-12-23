import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/calendar/calendar_engine.dart';
import '../../core/calendar/lunar_core.dart';
import '../../core/calendar/solar_terms.dart';
import '../../core/calendar/vietnamese_calendar_rules.dart';
import '../../core/models/event_models.dart';
import '../../shared/widgets.dart';

/// Tiện ích: đổi âm dương, tuổi & ngày sinh âm lịch, Can Chi, tiết khí,
/// ngày tốt/xấu, giờ hoàng đạo.
class UtilitiesPage extends ConsumerStatefulWidget {
  const UtilitiesPage({super.key});

  @override
  ConsumerState<UtilitiesPage> createState() => _UtilitiesPageState();
}

class _UtilitiesPageState extends ConsumerState<UtilitiesPage> {
  SolarDate _date = SolarDate.fromDateTime(DateTime.now());
  int _hour = 12;

  void _setDate(SolarDate d) => setState(() => _date = d);

  @override
  Widget build(BuildContext context) {
    final day = CalendarEngine.fromSolarDate(_date);
    final lunar = day.lunar;
    final now = DateTime.now();
    final birthYearLunar = lunar.year;
    final ageMu = now.year - birthYearLunar + 1;
    final birthdayThisYear = EventRecurrence.resolveInYear(
      PersonalEvent(
        id: 'age_lookup',
        title: 'Sinh nhật',
        system: CalendarSystem.lunar,
        year: lunar.year,
        month: lunar.month,
        day: lunar.day,
        isLeapMonth: lunar.isLeapMonth,
        repeatAnnually: true,
        createdAt: now,
        updatedAt: now,
      ),
      now.year,
    );
    final terms = CalendarEngine.termsOfYear(_date.year);

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
          child: Row(
            children: [
              Expanded(
                child: Text('Tiện ích', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
              ),
            ],
          ),
        ),
        SectionCard(
          title: 'Ngày đang tra cứu',
          icon: Icons.today,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Dương lịch: ${weekdayName(day.weekday)}, ${_date.day}/${_date.month}/${_date.year}',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              Text('Âm lịch: ${lunarDateText(lunar)} · Năm ${day.yearCanChi}', style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () async {
                      final picked = await pickSolarDate(context, initial: _date);
                      if (picked != null) _setDate(picked);
                    },
                    icon: const Icon(Icons.edit_calendar, size: 18),
                    label: const Text('Chọn ngày dương'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final picked = await pickLunarDate(context, initial: lunar);
                      if (picked != null) {
                        try {
                          _setDate(LunarCalendar.toSolar(
                            year: picked.year,
                            month: picked.month,
                            day: picked.day,
                            isLeapMonth: picked.isLeapMonth,
                          ));
                        } on ArgumentError catch (e) {
                          if (context.mounted) showSnack(context, e.message.toString());
                        }
                      }
                    },
                    icon: const Icon(Icons.nightlight_round, size: 18),
                    label: const Text('Chọn ngày âm'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _setDate(SolarDate.fromDateTime(DateTime.now())),
                    icon: const Icon(Icons.today, size: 18),
                    label: const Text('Hôm nay'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: 'Đổi âm dương',
          icon: Icons.swap_horiz,
          child: Column(
            children: [
              InfoLine('Dương → Âm', '${_date.iso}  →  ${lunarDateText(lunar)}${lunar.isLeapMonth ? ' (tháng nhuận)' : ''}'),
              InfoLine('Âm → Dương', '${lunarDateText(lunar)}  →  ${_date.iso}'),
              InfoLine('Tháng nhuận năm ${_date.year}', () {
                final leap = LunarCalendar.leapMonthInYear(_date.year);
                return leap == 0 ? 'Không có tháng nhuận' : 'Tháng $leap nhuận';
              }()),
              InfoLine('Tháng âm ${lunar.month}${lunar.isLeapMonth ? ' nhuận' : ''}',
                  '${LunarCalendar.monthRange(year: lunar.year, month: lunar.month, isLeapMonth: lunar.isLeapMonth).first.iso} → ${LunarCalendar.monthRange(year: lunar.year, month: lunar.month, isLeapMonth: lunar.isLeapMonth).last.iso}'
                  ' (${LunarCalendar.daysInMonth(year: lunar.year, month: lunar.month, isLeapMonth: lunar.isLeapMonth)} ngày)'),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: 'Tuổi & ngày sinh âm lịch',
          icon: Icons.cake_outlined,
          child: Column(
            children: [
              InfoLine('Ngày sinh âm lịch', lunarDateText(lunar)),
              InfoLine('Năm sinh âm lịch', '${lunar.year} (${day.yearCanChi})'),
              InfoLine('Can Chi năm sinh', VietnameseCalendarRules.yearCanChi(lunar.year)),
              InfoLine('Tuổi âm (tuổi mụ)', '$ageMu tuổi'),
              InfoLine('Sinh nhật âm lịch năm ${now.year}', '${birthdayThisYear.date.day}/${birthdayThisYear.date.month}/${birthdayThisYear.date.year}'
                  '${birthdayThisYear.fallbackNote != null ? ' · ${birthdayThisYear.fallbackNote}' : ''}'),
              const InfoLine('Ghi chú', 'Tuổi mụ = năm hiện tại − năm sinh âm lịch + 1'),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: 'Tra cứu Can Chi',
          icon: Icons.auto_awesome_outlined,
          child: Column(
            children: [
              InfoLine('Năm', day.yearCanChi),
              InfoLine('Tháng', day.monthCanChi),
              InfoLine('Ngày', day.dayCanChi),
              Row(
                children: [
                  const Expanded(child: Text('Giờ')),
                  DropdownButton<int>(
                    value: _hour,
                    items: [
                      for (var h = 0; h < 24; h++)
                        DropdownMenuItem(value: h, child: Text('${h.toString().padLeft(2, '0')}:00 (${VietnameseCalendarRules.chiNames[VietnameseCalendarRules.hourChiIndex(h)]})')),
                    ],
                    onChanged: (v) => setState(() => _hour = v ?? _hour),
                  ),
                ],
              ),
              InfoLine('Giờ Can Chi', VietnameseCalendarRules.hourCanChi(day.jdn, _hour)),
              InfoLine('Nạp âm ngày', VietnameseCalendarRules.napAm((day.jdn - 11) % 60)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: 'Ngày tốt xấu & giờ hoàng đạo',
          icon: Icons.wb_sunny_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InfoLine('Đánh giá', qualityLabel(day.quality)),
              InfoLine('Trực', '${day.truc.name} — ${day.truc.note}'),
              InfoLine('Hỷ thần', day.hyThanDirection),
              InfoLine('Tài thần', day.taiThanDirection),
              InfoLine('Hoàng đạo', day.isHoangDaoDay ? 'Ngày Hoàng đạo' : 'Ngày Hắc đạo'),
              InfoLine('Kiêng kỵ', [
                if (day.isTamNuong) 'Tam nương',
                if (day.isNguyetKy) 'Nguyệt kỵ',
              ].isEmpty ? 'Không có' : [if (day.isTamNuong) 'Tam nương', if (day.isNguyetKy) 'Nguyệt kỵ'].join(', ')),
              const SizedBox(height: 8),
              const Text('Giờ hoàng đạo:', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final h in day.goodHours)
                    Chip(
                      label: Text('${h.name} ${h.range} · ${h.star}', style: const TextStyle(fontSize: 12)),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text('Thông tin tham khảo theo tín ngưỡng dân gian.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: 'Tiết khí năm ${_date.year}',
          icon: Icons.air,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Column(
            children: [
              for (final SolarTerm t in terms)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  leading: Icon(
                    t.index == day.solarTerm.index && t.solarDate.year == day.solarTerm.solarDate.year
                        ? Icons.radio_button_checked
                        : Icons.circle_outlined,
                    size: 18,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  title: Text('${t.name} — ${t.meaning}', style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text('${t.solarDate.day.toString().padLeft(2, '0')}/${t.solarDate.month.toString().padLeft(2, '0')}/${t.solarDate.year}'
                      ' lúc ${t.localTime.hour.toString().padLeft(2, '0')}:${t.localTime.minute.toString().padLeft(2, '0')} (giờ Việt Nam)'),
                  trailing: t.index == day.solarTerm.index && t.solarDate.year == day.solarTerm.solarDate.year
                      ? const Chip(label: Text('Đang là'), visualDensity: VisualDensity.compact)
                      : null,
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Múi giờ tính lịch: UTC+8 trước năm 1968, UTC+7 từ năm 1968. Phạm vi tra cứu: 01/01/1800 – 31/12/2199.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }
}
