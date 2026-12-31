import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timeflow/app/services/timer_notification.dart';
import 'package:timeflow/features/activities/data/repositories/in_memory_activity_repository.dart';
import 'package:timeflow/features/activities/presentation/cubit/activity_cubit.dart';
import 'package:timeflow/features/time_entries/data/repositories/in_memory_time_entry_repository.dart';
import 'package:timeflow/features/timer/presentation/cubit/stopwatch_cubit.dart';
import 'package:timeflow/features/timer/presentation/cubit/stopwatch_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('notification tracks transitions and rejects stale actions', () async {
    const channel = MethodChannel('timeflow/timer');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final calls = <Map?>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.arguments as Map?);
      return null;
    });
    final timer = StopwatchCubit(InMemoryTimeEntryRepository());
    final activities = ActivityCubit(InMemoryActivityRepository());
    final notification = TimerNotification(timer, activities, () {});
    addTearDown(() async {
      notification.dispose();
      await timer.close();
      await activities.close();
    });
    Future<void> tap(String action, Map data) async {
      await messenger.handlePlatformMessage(
        channel.name,
        channel.codec.encodeMethodCall(MethodCall(action, data)),
        null,
      );
      await Future<void>.delayed(Duration.zero);
    }

    await Future<void>.delayed(Duration.zero);
    await timer.start('activity-programming');
    await Future<void>.delayed(Duration.zero);
    final running = calls.last!;
    expect(running['name'], 'Programming');
    final count = calls.length;
    timer.refresh();
    await Future<void>.delayed(Duration.zero);
    expect(calls, hasLength(count));
    await tap('Pause', running);
    expect(calls.last!['status'], 'paused');
    await tap('Stop', running);
    expect(timer.state.status, StopwatchStatus.paused);
    await tap('Resume', calls.last!);
    expect(calls.last!['status'], 'running');
    await tap('Stop', calls.last!);
    expect(timer.state.status, StopwatchStatus.stopped);
    expect(calls.last, isNull);
  });
}
