import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:study_app/database/database.dart';
import 'package:study_app/providers.dart';
import 'package:study_app/utils/time_utils.dart';

final weeklyHoursProvider = FutureProvider<WeeklyHoursData>((ref) async {
  final sessions = await ref
      .watch(dashboardRepositoryProvider)
      .getAllSessions();
  return WeeklyHoursData.fromSessions(sessions);
});

/// Total study time per weekday, with Monday at index 0.
class WeeklyHoursData {
  WeeklyHoursData._({
    required this.minutesByDay,
    required this.sessionCountsByDay,
  });

  factory WeeklyHoursData.fromSessions(List<StudySession> sessions) {
    final minutes = List<double>.filled(7, 0.0);
    final counts = List<int>.filled(7, 0);
    for (final session in sessions) {
      final day = session.dayOfWeek % 7;
      minutes[day] += session.durationMinutes;
      counts[day]++;
    }
    return WeeklyHoursData._(minutesByDay: minutes, sessionCountsByDay: counts);
  }

  final List<double> minutesByDay;
  final List<int> sessionCountsByDay;

  double get totalMinutes =>
      minutesByDay.fold(0.0, (sum, minutes) => sum + minutes);

  bool get hasSessions => sessionCountsByDay.any((count) => count > 0);
}

class WeeklyHoursScreen extends ConsumerWidget {
  const WeeklyHoursScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dataAsync = ref.watch(weeklyHoursProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Hours per Day')),
      body: dataAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (data) => _WeeklyHoursBody(data: data),
      ),
    );
  }
}

class _WeeklyHoursBody extends StatelessWidget {
  const _WeeklyHoursBody({required this.data});

  final WeeklyHoursData data;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(
          'All study sessions grouped by weekday',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 16),
        if (!data.hasSessions)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'No sessions yet. Complete a study session to start building '
                'your weekly overview.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          )
        else ...[
          _HoursChart(data: data),
          const SizedBox(height: 16),
          _DayBreakdown(data: data),
        ],
      ],
    );
  }
}

class _HoursChart extends StatelessWidget {
  const _HoursChart({required this.data});

  final WeeklyHoursData data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final maxMinutes = data.minutesByDay.fold<double>(
      0.0,
      (max, minutes) => minutes > max ? minutes : max,
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Hours studied', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              'Total: ${formatMinutes(data.totalMinutes)}',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 24),
            SizedBox(
              height: 180,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: List.generate(7, (index) {
                  final minutes = data.minutesByDay[index];
                  final hours = minutes / 60.0;
                  final barHeight = maxMinutes > 0
                      ? (minutes / maxMinutes) * 120.0
                      : 0.0;
                  return Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          hours == 0 ? '0h' : '${hours.toStringAsFixed(1)}h',
                          style: theme.textTheme.labelSmall,
                        ),
                        const SizedBox(height: 6),
                        Container(
                          width: double.infinity,
                          height: barHeight > 0
                              ? barHeight.clamp(6.0, 120.0).toDouble()
                              : 4.0,
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primary,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(6),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: List.generate(
                7,
                (index) => Expanded(
                  child: Text(
                    dayLabel(index),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelSmall,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DayBreakdown extends StatelessWidget {
  const _DayBreakdown({required this.data});

  final WeeklyHoursData data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Column(
        children: List.generate(7, (index) {
          final count = data.sessionCountsByDay[index];
          return ListTile(
            title: Text(dayLabel(index)),
            subtitle: Text('$count ${count == 1 ? 'session' : 'sessions'}'),
            trailing: Text(
              formatMinutes(data.minutesByDay[index]),
              style: theme.textTheme.titleSmall,
            ),
          );
        }),
      ),
    );
  }
}
