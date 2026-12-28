import 'package:flutter_test/flutter_test.dart';
import 'package:lionia_mobile/models/models.dart';
import 'package:lionia_mobile/services/supabase_sync_service.dart';
import 'package:lionia_mobile/state/lionia_state.dart';

void main() {
  test('Mandatory subtasks block parent completion until all subtasks are done', () {
    final state = LioniaState();
    final task = state.createTask(
      title: 'Estudar Flutter',
      points: 30,
      initialSubtasks: [
        (title: 'Ler docs', deadlineAt: ''),
        (title: 'Escrever testes', deadlineAt: ''),
      ],
    );

    expect(state.hasIncompleteSubtasks(task.id), isTrue);
    expect(() => state.setTaskCompleted(task.id, true), throwsStateError);

    final subs = state.subtasksForTask(task.id);
    state.setSubtaskCompleted(subs[0].id, true);
    expect(() => state.setTaskCompleted(task.id, true), throwsStateError);

    state.setSubtaskCompleted(subs[1].id, true);
    expect(state.hasIncompleteSubtasks(task.id), isFalse);

    final balance = state.setTaskCompleted(task.id, true);
    expect(balance, 30);
    expect(state.tasks.first.streakCount, 1);
  });

  test('Streaks increment on consecutive completions and reset on expiration', () {
    final state = LioniaState();
    final task = state.createTask(
      title: 'Treinar',
      frequency: 'daily',
      points: 20,
      isRecurring: true,
      deadlineAt: '2026-12-01T20:00',
      expirePenaltyEnabled: true,
      expirePenaltyPoints: 5,
    );

    state.setTaskCompleted(task.id, true, nowOverride: DateTime(2026, 12, 1, 18, 0));
    expect(state.tasks.first.streakCount, 1);
    expect(state.tasks.first.deadlineAt, '2026-12-02T20:00');

    state.setTaskCompleted(task.id, true, nowOverride: DateTime(2026, 12, 2, 18, 0));
    expect(state.tasks.first.streakCount, 2);
    expect(state.pointsBalance, 40);

    // Miss Dec 3 deadline -> expires and resets streak to 0
    final applied = state.processExpirations(nowOverride: DateTime(2026, 12, 4, 10, 0));
    expect(applied, 1);
    expect(state.tasks.first.streakCount, 0);
    expect(state.pointsBalance, 35);
  });

  test('Weekly weekdays and Schedule filtering', () {
    final state = LioniaState();
    state.createTask(
      title: 'Academia',
      frequency: 'weekly',
      weekdays: [1, 3, 5], // Mon, Wed, Fri
      isRecurring: true,
      points: 15,
      deadlineAt: '2026-12-28T19:00', // Monday
    );

    final mondayEntries = state.scheduleForDate(DateTime(2026, 12, 28));
    final tuesdayEntries = state.scheduleForDate(DateTime(2026, 12, 29));
    final wednesdayEntries = state.scheduleForDate(DateTime(2026, 12, 30));

    expect(mondayEntries.length, 1);
    expect(tuesdayEntries.length, 0);
    expect(wednesdayEntries.length, 1);
  });

  test('Focus session awards points and Store redemption deducts points & stock', () {
    final state = LioniaState();
    state.completeFocusSession(durationMinutes: 25, pointsAwarded: 15);
    expect(state.pointsBalance, 15);

    final item = state.createStoreItem(
      name: 'Café especial',
      costPoints: 10,
      maxQuantity: 1,
    );
    state.redeemStoreItem(item.id);
    expect(state.pointsBalance, 5);
    expect(state.storeItems.first.remainingQuantity, 0);
    expect(() => state.redeemStoreItem(item.id), throwsStateError);
  });

  test('TaskItem and AppSettings JSON serialization roundtrip', () {
    const cfg = AppSettings(
      language: 'en_US',
      theme: 'light',
      focusMinutes: 40,
      focusPoints: 12,
    );
    final cfg2 = AppSettings.fromJson(cfg.toJson());
    expect(cfg2.language, 'en_US');
    expect(cfg2.theme, 'light');
    expect(cfg2.focusMinutes, 40);
    expect(cfg2.focusPoints, 12);

    const task = TaskItem(
      id: 't1',
      title: 'Read',
      frequency: 'weekly',
      weekdays: [2, 4],
      category: 'Study',
    );
    final task2 = TaskItem.fromJson(task.toJson());
    expect(task2.id, 't1');
    expect(task2.weekdays, [2, 4]);
    expect(task2.category, 'Study');
  });

  test('Auto-sync lifecycle helpers are safe when logged out', () async {
    final state = LioniaState();
    expect(await state.syncOnResume(), isFalse);
    await state.syncOnPause();
    await state.logout();
    expect(state.isLoggedIn, isFalse);
  });

  test('Completed and expired non-recurring tasks are excluded from activeTasks', () {
    final state = LioniaState();
    final active = state.createTask(title: 'Still active', points: 10);
    final completed = state.createTask(title: 'Done today', points: 15);
    final expired = state.createTask(
      title: 'Overdue one-off',
      points: 20,
      isRecurring: false,
      deadlineAt: '2020-01-01T10:00',
    );

    state.setTaskCompleted(completed.id, true);
    state.processExpirations();

    expect(state.activeTasks.map((t) => t.id).toList(), [active.id]);
    expect(state.tasks.length, 3);
    expect(state.completions.length, 1);
    expect(state.expirations.length, 1);
  });

  test('AppSettings roundtrips pointsBalance and deductPoints updates balance', () {
    const cfg = AppSettings(
      language: 'pt_BR',
      theme: 'dark',
      pointsBalance: 123,
    );
    final restored = AppSettings.fromJson(cfg.toJson());
    expect(restored.pointsBalance, 123);

    final state = LioniaState();
    state.completeFocusSession(durationMinutes: 25, pointsAwarded: 50);
    expect(state.pointsBalance, 50);
    state.deductPoints(20);
    expect(state.pointsBalance, 30);
    state.deductPoints(100);
    expect(state.pointsBalance, 0);
  });

  test('StoreItem preserves nextResetAt and cloud merge updates newer task streak/rollover', () {
    const item = StoreItem(
      id: 's1',
      name: 'Game Night',
      costPoints: 50,
      maxQuantity: 1,
      remainingQuantity: 0,
      resetIntervalValue: 7,
      resetIntervalUnit: 'days',
      lastResetAt: '2026-12-21T10:00:00',
      nextResetAt: '2026-12-28T10:00:00',
    );
    final restored = StoreItem.fromJson(item.toJson());
    expect(restored.nextResetAt, '2026-12-28T10:00:00');

    final state = LioniaState();
    final local = state.createTask(
      title: 'Meditar',
      frequency: 'daily',
      isRecurring: true,
      points: 10,
      deadlineAt: '2026-12-27T08:00',
    );
    final remoteNewer = local.copyWith(
      id: 'remote-99',
      streakCount: 5,
      lastCompletedAt: '2026-12-28T08:15:00',
      deadlineAt: '2026-12-29T08:00',
      scheduledDate: '2026-12-29',
      latePenaltyPending: false,
    );
    state.mergeCloudBundleForTest(CloudPullBundle(tasks: [remoteNewer]));

    expect(state.tasks.length, 1);
    expect(state.tasks.first.streakCount, 5);
    expect(state.tasks.first.lastCompletedAt, '2026-12-28T08:15:00');
    expect(state.tasks.first.deadlineAt, '2026-12-29T08:00');
    expect(state.tasks.first.scheduledDate, '2026-12-29');
  });
}
