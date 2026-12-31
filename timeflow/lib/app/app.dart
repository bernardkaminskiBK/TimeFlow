import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../features/activities/data/repositories/drift_activity_repository.dart';
import '../features/activities/data/repositories/shared_preferences_activity_selection_repository.dart';
import '../features/activities/domain/repositories/activity_repository.dart';
import '../features/activities/presentation/cubit/activity_cubit.dart';
import '../features/history/presentation/screens/history_screen.dart';
import '../features/statistics/presentation/screens/statistics_screen.dart';
import '../features/time_entries/data/repositories/drift_time_entry_repository.dart';
import '../features/time_entries/domain/repositories/time_entry_repository.dart';
import '../features/time_entries/presentation/cubit/time_entry_cubit.dart';
import '../features/timer/data/repositories/shared_preferences_stopwatch_session_repository.dart';
import '../features/timer/presentation/cubit/stopwatch_cubit.dart';
import '../features/timer/presentation/cubit/stopwatch_state.dart';
import '../features/timer/presentation/screens/timer_screen.dart';
import 'services/timer_notification.dart';
import 'services/screen_awake_controller.dart';
import 'splash/timeflow_splash.dart';
import 'database/app_database.dart';
import 'theme/app_theme.dart';
import 'widgets/timeflow_navigation.dart';

class TimeFlowApp extends StatefulWidget {
  const TimeFlowApp({this.preferences, this.database, super.key});

  final SharedPreferences? preferences;
  final AppDatabase? database;

  @override
  State<TimeFlowApp> createState() => _TimeFlowAppState();
}

class _TimeFlowAppState extends State<TimeFlowApp> with WidgetsBindingObserver {
  late final ActivityRepository _activityRepository;
  late final ActivityCubit _activityCubit;
  late final TimeEntryRepository _timeEntryRepository;
  late final TimeEntryCubit _timeEntryCubit;
  late final StopwatchCubit _stopwatchCubit;
  late final TimerNotification _notification;
  late final ScreenAwakeController _screenAwakeController;
  late final StreamSubscription<StopwatchState> _stopwatchSubscription;
  late final AppDatabase _database;

  var _selectedIndex = 0;
  var _showStartup = true;
  var _lifecycleState = AppLifecycleState.resumed;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _database = widget.database ?? AppDatabase.inMemory();
    _timeEntryRepository = DriftTimeEntryRepository(_database);
    _activityRepository = DriftActivityRepository(_database);
    final preferences = widget.preferences;
    _stopwatchCubit = StopwatchCubit(
      _timeEntryRepository,
      sessionRepository:
          preferences == null
              ? null
              : SharedPreferencesStopwatchSessionRepository(preferences),
    );
    _screenAwakeController = ScreenAwakeController();
    _stopwatchSubscription = _stopwatchCubit.stream.listen(
      (_) => _syncScreenAwakeState(),
    );
    _timeEntryCubit = TimeEntryCubit(
      _timeEntryRepository,
      hasSession: () => _stopwatchCubit.hasSession,
    );
    _activityCubit = ActivityCubit(
      _activityRepository,
      selectionRepository:
          preferences == null
              ? null
              : SharedPreferencesActivitySelectionRepository(preferences),
      hasSession: () => _stopwatchCubit.hasSession,
      isActivityLocked: _stopwatchCubit.isActivityLocked,
    );
    _notification = TimerNotification(
      _stopwatchCubit,
      _activityCubit,
      () => _selectDestination(0),
    );
    unawaited(_stopwatchCubit.restore().then((_) => _notification.update()));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _lifecycleState = state;
    _syncScreenAwakeState();
    if (state == AppLifecycleState.resumed) {
      unawaited(
        _stopwatchCubit.syncAfterWake().then(
          (_) => _notification.update(force: true),
        ),
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_stopwatchSubscription.cancel());
    unawaited(_screenAwakeController.setEnabled(false));
    _notification.dispose();
    _activityCubit.close();
    _stopwatchCubit.close();
    _timeEntryCubit.close();
    _database.close();
    super.dispose();
  }

  void _selectDestination(int index) {
    if (index > 2 || index == _selectedIndex) return;
    setState(() => _selectedIndex = index);
    _syncScreenAwakeState();
  }

  void _finishStartup() {
    setState(() => _showStartup = false);
    _syncScreenAwakeState();
  }

  void _syncScreenAwakeState() {
    final shouldStayAwake =
        !_showStartup &&
        _selectedIndex == 0 &&
        _lifecycleState == AppLifecycleState.resumed &&
        _stopwatchCubit.state.status == StopwatchStatus.running;
    unawaited(_screenAwakeController.setEnabled(shouldStayAwake));
  }

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider.value(value: _activityRepository),
        RepositoryProvider.value(value: _timeEntryRepository),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider.value(value: _activityCubit),
          BlocProvider.value(value: _stopwatchCubit),
          BlocProvider.value(value: _timeEntryCubit),
        ],
        child: MaterialApp(
          title: 'TimeFlow',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.dark,
          home: AnimatedSwitcher(
            duration: const Duration(milliseconds: 460),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, animation) {
              return FadeTransition(
                opacity: animation,
                child: ScaleTransition(
                  scale: Tween(begin: 0.985, end: 1.0).animate(animation),
                  child: child,
                ),
              );
            },
            child:
                _showStartup
                    ? TimeFlowSplash(
                      key: const ValueKey('startup'),
                      onFinished: _finishStartup,
                    )
                    : Stack(
                      key: const ValueKey('main'),
                      fit: StackFit.expand,
                      children: [
                        _AnimatedScreenStack(
                          selectedIndex: _selectedIndex,
                          children: const [
                            TimerScreen(),
                            HistoryScreen(),
                            StatisticsScreen(),
                          ],
                        ),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: TimeFlowNavigation(
                            selectedIndex: _selectedIndex,
                            onDestinationSelected: _selectDestination,
                          ),
                        ),
                      ],
                    ),
          ),
        ),
      ),
    );
  }
}

class _AnimatedScreenStack extends StatelessWidget {
  const _AnimatedScreenStack({
    required this.selectedIndex,
    required this.children,
  });

  static const _duration = Duration(milliseconds: 180);
  static const _hiddenScale = 0.98;

  final int selectedIndex;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: List.generate(children.length, (index) {
        final isSelected = index == selectedIndex;

        return ExcludeSemantics(
          excluding: !isSelected,
          child: IgnorePointer(
            ignoring: !isSelected,
            child: AnimatedScale(
              duration: _duration,
              curve: Curves.easeInOutCubic,
              scale: isSelected ? 1 : _hiddenScale,
              child: AnimatedOpacity(
                duration: _duration,
                curve: Curves.easeInOutCubic,
                opacity: isSelected ? 1 : 0,
                child: children[index],
              ),
            ),
          ),
        );
      }),
    );
  }
}
