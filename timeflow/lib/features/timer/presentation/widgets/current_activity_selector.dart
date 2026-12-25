import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../activities/presentation/activity_visuals.dart';
import '../../../activities/presentation/widgets/activity_picker_sheet.dart';
import '../../../activities/presentation/cubit/activity_cubit.dart';
import '../../../activities/presentation/cubit/activity_state.dart';
import '../cubit/stopwatch_cubit.dart';

class CurrentActivitySelector extends StatelessWidget {
  const CurrentActivitySelector({super.key});

  void _showPicker(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder:
          (_) => BlocProvider.value(
            value: context.read<ActivityCubit>(),
            child: BlocBuilder<ActivityCubit, ActivityState>(
              builder:
                  (context, state) => ActivityPickerSheet(
                    activities: state.activeActivities,
                    selectedId: state.selectedActivityId,
                    onSelected: (id) {
                      if (id == null) return;
                      context.read<ActivityCubit>().selectActivity(id);
                      Navigator.of(context).pop();
                    },
                  ),
            ),
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLocked = context.select<StopwatchCubit, bool>(
      (cubit) => cubit.state.hasSession,
    );
    return BlocBuilder<ActivityCubit, ActivityState>(
      buildWhen:
          (previous, current) =>
              previous.selectedActivityId != current.selectedActivityId ||
              previous.activities != current.activities,
      builder: (context, state) {
        final activity = state.selectedActivity;
        final accent =
            activity == null
                ? AppColors.textSecondary
                : Color(activity.colorValue);

        return Center(
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              onTap: isLocked ? null : () => _showPicker(context),
              borderRadius: BorderRadius.circular(16),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.13),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: accent.withValues(alpha: 0.28),
                        ),
                      ),
                      child: Icon(
                        activity == null
                            ? Icons.category_rounded
                            : ActivityVisuals.iconFor(activity.iconKey),
                        size: 20,
                        color: accent,
                      ),
                    ),
                    const SizedBox(width: 11),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'CURRENT ACTIVITY',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.35,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          activity?.name ?? 'No activity selected',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ],
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      isLocked
                          ? Icons.lock_outline_rounded
                          : Icons.expand_more_rounded,
                      color: AppColors.textSecondary,
                      size: isLocked ? 16 : 20,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
