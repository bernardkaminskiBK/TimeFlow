import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:timeflow/features/activities/data/repositories/in_memory_activity_repository.dart';
import 'package:timeflow/features/activities/domain/models/activity.dart';
import 'package:timeflow/features/activities/domain/repositories/activity_repository.dart';
import 'package:timeflow/features/activities/domain/repositories/activity_selection_repository.dart';
import 'package:timeflow/features/activities/presentation/cubit/activity_cubit.dart';
import 'package:timeflow/features/activities/presentation/cubit/activity_state.dart';

void main() {
  group('Activity deletion', () {
    test('deletes an active activity', () async {
      final cubit = await _readyCubit(InMemoryActivityRepository());
      addTearDown(cubit.close);

      final result = await cubit.deleteActivity('activity-programming');

      expect(result, ActivityDeletionResult.deleted);
      expect(
        cubit.state.activities.any(
          (activity) => activity.id == 'activity-programming',
        ),
        isFalse,
      );
      expect(cubit.state.activeActivities, hasLength(3));
      expect(cubit.state.selectedActivity?.id, 'activity-english');
    });

    test('deletes an archived activity', () async {
      final cubit = await _readyCubit(InMemoryActivityRepository());
      addTearDown(cubit.close);
      final reading = cubit.state.activities.firstWhere(
        (activity) => activity.id == 'activity-reading',
      );
      await cubit.archiveActivity(reading);

      final result = await cubit.deleteActivity(reading.id);

      expect(result, ActivityDeletionResult.deleted);
      expect(cubit.state.archivedActivities, isEmpty);
      expect(
        cubit.state.activities.any((activity) => activity.id == reading.id),
        isFalse,
      );
    });

    test('archiving and restoring still preserve an activity', () async {
      final cubit = await _readyCubit(InMemoryActivityRepository());
      addTearDown(cubit.close);
      final workout = cubit.state.activities.firstWhere(
        (activity) => activity.id == 'activity-workout',
      );

      await cubit.archiveActivity(workout);
      expect(cubit.state.archivedActivities.single.id, workout.id);

      await cubit.restoreActivity(cubit.state.archivedActivities.single);
      expect(
        cubit.state.activeActivities.any(
          (activity) => activity.id == workout.id,
        ),
        isTrue,
      );
      expect(cubit.state.archivedActivities, isEmpty);
    });

    test('returns notFound for a missing activity', () async {
      final cubit = await _readyCubit(InMemoryActivityRepository());
      addTearDown(cubit.close);

      final result = await cubit.deleteActivity('missing-activity');

      expect(result, ActivityDeletionResult.notFound);
      expect(cubit.state.activities, hasLength(4));
    });

    test('keeps referenced activities', () async {
      final repository = _ControlledDeletionRepository(
        result: ActivityDeletionResult.referenced,
      );
      final cubit = await _readyCubit(repository);
      addTearDown(cubit.close);

      final result = await cubit.deleteActivity('activity-test');

      expect(result, ActivityDeletionResult.referenced);
      expect(cubit.state.activities, hasLength(1));
    });

    test('coalesces duplicate delete operations', () async {
      final repository = _ControlledDeletionRepository();
      final cubit = await _readyCubit(repository);
      addTearDown(cubit.close);

      final first = cubit.deleteActivity('activity-test');
      final second = cubit.deleteActivity('activity-test');

      expect(identical(first, second), isTrue);
      expect(repository.deleteCalls, 1);

      repository.completeDeletion(ActivityDeletionResult.deleted);
      expect(await first, ActivityDeletionResult.deleted);
      expect(await second, ActivityDeletionResult.deleted);
      expect(cubit.state.activities, isEmpty);
    });
  });

  group('Current activity selection', () {
    test('restores the last selected activity', () async {
      final selectionRepository = _MemoryActivitySelectionRepository();
      final first = await _readyCubit(
        InMemoryActivityRepository(),
        selectionRepository: selectionRepository,
      );
      first.selectActivity('activity-english');
      await selectionRepository.waitForSelection('activity-english');
      await first.close();

      final restored = await _readyCubit(
        InMemoryActivityRepository(),
        selectionRepository: selectionRepository,
      );
      addTearDown(restored.close);

      expect(restored.state.selectedActivity?.id, 'activity-english');
    });

    test(
      'replaces a stale saved selection with the first active activity',
      () async {
        final selectionRepository = _MemoryActivitySelectionRepository(
          selectedActivityId: 'missing-activity',
        );
        final cubit = await _readyCubit(
          InMemoryActivityRepository(),
          selectionRepository: selectionRepository,
        );
        addTearDown(cubit.close);
        await selectionRepository.waitForSelection('activity-programming');

        expect(cubit.state.selectedActivity?.id, 'activity-programming');
        expect(selectionRepository.selectedActivityId, 'activity-programming');
      },
    );

    test('selects the first active activity initially', () async {
      final cubit = await _readyCubit(InMemoryActivityRepository());
      addTearDown(cubit.close);

      expect(cubit.state.selectedActivity?.id, 'activity-programming');
    });

    test('selects another active activity', () async {
      final cubit = await _readyCubit(InMemoryActivityRepository());
      addTearDown(cubit.close);

      cubit.selectActivity('activity-english');

      expect(cubit.state.selectedActivity?.id, 'activity-english');
    });

    test('moves selection when the selected activity is archived', () async {
      final cubit = await _readyCubit(InMemoryActivityRepository());
      addTearDown(cubit.close);
      cubit.selectActivity('activity-english');
      final english = cubit.state.selectedActivity!;

      await cubit.archiveActivity(english);

      expect(cubit.state.selectedActivity?.id, 'activity-programming');
    });

    test('clears selection when no active activities remain', () async {
      final cubit = await _readyCubit(InMemoryActivityRepository());
      addTearDown(cubit.close);

      for (final activity in List<Activity>.of(cubit.state.activeActivities)) {
        await cubit.archiveActivity(activity);
      }

      expect(cubit.state.selectedActivity, isNull);

      final archived = cubit.state.archivedActivities.first;
      await cubit.restoreActivity(archived);
      expect(cubit.state.selectedActivity?.id, archived.id);
    });

    test('ignores archived and unknown selections', () async {
      final cubit = await _readyCubit(InMemoryActivityRepository());
      addTearDown(cubit.close);
      final initialSelection = cubit.state.selectedActivityId;
      final reading = cubit.state.activities.firstWhere(
        (activity) => activity.id == 'activity-reading',
      );
      await cubit.archiveActivity(reading);

      cubit.selectActivity(reading.id);
      cubit.selectActivity('missing-activity');

      expect(cubit.state.selectedActivityId, initialSelection);
    });
  });
}

Future<ActivityCubit> _readyCubit(
  ActivityRepository repository, {
  ActivitySelectionRepository? selectionRepository,
}) async {
  final cubit = ActivityCubit(
    repository,
    selectionRepository: selectionRepository,
  );
  await cubit.stream.firstWhere(
    (state) => state.status == ActivityStatus.ready,
  );
  return cubit;
}

class _MemoryActivitySelectionRepository
    implements ActivitySelectionRepository {
  _MemoryActivitySelectionRepository({this.selectedActivityId});

  String? selectedActivityId;
  final List<({String? activityId, Completer<void> completer})> _waiters = [];

  Future<void> waitForSelection(String? activityId) {
    if (selectedActivityId == activityId) return Future.value();
    final completer = Completer<void>();
    _waiters.add((activityId: activityId, completer: completer));
    return completer.future;
  }

  @override
  Future<String?> loadSelectedActivityId() async => selectedActivityId;

  @override
  Future<void> saveSelectedActivityId(String activityId) async {
    selectedActivityId = activityId;
    _completeWaiters();
  }

  @override
  Future<void> clearSelectedActivityId() async {
    selectedActivityId = null;
    _completeWaiters();
  }

  void _completeWaiters() {
    for (final waiter in List.of(_waiters)) {
      if (waiter.activityId == selectedActivityId) {
        waiter.completer.complete();
        _waiters.remove(waiter);
      }
    }
  }
}

class _ControlledDeletionRepository implements ActivityRepository {
  _ControlledDeletionRepository({this.result});

  final ActivityDeletionResult? result;
  final List<Activity> _activities = [
    const Activity(
      id: 'activity-test',
      name: 'Test',
      colorValue: 0xFF52C7FF,
      iconKey: 'other',
    ),
  ];
  final Completer<ActivityDeletionResult> _deletion = Completer();
  var deleteCalls = 0;

  @override
  Future<List<Activity>> getActivities() async =>
      List.unmodifiable(_activities);

  @override
  Future<void> saveActivity(Activity activity) async {}

  @override
  Future<void> saveActivities(Iterable<Activity> activities) async {}

  @override
  Future<ActivityDeletionResult> deleteActivity(String activityId) {
    deleteCalls++;
    final fixedResult = result;
    if (fixedResult != null) return Future.value(fixedResult);
    return _deletion.future.then((deletionResult) {
      if (deletionResult == ActivityDeletionResult.deleted) {
        _activities.removeWhere((activity) => activity.id == activityId);
      }
      return deletionResult;
    });
  }

  void completeDeletion(ActivityDeletionResult deletionResult) {
    _deletion.complete(deletionResult);
  }
}
