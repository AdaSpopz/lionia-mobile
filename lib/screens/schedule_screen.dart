import 'package:flutter/material.dart';
import 'package:lionia_mobile/l10n/app_strings.dart';
import 'package:lionia_mobile/state/lionia_state.dart';
import 'package:lionia_mobile/theme/lionia_theme.dart';

class ScheduleScreen extends StatefulWidget {
  final LioniaState state;
  const ScheduleScreen({super.key, required this.state});

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  late DateTime _focusedMonth;
  late DateTime _selectedDate;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _focusedMonth = DateTime(now.year, now.month, 1);
    _selectedDate = DateTime(now.year, now.month, now.day);
  }

  void _changeMonth(int delta) {
    setState(() {
      _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month + delta, 1);
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state.strings;
    final p = LioniaPalette.of(widget.state.settings.theme);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final firstWeekday = _focusedMonth.weekday; // 1=Mon .. 7=Sun
    final daysInMonth = DateTime(_focusedMonth.year, _focusedMonth.month + 1, 0).day;
    final leadingBlanks = firstWeekday - 1;
    final totalCells = ((leadingBlanks + daysInMonth + 6) ~/ 7) * 7;

    final entries = widget.state.scheduleForDate(_selectedDate);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              s.tr('schedule_header'),
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
            ),
            Row(
              children: [
                IconButton(
                  onPressed: () => _changeMonth(-1),
                  icon: const Icon(Icons.chevron_left),
                ),
                Text(
                  '${s.monthNames[_focusedMonth.month - 1]} ${_focusedMonth.year}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                IconButton(
                  onPressed: () => _changeMonth(1),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Row(
                  children: s.weekdayShortLabels
                      .map((w) => Expanded(
                            child: Center(
                              child: Text(
                                w,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: p.textSecondary,
                                ),
                              ),
                            ),
                          ))
                      .toList(),
                ),
                const SizedBox(height: 8),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 7,
                    mainAxisSpacing: 4,
                    crossAxisSpacing: 4,
                    childAspectRatio: 1.15,
                  ),
                  itemCount: totalCells,
                  itemBuilder: (_, idx) {
                    final dayNum = idx - leadingBlanks + 1;
                    if (dayNum < 1 || dayNum > daysInMonth) {
                      return const SizedBox.shrink();
                    }
                    final cellDate = DateTime(_focusedMonth.year, _focusedMonth.month, dayNum);
                    final isToday = cellDate == today;
                    final isSelected = cellDate == _selectedDate;

                    return InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => setState(() => _selectedDate = cellDate),
                      child: Container(
                        decoration: BoxDecoration(
                          color: isSelected
                              ? p.gold
                              : (isToday ? p.blue.withValues(alpha: 0.2) : null),
                          borderRadius: BorderRadius.circular(8),
                          border: isToday && !isSelected
                              ? Border.all(color: p.blue, width: 1.5)
                              : null,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '$dayNum',
                          style: TextStyle(
                            fontWeight: (isSelected || isToday) ? FontWeight.w800 : FontWeight.w500,
                            color: isSelected
                                ? p.goldText
                                : (isToday ? p.blue : p.textPrimary),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          AppStrings.formatDate(LioniaState.isoDateStr(_selectedDate)),
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: p.gold),
        ),
        const SizedBox(height: 10),
        if (entries.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Center(
                child: Text(s.tr('no_tasks_day'), style: TextStyle(color: p.textSecondary)),
              ),
            ),
          )
        else
          ...entries.map((entry) {
            final t = entry.task;
            String badgeText;
            Color badgeColor;
            switch (entry.status) {
              case ScheduleTaskStatus.completed:
                badgeText = '${s.tr('status_completed')} (+${entry.pointsAwarded} pts)';
                badgeColor = p.success;
                break;
              case ScheduleTaskStatus.expired:
                badgeText = entry.pointsDeducted > 0
                    ? '${s.tr('status_expired')} (-${entry.pointsDeducted} pts)'
                    : s.tr('status_expired');
                badgeColor = p.danger;
                break;
              case ScheduleTaskStatus.missed:
                badgeText = s.tr('status_missed');
                badgeColor = p.textSecondary;
                break;
              case ScheduleTaskStatus.pending:
                badgeText = '+${t.points} pts';
                badgeColor = p.gold;
                break;
            }
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                child: ListTile(
                  leading: Text(t.icon, style: const TextStyle(fontSize: 22)),
                  title: Text(t.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: t.deadlineAt.isNotEmpty
                      ? Text(AppStrings.formatDateTime(t.deadlineAt), style: TextStyle(fontSize: 12, color: p.textSecondary))
                      : null,
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: badgeColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      badgeText,
                      style: TextStyle(color: badgeColor, fontWeight: FontWeight.w700, fontSize: 12),
                    ),
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }
}
