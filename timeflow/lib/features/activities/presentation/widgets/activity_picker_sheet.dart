import 'package:flutter/material.dart';

import '../../../../app/theme/app_theme.dart';
import '../../domain/models/activity.dart';
import '../activity_visuals.dart';

class ActivityPickerSheet extends StatelessWidget {
  const ActivityPickerSheet({
    super.key,
    required this.activities,
    required this.selectedId,
    required this.onSelected,
    this.includeAll = false,
  });

  final List<Activity> activities;
  final String? selectedId;
  final ValueChanged<String?> onSelected;
  final bool includeAll;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.stroke,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              Text(
                includeAll ? 'Filter by activity' : 'Choose activity',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              if (!includeAll) ...[
                const SizedBox(height: 5),
                Text(
                  'What are you focusing on?',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
              const SizedBox(height: 20),
              if (activities.isEmpty && !includeAll)
                const _NoActivities()
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: activities.length + (includeAll ? 1 : 0),
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final activity =
                          includeAll && index == 0
                              ? null
                              : activities[index - (includeAll ? 1 : 0)];
                      return _ActivityOption(
                        activity: activity,
                        selected: activity?.id == selectedId,
                        onTap: () => onSelected(activity?.id),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActivityOption extends StatelessWidget {
  const _ActivityOption({
    required this.activity,
    required this.selected,
    required this.onTap,
  });

  final Activity? activity;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final activity = this.activity;
    final accent =
        activity == null ? AppColors.cyan : Color(activity.colorValue);
    return Material(
      color:
          selected
              ? accent.withValues(alpha: 0.1)
              : AppColors.elevatedSurface.withValues(alpha: 0.72),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(19),
        side: BorderSide(
          color: selected ? accent.withValues(alpha: 0.5) : AppColors.stroke,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(19),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: accent.withValues(alpha: 0.24)),
                ),
                child: Icon(
                  activity == null
                      ? Icons.filter_list_rounded
                      : ActivityVisuals.iconFor(activity.iconKey),
                  color: accent,
                  size: 20,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  activity?.name ?? 'All activities',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (selected)
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.check_rounded, color: accent, size: 18),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NoActivities extends StatelessWidget {
  const _NoActivities();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
      decoration: BoxDecoration(
        color: AppColors.elevatedSurface.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.stroke),
      ),
      child: const Column(
        children: [
          Icon(Icons.category_outlined, color: AppColors.cyan, size: 28),
          SizedBox(height: 12),
          Text(
            'No active activities',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: 5),
          Text(
            'Create or restore an activity to select it.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
