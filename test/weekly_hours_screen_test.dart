import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:study_app/database/database.dart';
import 'package:study_app/main.dart';
import 'package:study_app/providers.dart';
import 'package:study_app/repositories/dashboard_repository.dart';
import 'package:study_app/repositories/session_repository.dart';
import 'package:study_app/screens/dashboard/weekly_hours_screen.dart';
import 'package:study_app/utils/time_utils.dart';

class _FakeDashboardRepository implements DashboardRepository {
  _FakeDashboardRepository(this.sessions);

  final List<StudySession> sessions;

  @override
  Future<List<StudySessionWithFeedback>> getSessionsWithFeedback() async =>
      const [];

  @override
  Future<int> getTotalAttempts() async => 0;

  @override
  Future<double> getTotalMinutes() async =>
      sessions.fold<double>(0.0, (sum, s) => sum + s.durationMinutes);

  @override
  Future<List<StudySession>> getAllSessions() async => sessions;
}

class _FakeSessionRepository implements SessionRepository {
  @override
  Future<StudySession?> getSession(String id) async => null;

  @override
  Future<List<BlockAttempt>> getAttempts(String sessionId) async => const [];

  @override
  Future<List<StudySession>> getAllSessions() async => const [];

  @override
  Stream<List<StudySession>> watchAllSessions() => Stream.value(const []);

  @override
  Future<StudySession> createSession({
    String? id,
    required DateTime startTime,
    required int durationMinutes,
  }) async => throw UnimplementedError();

  @override
  Future<void> endSession(
    String sessionId, {
    required bool endedEarly,
    required int? attemptsCount,
    DateTime? endedAt,
  }) async {}

  @override
  Future<void> incrementAttempts(String sessionId) async {}

  @override
  Future<void> recordAttempt({
    required String sessionId,
    required String blockedPackage,
  }) async {}
}

StudySession _session(int dayOfWeek, int durationMinutes) {
  final start = DateTime(2026, 1, 5 + dayOfWeek, 9);
  return StudySession(
    id: 'session-$dayOfWeek-${start.millisecondsSinceEpoch}',
    startTime: start.millisecondsSinceEpoch,
    endTime: start
        .add(Duration(minutes: durationMinutes))
        .millisecondsSinceEpoch,
    durationMinutes: durationMinutes.toDouble(),
    endedEarly: false,
    dayOfWeek: dayOfWeek,
    hourOfDay: start.hour,
    timeBlock: 'morning',
    attemptsCount: 0,
    createdAt: start.millisecondsSinceEpoch,
  );
}

void main() {
  final sessions = [_session(0, 90), _session(0, 30), _session(2, 45)];

  test('sessions are summed per weekday', () {
    final data = WeeklyHoursData.fromSessions(sessions);

    expect(data.minutesByDay[0], 120.0);
    expect(data.minutesByDay[2], 45.0);
    expect(data.minutesByDay[6], 0.0);
    expect(data.sessionCountsByDay[0], 2);
    expect(data.totalMinutes, 165.0);
    expect(data.hasSessions, isTrue);
    expect(WeeklyHoursData.fromSessions([]).hasSessions, isFalse);
  });

  testWidgets('the screen shows hours for all seven days', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dashboardRepositoryProvider.overrideWithValue(
            _FakeDashboardRepository(sessions),
          ),
        ],
        child: const MaterialApp(home: WeeklyHoursScreen()),
      ),
    );
    await tester.pumpAndSettle();

    for (final label in dayLabels) {
      expect(find.text(label), findsNWidgets(2));
    }
    expect(find.text('2.0h'), findsOneWidget);
    expect(find.text('2h'), findsOneWidget);
    expect(find.text('45m'), findsOneWidget);
    expect(find.text('Total: 2h 45m'), findsOneWidget);
  });

  testWidgets('the home screen button opens the weekly hours screen', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'onboarding_complete': true});

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('focusflow/blocker'), (
          call,
        ) async {
          switch (call.method) {
            case 'isUsageAccessGranted':
            case 'canDrawOverlays':
            case 'isIgnoringBatteryOptimizations':
              return true;
            case 'getActiveSession':
              return null;
            case 'consumePendingAttempts':
              return <String>[];
            default:
              return null;
          }
        });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dashboardRepositoryProvider.overrideWithValue(
            _FakeDashboardRepository(sessions),
          ),
          sessionRepositoryProvider.overrideWithValue(_FakeSessionRepository()),
        ],
        child: const FocusFlowApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('View Hours per Day'));
    await tester.pumpAndSettle();

    expect(find.text('Hours per Day'), findsOneWidget);
    expect(find.text('Total: 2h 45m'), findsOneWidget);
  });
}
