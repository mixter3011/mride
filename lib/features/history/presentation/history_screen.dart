import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:mride/core/services/ride.dart';
import 'package:mride/core/utils/time_formatter.dart';
import 'package:mride/features/history/presentation/bloc/history_cubit.dart';
import 'package:mride/shared/navigation/app_shell.dart';
import 'package:mride/shared/themes/shad_theme.dart';
import 'package:mride/shared/widgets/stitch_components.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => HistoryScreenState();
}

class HistoryScreenState extends State<HistoryScreen> {
  @override
  void initState() {
    super.initState();
    final cubit = context.read<HistoryCubit>();
    if (cubit.state is HistoryInitial) {
      cubit.loadMyRides();
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);

    return Scaffold(
      backgroundColor: palette[StitchColor.background],
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                StitchSpace.lg,
                StitchSpace.lg,
                StitchSpace.lg,
                StitchSpace.md,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'My Rides',
                      style: StitchText.headlineLg.copyWith(
                        color: palette[StitchColor.onSurface],
                      ),
                    ),
                  ),
                  const NotificationBellButton(),
                ],
              ),
            ),
            BlocBuilder<HistoryCubit, HistoryState>(
              builder: (context, state) {
                final activeTab = state is HistoryLoaded
                    ? state.activeTab
                    : MyRidesTab.created;
                return Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: StitchSpace.lg,
                  ),
                  child: AppSegmentedControl<MyRidesTab>(
                    options: const {
                      MyRidesTab.created: 'Created',
                      MyRidesTab.joined: 'Joined',
                      MyRidesTab.history: 'History',
                    },
                    selected: activeTab,
                    onSelected: (tab) =>
                        context.read<HistoryCubit>().selectTab(tab),
                  ),
                );
              },
            ),
            const SizedBox(height: StitchSpace.md),
            Expanded(
              child: BlocBuilder<HistoryCubit, HistoryState>(
                builder: (context, state) {
                  if (state is HistoryLoading || state is HistoryInitial) {
                    return const _MyRidesSkeleton();
                  }
                  if (state is HistoryError) {
                    return _CenteredState(
                      child: ErrorState(
                        title: 'Could not load rides',
                        message: state.message,
                        actionLabel: 'Try again',
                        onRetry: () =>
                            context.read<HistoryCubit>().loadMyRides(),
                      ),
                    );
                  }
                  if (state is HistoryLoaded) {
                    return switch (state.activeTab) {
                      MyRidesTab.created => _ActiveRidesList(
                        rides: state.createdRides,
                        isDriver: true,
                        onRefresh: () => context
                            .read<HistoryCubit>()
                            .loadMyRides(preserveTab: MyRidesTab.created),
                        onViewRide: (ride) =>
                            _showRideDetailSheet(context, ride, isDriver: true),
                      ),
                      MyRidesTab.joined => _ActiveRidesList(
                        rides: state.joinedRides,
                        isDriver: false,
                        onRefresh: () => context
                            .read<HistoryCubit>()
                            .loadMyRides(preserveTab: MyRidesTab.joined),
                        onViewRide: (ride) => _showRideDetailSheet(
                          context,
                          ride,
                          isDriver: false,
                        ),
                        onLeaveRide: (ride) => _confirmLeaveRide(context, ride),
                      ),
                      MyRidesTab.history => _RideHistoryTab(state: state),
                    };
                  }
                  return const SizedBox.shrink();
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmLeaveRide(BuildContext context, RideData ride) async {
    final cubit = context.read<HistoryCubit>();
    final palette = StitchPalette.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: palette[StitchColor.surfaceContainerLowest],
        title: Text(
          'Leave this ride?',
          style: StitchText.titleLg.copyWith(
            color: palette[StitchColor.onSurface],
          ),
        ),
        content: Text(
          'Your seat on ${ride.ride.fromLocation} → ${ride.ride.toLocation} will be released.',
          style: StitchText.bodyMd.copyWith(
            color: palette[StitchColor.onSurfaceVariant],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep seat'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: palette[StitchColor.error],
              foregroundColor: palette[StitchColor.onError],
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Leave ride'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await cubit.leaveRide(ride.ride.id);
    }
  }

  void _showRideDetailSheet(
    BuildContext context,
    RideData rideData, {
    required bool isDriver,
  }) {
    final palette = StitchPalette.of(context);
    final ride = rideData.ride;
    final bookedSeats = (ride.passengerCount - rideData.availableSeats).clamp(
      0,
      ride.passengerCount,
    );

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: palette[StitchColor.surfaceContainerLowest],
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(StitchSpace.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  _statusChipFor(ride.status),
                  const Spacer(),
                  if (ride.price > 0)
                    Text(
                      _formatPricePerSeat(ride.price),
                      style: StitchText.titleMd.copyWith(
                        color: palette[StitchColor.primary],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: StitchSpace.md),
              Text(
                '${ride.fromLocation} → ${ride.toLocation}',
                style: StitchText.titleLg.copyWith(
                  color: palette[StitchColor.onSurface],
                ),
              ),
              const SizedBox(height: StitchSpace.xs),
              Text(
                '${_formatDeparture(ride.departureTime)} • $bookedSeats of ${ride.passengerCount} seats booked',
                style: StitchText.bodyMd.copyWith(
                  color: palette[StitchColor.onSurfaceVariant],
                ),
              ),
              const SizedBox(height: StitchSpace.md),
              if (ride.carModel.isNotEmpty)
                Row(
                  children: [
                    Icon(
                      Icons.directions_car_rounded,
                      size: StitchSpace.icon,
                      color: palette[StitchColor.onSurfaceVariant],
                    ),
                    const SizedBox(width: StitchSpace.sm),
                    Expanded(
                      child: Text(
                        ride.carModel,
                        style: StitchText.bodyMd.copyWith(
                          color: palette[StitchColor.onSurface],
                        ),
                      ),
                    ),
                    if (ride.carNumber.isNotEmpty)
                      Text(
                        ride.carNumber,
                        style: StitchText.monoMd.copyWith(
                          color: palette[StitchColor.onSurfaceVariant],
                        ),
                      ),
                  ],
                ),
              const SizedBox(height: StitchSpace.lg),
              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: 'Open chat',
                      onPressed: () {
                        Navigator.of(sheetContext).pop();
                        context.push('/chat/${ride.id}');
                      },
                    ),
                  ),
                  if (!isDriver) ...[
                    const SizedBox(width: StitchSpace.sm),
                    Expanded(
                      child: AppButton(
                        label: 'Leave ride',
                        secondary: true,
                        onPressed: () {
                          Navigator.of(sheetContext).pop();
                          _confirmLeaveRide(context, rideData);
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActiveRidesList extends StatelessWidget {
  const _ActiveRidesList({
    required this.rides,
    required this.isDriver,
    required this.onRefresh,
    required this.onViewRide,
    this.onLeaveRide,
  });

  final List<RideData> rides;
  final bool isDriver;
  final Future<void> Function() onRefresh;
  final ValueChanged<RideData> onViewRide;
  final ValueChanged<RideData>? onLeaveRide;

  @override
  Widget build(BuildContext context) {
    if (rides.isEmpty) {
      return _CenteredState(
        child: EmptyState(
          title: isDriver ? 'No created rides' : 'No joined rides',
          message: isDriver
              ? 'Offer a campus commute to share seats with colleagues.'
              : 'Find an upcoming ride from Home to reserve your seat.',
          actionLabel: isDriver ? 'Offer a ride' : 'Find a ride',
          onAction: () => context.go(AppShellRoutes.home),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(
          StitchSpace.lg,
          StitchSpace.xs,
          StitchSpace.lg,
          StitchSpace.xl,
        ),
        itemCount: rides.length,
        separatorBuilder: (_, _) => const SizedBox(height: StitchSpace.md),
        itemBuilder: (context, index) {
          final rideData = rides[index];
          return _ActiveRideCard(
            rideData: rideData,
            isDriver: isDriver,
            onViewRide: () => onViewRide(rideData),
            onLeaveRide: onLeaveRide == null
                ? null
                : () => onLeaveRide!(rideData),
          );
        },
      ),
    );
  }
}

class _ActiveRideCard extends StatelessWidget {
  const _ActiveRideCard({
    required this.rideData,
    required this.isDriver,
    required this.onViewRide,
    this.onLeaveRide,
  });

  final RideData rideData;
  final bool isDriver;
  final VoidCallback onViewRide;
  final VoidCallback? onLeaveRide;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    final ride = rideData.ride;
    final bookedSeats = (ride.passengerCount - rideData.availableSeats).clamp(
      0,
      ride.passengerCount,
    );
    final isInProgress = ride.status.toLowerCase() == 'started';

    return ShadCard(
      padding: const EdgeInsets.all(StitchSpace.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _statusChipFor(ride.status),
              const Spacer(),
              if (ride.price > 0)
                Text(
                  _formatPricePerSeat(ride.price),
                  style: StitchText.titleMd.copyWith(
                    color: isInProgress
                        ? palette[StitchColor.primary]
                        : palette[StitchColor.onSurface],
                  ),
                ),
            ],
          ),
          const SizedBox(height: StitchSpace.md),
          Text(
            '${ride.fromLocation} → ${ride.toLocation}',
            style: StitchText.titleLg.copyWith(
              color: palette[StitchColor.onSurface],
            ),
          ),
          const SizedBox(height: StitchSpace.xs),
          Text(
            '${_formatDeparture(ride.departureTime)} • $bookedSeats of ${ride.passengerCount} seats booked',
            style: StitchText.bodyMd.copyWith(
              color: palette[StitchColor.onSurfaceVariant],
            ),
          ),
          const SizedBox(height: StitchSpace.md),
          Divider(
            height: StitchSpace.divider,
            color: palette[StitchColor.outlineVariant].withValues(alpha: 0.5),
          ),
          const SizedBox(height: StitchSpace.sm),
          Row(
            children: [
              Expanded(
                child: isDriver
                    ? Text(
                        rideData.availableSeats == 1
                            ? '1 seat open'
                            : '${rideData.availableSeats} seats open',
                        style: StitchText.bodyMd.copyWith(
                          color: palette[StitchColor.onSurfaceVariant],
                        ),
                      )
                    : Row(
                        children: [
                          AppAvatar(
                            name: rideData.driver.fullName,
                            size: StitchSpace.xxl,
                          ),
                          const SizedBox(width: StitchSpace.sm),
                          Expanded(
                            child: Text(
                              rideData.driver.fullName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: StitchText.labelLg.copyWith(
                                color: palette[StitchColor.onSurface],
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
              const SizedBox(width: StitchSpace.sm),
              if (!isDriver && onLeaveRide != null) ...[
                AppButton(
                  label: 'Leave',
                  secondary: true,
                  onPressed: onLeaveRide,
                ),
                const SizedBox(width: StitchSpace.sm),
              ],
              AppButton(
                label: 'View ride',
                secondary: !isInProgress,
                onPressed: onViewRide,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RideHistoryTab extends StatelessWidget {
  const _RideHistoryTab({required this.state});

  final HistoryLoaded state;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<HistoryCubit>();
    final palette = StitchPalette.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: StitchSpace.lg),
          child: Wrap(
            spacing: StitchSpace.sm,
            runSpacing: StitchSpace.xs,
            children: [
              for (final role in RideHistoryRole.values)
                ChoiceChip(
                  label: Text(role.label),
                  selected: state.historyRole == role,
                  onSelected: (_) => cubit.setHistoryRole(role),
                  selectedColor: palette[StitchColor.secondaryContainer],
                  labelStyle: StitchText.labelMd.copyWith(
                    color: state.historyRole == role
                        ? palette[StitchColor.onSecondaryContainer]
                        : palette[StitchColor.onSurfaceVariant],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: StitchSpace.xs),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: StitchSpace.lg),
          child: Row(
            children: [
              for (final filter in RideHistoryStatusFilter.values) ...[
                FilterChip(
                  label: Text(filter.label),
                  selected: state.historyStatus == filter,
                  onSelected: (_) => cubit.setHistoryStatus(filter),
                  selectedColor: palette[StitchColor.secondaryContainer],
                  labelStyle: StitchText.labelMd.copyWith(
                    color: state.historyStatus == filter
                        ? palette[StitchColor.onSecondaryContainer]
                        : palette[StitchColor.onSurfaceVariant],
                  ),
                ),
                const SizedBox(width: StitchSpace.sm),
              ],
            ],
          ),
        ),
        const SizedBox(height: StitchSpace.sm),
        Expanded(child: _buildHistoryBody(context, cubit)),
      ],
    );
  }

  Widget _buildHistoryBody(BuildContext context, HistoryCubit cubit) {
    if (state.isHistoryLoading && state.historyRides.isEmpty) {
      return const _MyRidesSkeleton();
    }

    if (state.historyError != null && state.historyRides.isEmpty) {
      return _CenteredState(
        child: ErrorState(
          title: 'Could not load history',
          message: state.historyError!,
          actionLabel: 'Try again',
          onRetry: cubit.loadHistory,
        ),
      );
    }

    if (state.historyRides.isEmpty) {
      return _CenteredState(
        child: EmptyState(
          title: 'No past rides yet',
          message: 'Completed, cancelled, and expired rides will appear here.',
          actionLabel: 'Find a ride',
          onAction: () => context.go(AppShellRoutes.home),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: cubit.loadHistory,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(
          StitchSpace.lg,
          StitchSpace.xs,
          StitchSpace.lg,
          StitchSpace.xl,
        ),
        itemCount: state.historyRides.length + (state.hasMoreHistory ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(height: StitchSpace.md),
        itemBuilder: (context, index) {
          if (index >= state.historyRides.length) {
            return Center(
              child: state.isLoadingMoreHistory
                  ? const Padding(
                      padding: EdgeInsets.all(StitchSpace.md),
                      child: CircularProgressIndicator(),
                    )
                  : AppButton(
                      label: 'Load more',
                      secondary: true,
                      onPressed: cubit.loadMoreHistory,
                    ),
            );
          }

          final item = state.historyRides[index];
          return _HistoryRideCard(item: item);
        },
      ),
    );
  }
}

class _HistoryRideCard extends StatelessWidget {
  const _HistoryRideCard({required this.item});

  final RideHistoryItem item;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    return ShadCard(
      padding: const EdgeInsets.all(StitchSpace.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _statusChipFor(item.status),
              const Spacer(),
              Text(
                formatAppTime(item.departureTime),
                style: StitchText.caption.copyWith(
                  color: palette[StitchColor.onSurfaceVariant],
                ),
              ),
            ],
          ),
          const SizedBox(height: StitchSpace.sm),
          Text(
            '${item.fromLocation} → ${item.toLocation}',
            style: StitchText.titleLg.copyWith(
              color: palette[StitchColor.onSurface],
            ),
          ),
          const SizedBox(height: StitchSpace.xs),
          Text(
            _formatDeparture(item.departureTime),
            style: StitchText.bodyMd.copyWith(
              color: palette[StitchColor.onSurfaceVariant],
            ),
          ),
          const SizedBox(height: StitchSpace.md),
          Align(
            alignment: Alignment.centerRight,
            child: AppButton(
              label: 'View ride',
              secondary: true,
              onPressed: () => context.push('/rides/${item.id}'),
            ),
          ),
        ],
      ),
    );
  }
}

class _MyRidesSkeleton extends StatelessWidget {
  const _MyRidesSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.all(StitchSpace.lg),
      itemCount: 3,
      separatorBuilder: (_, _) => const SizedBox(height: StitchSpace.md),
      itemBuilder: (_, index) => SkeletonBox(
        height: 152,
        semanticLabel: index == 0 ? 'Loading rides' : null,
      ),
    );
  }
}

class _CenteredState extends StatelessWidget {
  const _CenteredState({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(StitchSpace.lg),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: StitchSpace.authFormWidth,
          ),
          child: child,
        ),
      ),
    );
  }
}

StatusChip _statusChipFor(String rawStatus) {
  return switch (rawStatus.toLowerCase()) {
    'started' || 'in_progress' => const StatusChip(
      label: 'In progress',
      tone: StatusTone.warning,
      icon: Icons.directions_car_rounded,
    ),
    'completed' => const StatusChip(
      label: 'Completed',
      tone: StatusTone.success,
      icon: Icons.check_circle_rounded,
    ),
    'cancelled' => const StatusChip(
      label: 'Cancelled',
      tone: StatusTone.error,
      icon: Icons.cancel_rounded,
    ),
    'expired' => const StatusChip(
      label: 'Expired',
      tone: StatusTone.neutral,
      icon: Icons.schedule_rounded,
    ),
    _ => const StatusChip(label: 'Upcoming', tone: StatusTone.primary),
  };
}

String _formatPricePerSeat(double price) {
  final formatted = price == price.roundToDouble()
      ? price.toInt().toString()
      : price.toStringAsFixed(2);
  return '₹$formatted / seat';
}

String _formatDeparture(DateTime timestamp) {
  final local = timestamp.toLocal();
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final tomorrow = today.add(const Duration(days: 1));
  final target = DateTime(local.year, local.month, local.day);

  final hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final minute = local.minute.toString().padLeft(2, '0');
  final period = local.hour >= 12 ? 'PM' : 'AM';
  final timeText = '${hour12.toString().padLeft(2, '0')}:$minute $period';

  if (target == today) return 'Today, $timeText';
  if (target == tomorrow) return 'Tomorrow, $timeText';
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final dateText = '${months[local.month - 1]} ${local.day}';
  final withYear = local.year == now.year
      ? dateText
      : '$dateText, ${local.year}';
  return '$withYear, $timeText';
}
