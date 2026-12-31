import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../features/activities/presentation/cubit/activity_cubit.dart';
import '../../features/timer/presentation/cubit/stopwatch_cubit.dart';
import '../../features/timer/presentation/cubit/stopwatch_state.dart';

class TimerNotification {
  TimerNotification(this.timer, this.activities, this.open) {
    _channel.setMethodCallHandler(_handle);
    _timerSubscription = timer.stream.listen((_) => update());
    _activitySubscription = activities.stream.listen((_) => update());
  }

  static const _channel = MethodChannel('timeflow/timer');
  final StopwatchCubit timer;
  final ActivityCubit activities;
  final VoidCallback open;
  late final StreamSubscription<StopwatchState> _timerSubscription;
  late final StreamSubscription<Object> _activitySubscription;
  (StopwatchStatus, DateTime?, String)? _previous;

  Future<void> _handle(MethodCall call) async {
    if (call.method == 'open') {
      open();
      return;
    }
    final state = timer.state;
    final args = call.arguments as Map;
    if (args['start'] != state.startedAt?.toIso8601String() ||
        args['status'] != state.status.name) {
      return;
    }
    switch (call.method) {
      case 'Pause':
      case 'Stop':
        await timer.syncAfterWake();
        if (timer.isClosed ||
            timer.state.startedAt != state.startedAt ||
            timer.state.status != state.status) {
          return;
        }
        if (call.method == 'Pause') {
          await timer.pause();
        } else {
          await timer.stop();
        }
      case 'Resume':
        if (state.status == StopwatchStatus.paused) await timer.resume();
    }
  }

  Future<void> update({bool force = false}) async {
    if (timer.isClosed) return;
    final state = timer.state;
    final name =
        activities.state.activities
            .where((a) => a.id == state.activityId)
            .firstOrNull
            ?.name ??
        'TimeFlow';
    final key = (state.status, state.startedAt, name);
    if (!force && key == _previous) return;
    _previous = key;
    final active =
        state.status == StopwatchStatus.running ||
        state.status == StopwatchStatus.paused;
    try {
      await _channel.invokeMethod<void>(
        'show',
        active
            ? {
              'name': name,
              'start': state.startedAt!.toIso8601String(),
              'status': state.status.name,
              'elapsed': state.elapsed.inMilliseconds,
              'ask': state.status == StopwatchStatus.running,
            }
            : null,
      );
    } on MissingPluginException {
      // Only Android provides this channel.
    } on PlatformException catch (error) {
      debugPrint('Timer notification unavailable: $error');
    }
  }

  void dispose() {
    _channel.setMethodCallHandler(null);
    unawaited(_timerSubscription.cancel());
    unawaited(_activitySubscription.cancel());
  }
}
