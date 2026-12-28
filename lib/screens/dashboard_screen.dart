import 'package:flutter/material.dart';
import 'package:lionia_mobile/state/lionia_state.dart';
import 'package:lionia_mobile/theme/lionia_theme.dart';

class DashboardScreen extends StatelessWidget {
  final LioniaState state;
  const DashboardScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final s = state.strings;
    final p = LioniaPalette.of(state.settings.theme);
    final stats = state.computeDashboardStats();

    String freqLabel(String f) {
      switch (f) {
        case 'weekly':
          return s.tr('freq_weekly');
        case 'monthly':
          return s.tr('freq_monthly');
        case 'annual':
          return s.tr('freq_annual');
        default:
          return s.tr('freq_daily');
      }
    }

    final kpis = [
      (s.tr('kpi_active'), '${stats.totalActiveTasks}', p.blue, Icons.assignment_outlined),
      (s.tr('kpi_completed'), '${stats.completedCount}', p.success, Icons.check_circle_outline),
      (s.tr('kpi_expired'), '${stats.expiredCount}', p.danger, Icons.timer_off_outlined),
      (s.tr('kpi_rate'), '${stats.completionRate.toStringAsFixed(0)}%', p.gold, Icons.trending_up),
      (s.tr('kpi_balance'), '${stats.pointsBalance} pts', p.gold, Icons.account_balance_wallet_outlined),
      (s.tr('kpi_earned'), '+${stats.pointsEarned} pts', p.success, Icons.add_circle_outline),
      (s.tr('kpi_penalized'), '-${stats.pointsPenalized} pts', p.danger, Icons.remove_circle_outline),
      (s.tr('kpi_spent'), '${stats.pointsSpent} pts', p.blue, Icons.shopping_bag_outlined),
    ];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          s.tr('dash_header'),
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 14),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.75,
          ),
          itemCount: kpis.length,
          itemBuilder: (_, i) {
            final (label, value, color, icon) = kpis[i];
            return Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(icon, size: 16, color: color),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            label,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, color: p.textSecondary),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      value,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: color,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            leading: Icon(Icons.timer, color: p.gold),
            title: Text(
              s.tr('kpi_focus', {'mins': '${stats.focusMinutesTotal}'}),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            trailing: Text(
              s.tr('kpi_sessions', {'n': '${stats.focusSessionsCount}'}),
              style: TextStyle(color: p.textSecondary, fontWeight: FontWeight.w600),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.tr('by_frequency'),
                  style: TextStyle(fontWeight: FontWeight.w700, color: p.gold, fontSize: 15),
                ),
                const SizedBox(height: 10),
                ...stats.byFrequency.entries.map((e) {
                  final total = stats.totalActiveTasks == 0 ? 1 : stats.totalActiveTasks;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(freqLabel(e.key)),
                            Text('${e.value}', style: const TextStyle(fontWeight: FontWeight.w700)),
                          ],
                        ),
                        const SizedBox(height: 4),
                        LinearProgressIndicator(
                          value: e.value / total,
                          color: p.blue,
                          backgroundColor: p.border,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.tr('by_category'),
                  style: TextStyle(fontWeight: FontWeight.w700, color: p.gold, fontSize: 15),
                ),
                const SizedBox(height: 10),
                if (stats.byCategory.isEmpty)
                  Text(s.tr('no_tasks'), style: TextStyle(color: p.textSecondary))
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: stats.byCategory.entries
                        .map((e) => Chip(label: Text('${e.key}: ${e.value}')))
                        .toList(),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
