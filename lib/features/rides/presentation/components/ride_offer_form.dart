import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:mride/core/services/location.dart';
import 'package:mride/core/services/ride.dart';
import 'package:mride/core/services/route_polyline_cache.dart';
import 'package:mride/core/services/subscription.dart';
import 'package:mride/features/home/presentation/bloc/home_cubit.dart';
import 'package:mride/features/home/presentation/bloc/home_state.dart';
import 'package:mride/features/home/presentation/home_ride_items.dart';
import 'package:mride/features/location_search/domain/place_item.dart';
import 'package:mride/features/rides/presentation/bloc/create_ride_cubit.dart';
import 'package:mride/injection.dart';
import 'package:mride/shared/navigation/app_shell.dart';
import 'package:mride/shared/router/app_router.dart';
import 'package:mride/shared/themes/shad_theme.dart';
import 'package:mride/shared/widgets/stitch_components.dart';

/// Progressive Stitch Offer Ride sheet mounted inside Home's Offer mode.
///
/// Steps: Route -> Details (date/time, Repeat days, seats, ₹ price/seat,
/// vehicle make/model & plate) -> Review -> Success.
class RideOfferForm extends StatefulWidget {
  const RideOfferForm({
    super.key,
    this.cubit,
    this.onPickRoute,
    this.onRoutePreviewChanged,
    this.onRidePublished,
  });

  final CreateRideCubit? cubit;
  final Future<LocationSearchResult?> Function(
    BuildContext context,
    LocationField initialField,
    CreateRideState state,
  )?
  onPickRoute;
  final void Function(List<LatLng> points, bool isFallback)?
  onRoutePreviewChanged;
  final VoidCallback? onRidePublished;

  @override
  State<RideOfferForm> createState() => _RideOfferFormState();
}

class _RideOfferFormState extends State<RideOfferForm> {
  late final CreateRideCubit _cubit;
  late final bool _ownsCubit;

  final _priceController = TextEditingController();
  final _carModelController = TextEditingController();
  final _carNumberController = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.cubit != null) {
      _cubit = widget.cubit!;
      _ownsCubit = false;
    } else {
      final locationService = getIt<GoogleMapsLocationService>();
      _cubit = CreateRideCubit(
        rideService: getIt<RideService>(),
        subscriptionService: getIt<SubscriptionService>(),
        routeCache: getIt<RoutePolylineCache>(),
        distanceFetcher: locationService.getDistanceMatrix,
      );
      _ownsCubit = true;
    }
    _syncControllers(_cubit.state);
  }

  void _syncControllers(CreateRideState state) {
    if (_priceController.text != state.priceText) {
      _priceController.text = state.priceText;
    }
    if (_carModelController.text != state.carModel) {
      _carModelController.text = state.carModel;
    }
    if (_carNumberController.text != state.carNumber) {
      _carNumberController.text = state.carNumber;
    }
  }

  @override
  void dispose() {
    _priceController.dispose();
    _carModelController.dispose();
    _carNumberController.dispose();
    if (_ownsCubit) {
      _cubit.close();
    }
    super.dispose();
  }

  Future<void> _openRoutePicker(
    BuildContext context,
    LocationField initialField,
    CreateRideState state,
  ) async {
    LocationSearchResult? result;
    if (widget.onPickRoute != null) {
      result = await widget.onPickRoute!(context, initialField, state);
    } else {
      LatLng? biasCenter;
      try {
        final homeState = context.read<HomeCubit>().state;
        if (homeState is HomeLoaded) {
          biasCenter = homeState.userLocation;
        }
      } catch (_) {}

      result = await context.push<LocationSearchResult>(
        AppRouter.locationSearch,
        extra: LocationSearchArgs(
          initialField: initialField,
          initialPickup: state.pickup,
          initialDestination: state.destination,
          biasCenter: biasCenter,
        ),
      );
    }
    if (!mounted || result == null) return;
    await _cubit.setRoute(
      pickup: result.pickup,
      destination: result.destination,
      advanceToDetails: true,
    );
  }

  Future<void> _pickDepartureDateTime(
    BuildContext context,
    DateTime current,
  ) async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: current.isBefore(now) ? now : current,
      firstDate: now,
      lastDate: now.add(const Duration(days: 90)),
    );
    if (!context.mounted || date == null) return;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
    );
    if (!mounted || time == null) return;

    _cubit.setDepartureTime(
      DateTime(date.year, date.month, date.day, time.hour, time.minute),
    );
  }

  Future<void> _publish(BuildContext context) async {
    final ok = await _cubit.publish();
    if (!context.mounted || !ok) return;
    widget.onRidePublished?.call();
    try {
      context.read<HomeCubit>().refreshRides();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);

    return BlocProvider<CreateRideCubit>.value(
      value: _cubit,
      child: BlocConsumer<CreateRideCubit, CreateRideState>(
        listener: (context, state) {
          _syncControllers(state);
          widget.onRoutePreviewChanged?.call(
            state.routePoints,
            state.routeIsFallback,
          );
        },
        builder: (context, state) {
          final metrics = state.routeMetricsSummary;

          return DraggableScrollableSheet(
            initialChildSize: 0.68,
            minChildSize: 0.32,
            maxChildSize: 0.92,
            snap: true,
            builder: (context, scrollController) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (metrics != null && state.hasRoute)
                    Padding(
                      padding: const EdgeInsets.only(
                        left: StitchSpace.lg,
                        bottom: StitchSpace.sm,
                      ),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: palette.brightness == Brightness.light
                              ? palette[StitchColor.surfaceContainerLowest]
                              : palette[StitchColor.surfaceContainer],
                          borderRadius: StitchRadius.full,
                          border: Border.all(
                            color: palette[StitchColor.outlineVariant]
                                .withValues(alpha: 0.6),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: StitchSpace.md,
                            vertical: StitchSpace.xs,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.route_rounded,
                                size: StitchSpace.lg,
                                color: palette[StitchColor.primary],
                              ),
                              const SizedBox(width: StitchSpace.xs),
                              Text(
                                metrics,
                                style: StitchText.labelMd.copyWith(
                                  color: palette[StitchColor.onSurface],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  Expanded(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: palette.brightness == Brightness.light
                            ? palette[StitchColor.surfaceContainerLowest]
                            : palette[StitchColor.surfaceContainerLow],
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(24),
                        ),
                        border: Border(
                          top: BorderSide(
                            color: palette[StitchColor.outlineVariant]
                                .withValues(alpha: 0.6),
                          ),
                        ),
                      ),
                      child: ListView(
                        controller: scrollController,
                        padding: const EdgeInsets.fromLTRB(
                          StitchSpace.lg,
                          StitchSpace.md,
                          StitchSpace.lg,
                          StitchSpace.xl,
                        ),
                        children: [
                          Center(
                            child: Container(
                              width: StitchSpace.xxl,
                              height: StitchSpace.xs,
                              decoration: BoxDecoration(
                                color: palette[StitchColor.outlineVariant],
                                borderRadius: StitchRadius.full,
                              ),
                            ),
                          ),
                          const SizedBox(height: StitchSpace.md),
                          _HeaderRow(state: state),
                          const SizedBox(height: StitchSpace.md),
                          if (state.validationError != null) ...[
                            _InlineAlert(
                              message: state.validationError!,
                              tone: StatusTone.error,
                            ),
                            const SizedBox(height: StitchSpace.md),
                          ],
                          if (state.failure != null) ...[
                            _FailureCard(
                              failure: state.failure!,
                              onRetry: () => _publish(context),
                            ),
                            const SizedBox(height: StitchSpace.md),
                          ],
                          switch (state.step) {
                            CreateRideStep.route => _RouteStep(
                              state: state,
                              onTapPickup: () => _openRoutePicker(
                                context,
                                LocationField.pickup,
                                state,
                              ),
                              onTapDestination: () => _openRoutePicker(
                                context,
                                LocationField.destination,
                                state,
                              ),
                              onContinue: () =>
                                  _cubit.goToStep(CreateRideStep.details),
                            ),
                            CreateRideStep.details => _DetailsStep(
                              state: state,
                              priceController: _priceController,
                              carModelController: _carModelController,
                              carNumberController: _carNumberController,
                              onEditRoute: () => _openRoutePicker(
                                context,
                                LocationField.pickup,
                                state,
                              ),
                              onPickDateTime: () => _pickDepartureDateTime(
                                context,
                                state.departureTime,
                              ),
                              onReview: _cubit.proceedToReview,
                            ),
                            CreateRideStep.review => _ReviewStep(
                              state: state,
                              onBack: () =>
                                  _cubit.goToStep(CreateRideStep.details),
                              onPublish: () => _publish(context),
                            ),
                            CreateRideStep.success => _SuccessStep(
                              state: state,
                              onOfferAnother: _cubit.reset,
                            ),
                          },
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _HeaderRow extends StatelessWidget {
  const _HeaderRow({required this.state});

  final CreateRideState state;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    final stepLabel = switch (state.step) {
      CreateRideStep.route => 'Step 1 of 2',
      CreateRideStep.details => 'Step 2 of 2',
      CreateRideStep.review => 'Review',
      CreateRideStep.success => 'Done',
    };
    final heading = switch (state.step) {
      CreateRideStep.review => 'Review your ride',
      CreateRideStep.success =>
        state.createdRecurring ? 'Recurring ride created' : 'Ride published',
      _ => 'Offer a ride',
    };

    return Row(
      children: [
        Expanded(
          child: Text(
            heading,
            style: StitchText.headlineMd.copyWith(
              color: palette[StitchColor.onSurface],
            ),
          ),
        ),
        Text(
          stepLabel,
          style: StitchText.labelMd.copyWith(
            color: palette[StitchColor.primary],
          ),
        ),
      ],
    );
  }
}

class _RouteStep extends StatelessWidget {
  const _RouteStep({
    required this.state,
    required this.onTapPickup,
    required this.onTapDestination,
    required this.onContinue,
  });

  final CreateRideState state;
  final VoidCallback onTapPickup;
  final VoidCallback onTapDestination;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _RoutePickerTile(
          icon: Icons.radio_button_checked_rounded,
          iconColor: palette[StitchColor.primary],
          label: 'Pickup',
          value: state.pickup?.displayTitle,
          placeholder: 'Choose pickup location',
          onTap: onTapPickup,
        ),
        const SizedBox(height: StitchSpace.sm),
        _RoutePickerTile(
          icon: Icons.location_on_rounded,
          iconColor: palette[StitchColor.success],
          label: 'Destination',
          value: state.destination?.displayTitle,
          placeholder: 'Choose destination',
          onTap: onTapDestination,
        ),
        if (state.isLoadingPreview) ...[
          const SizedBox(height: StitchSpace.md),
          const SkeletonBox(height: 36, semanticLabel: 'Loading route preview'),
        ],
        const SizedBox(height: StitchSpace.lg),
        AppButton(
          label: 'Continue',
          onPressed: state.hasRoute ? onContinue : null,
        ),
      ],
    );
  }
}

class _RoutePickerTile extends StatelessWidget {
  const _RoutePickerTile({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.placeholder,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final String? value;
  final String placeholder;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    final hasValue = value != null && value!.trim().isNotEmpty;

    return Material(
      color: palette.brightness == Brightness.light
          ? palette[StitchColor.surfaceContainerLow]
          : palette[StitchColor.surfaceContainer],
      borderRadius: StitchRadius.md,
      child: InkWell(
        borderRadius: StitchRadius.md,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.all(StitchSpace.md),
            child: Row(
              children: [
                Icon(icon, size: StitchSpace.icon, color: iconColor),
                const SizedBox(width: StitchSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: StitchText.caption.copyWith(
                          color: palette[StitchColor.onSurfaceVariant],
                        ),
                      ),
                      Text(
                        hasValue ? value! : placeholder,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: StitchText.titleMd.copyWith(
                          color: hasValue
                              ? palette[StitchColor.onSurface]
                              : palette[StitchColor.outline],
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  size: StitchSpace.icon,
                  color: palette[StitchColor.outline],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DetailsStep extends StatelessWidget {
  const _DetailsStep({
    required this.state,
    required this.priceController,
    required this.carModelController,
    required this.carNumberController,
    required this.onEditRoute,
    required this.onPickDateTime,
    required this.onReview,
  });

  final CreateRideState state;
  final TextEditingController priceController;
  final TextEditingController carModelController;
  final TextEditingController carNumberController;
  final VoidCallback onEditRoute;
  final VoidCallback onPickDateTime;
  final VoidCallback onReview;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    final cubit = context.read<CreateRideCubit>();
    final surfaceCard = palette.brightness == Brightness.light
        ? palette[StitchColor.surfaceContainerLow]
        : palette[StitchColor.surfaceContainer];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: surfaceCard,
            borderRadius: StitchRadius.md,
          ),
          child: Padding(
            padding: const EdgeInsets.all(StitchSpace.md),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${state.pickup?.displayTitle ?? ''} → ${state.destination?.displayTitle ?? ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: StitchText.titleMd.copyWith(
                          color: palette[StitchColor.onSurface],
                        ),
                      ),
                      if (state.routeMetricsSummary != null)
                        Text(
                          state.routeMetricsSummary!,
                          style: StitchText.bodyMd.copyWith(
                            color: palette[StitchColor.onSurfaceVariant],
                          ),
                        ),
                    ],
                  ),
                ),
                TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(
                      StitchSpace.touchTarget,
                      StitchSpace.touchTarget,
                    ),
                    foregroundColor: palette[StitchColor.primary],
                  ),
                  onPressed: onEditRoute,
                  child: const Text('Edit'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: StitchSpace.md),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Material(
                color: surfaceCard,
                borderRadius: StitchRadius.md,
                child: InkWell(
                  borderRadius: StitchRadius.md,
                  onTap: onPickDateTime,
                  child: Padding(
                    padding: const EdgeInsets.all(StitchSpace.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Departure',
                          style: StitchText.caption.copyWith(
                            color: palette[StitchColor.onSurfaceVariant],
                          ),
                        ),
                        const SizedBox(height: StitchSpace.xs),
                        Row(
                          children: [
                            Icon(
                              Icons.schedule_rounded,
                              size: StitchSpace.lg,
                              color: palette[StitchColor.primary],
                            ),
                            const SizedBox(width: StitchSpace.xs),
                            Expanded(
                              child: Text(
                                formatDeparture(state.departureTime),
                                style: StitchText.titleMd.copyWith(
                                  color: palette[StitchColor.onSurface],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: StitchSpace.sm),
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: surfaceCard,
                  borderRadius: StitchRadius.md,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(StitchSpace.md),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Repeat',
                              style: StitchText.caption.copyWith(
                                color: palette[StitchColor.onSurfaceVariant],
                              ),
                            ),
                            const SizedBox(height: StitchSpace.xs),
                            Text(
                              state.repeatSummary,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: StitchText.titleMd.copyWith(
                                color: palette[StitchColor.onSurface],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Semantics(
                        label: 'Repeat ride',
                        toggled: state.repeatEnabled,
                        child: Switch.adaptive(
                          value: state.repeatEnabled,
                          onChanged: cubit.setRepeatEnabled,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        if (state.repeatEnabled) ...[
          const SizedBox(height: StitchSpace.sm),
          Wrap(
            spacing: StitchSpace.xs,
            runSpacing: StitchSpace.xs,
            children: [
              for (final day in kWeekdayOptions)
                FilterChip(
                  label: Text(day.shortLabel),
                  selected: state.recurringDays.contains(day.apiKey),
                  onSelected: (_) => cubit.toggleRecurringDay(day.apiKey),
                  selectedColor: palette[StitchColor.secondaryContainer],
                  labelStyle: StitchText.labelMd.copyWith(
                    color: state.recurringDays.contains(day.apiKey)
                        ? palette[StitchColor.onSecondaryContainer]
                        : palette[StitchColor.onSurfaceVariant],
                  ),
                ),
            ],
          ),
        ],
        const SizedBox(height: StitchSpace.md),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: surfaceCard,
                  borderRadius: StitchRadius.md,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(StitchSpace.md),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Seats',
                              style: StitchText.caption.copyWith(
                                color: palette[StitchColor.onSurfaceVariant],
                              ),
                            ),
                            Text(
                              '${state.seats}',
                              style: StitchText.titleLg.copyWith(
                                color: palette[StitchColor.onSurface],
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Decrease seats',
                        constraints: const BoxConstraints(
                          minWidth: StitchSpace.touchTarget,
                          minHeight: StitchSpace.touchTarget,
                        ),
                        onPressed: state.seats > 1
                            ? () => cubit.setSeats(state.seats - 1)
                            : null,
                        icon: const Icon(Icons.remove_circle_outline_rounded),
                      ),
                      IconButton(
                        tooltip: 'Increase seats',
                        constraints: const BoxConstraints(
                          minWidth: StitchSpace.touchTarget,
                          minHeight: StitchSpace.touchTarget,
                        ),
                        onPressed: state.seats < 8
                            ? () => cubit.setSeats(state.seats + 1)
                            : null,
                        icon: const Icon(Icons.add_circle_outline_rounded),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: StitchSpace.sm),
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: surfaceCard,
                  borderRadius: StitchRadius.md,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: StitchSpace.md,
                    vertical: StitchSpace.sm,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Price / seat (₹)',
                        style: StitchText.caption.copyWith(
                          color: palette[StitchColor.onSurfaceVariant],
                        ),
                      ),
                      _PriceField(
                        controller: priceController,
                        onChanged: cubit.setPriceText,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: StitchSpace.md),
        AppInput(
          label: 'Vehicle make & model',
          icon: Icons.directions_car_rounded,
          controller: carModelController,
          hint: 'e.g. Honda City',
          onChanged: cubit.setCarModel,
        ),
        const SizedBox(height: StitchSpace.sm),
        AppInput(
          label: 'Registration number',
          icon: Icons.confirmation_number_outlined,
          controller: carNumberController,
          hint: 'e.g. HR51BX4821',
          onChanged: cubit.setCarNumber,
        ),
        const SizedBox(height: StitchSpace.lg),
        AppButton(label: 'Review ride', onPressed: onReview),
      ],
    );
  }
}

class _ReviewStep extends StatelessWidget {
  const _ReviewStep({
    required this.state,
    required this.onBack,
    required this.onPublish,
  });

  final CreateRideState state;
  final VoidCallback onBack;
  final VoidCallback onPublish;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    final price = state.parsedPrice ?? 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: palette.brightness == Brightness.light
                ? palette[StitchColor.surfaceContainerLow]
                : palette[StitchColor.surfaceContainer],
            borderRadius: StitchRadius.md,
          ),
          child: Padding(
            padding: const EdgeInsets.all(StitchSpace.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${state.pickup?.displayTitle ?? ''} → ${state.destination?.displayTitle ?? ''}',
                  style: StitchText.titleLg.copyWith(
                    color: palette[StitchColor.onSurface],
                  ),
                ),
                const SizedBox(height: StitchSpace.sm),
                _SummaryRow(
                  label: 'Departure',
                  value: formatDeparture(state.departureTime),
                ),
                _SummaryRow(label: 'Schedule', value: state.repeatSummary),
                _SummaryRow(label: 'Seats', value: '${state.seats}'),
                _SummaryRow(
                  label: 'Price per seat',
                  value: price > 0 ? '${formatPriceInr(price)} / seat' : 'Free',
                ),
                _SummaryRow(label: 'Vehicle', value: state.carModel.trim()),
                _SummaryRow(
                  label: 'Plate',
                  value: state.carNumber.trim(),
                  mono: true,
                ),
              ],
            ),
          ),
        ),
        if (state.repeatEnabled) ...[
          const SizedBox(height: StitchSpace.sm),
          Text(
            'This will create a recurring ride with its own dedicated group chat room.',
            style: StitchText.bodyMd.copyWith(
              color: palette[StitchColor.onSurfaceVariant],
            ),
          ),
        ],
        const SizedBox(height: StitchSpace.lg),
        Row(
          children: [
            Expanded(
              child: AppButton(
                label: 'Edit',
                secondary: true,
                onPressed: state.isSubmitting ? null : onBack,
              ),
            ),
            const SizedBox(width: StitchSpace.sm),
            Expanded(
              flex: 2,
              child: AppButton(
                label: state.isSubmitting
                    ? 'Publishing...'
                    : (state.repeatEnabled
                          ? 'Publish recurring ride'
                          : 'Publish ride'),
                onPressed: state.isSubmitting ? null : onPublish,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.mono = false,
  });

  final String label;
  final String value;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: StitchSpace.xs),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: StitchText.bodyMd.copyWith(
                color: palette[StitchColor.onSurfaceVariant],
              ),
            ),
          ),
          Text(
            value,
            style: (mono ? StitchText.monoMd : StitchText.labelLg).copyWith(
              color: palette[StitchColor.onSurface],
            ),
          ),
        ],
      ),
    );
  }
}

class _SuccessStep extends StatelessWidget {
  const _SuccessStep({required this.state, required this.onOfferAnother});

  final CreateRideState state;
  final VoidCallback onOfferAnother;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(
          Icons.check_circle_rounded,
          size: 48,
          color: palette[StitchColor.success],
        ),
        const SizedBox(height: StitchSpace.md),
        Text(
          state.createdRecurring
              ? 'Your recurring ride is live and its group chat room is ready.'
              : 'Your ride is published and visible to faculty colleagues.',
          textAlign: TextAlign.center,
          style: StitchText.bodyLg.copyWith(
            color: palette[StitchColor.onSurface],
          ),
        ),
        const SizedBox(height: StitchSpace.lg),
        AppButton(
          label: state.createdRecurring
              ? 'Open recurring rides'
              : 'View My Rides',
          onPressed: () {
            if (state.createdRecurring) {
              context.push(AppShellRoutes.subscriptions);
            } else {
              context.go(AppShellRoutes.rides);
            }
          },
        ),
        const SizedBox(height: StitchSpace.sm),
        AppButton(
          label: 'Offer another ride',
          secondary: true,
          onPressed: onOfferAnother,
        ),
      ],
    );
  }
}

class _InlineAlert extends StatelessWidget {
  const _InlineAlert({required this.message, required this.tone});

  final String message;
  final StatusTone tone;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette[tone.background],
        borderRadius: StitchRadius.md,
      ),
      child: Padding(
        padding: const EdgeInsets.all(StitchSpace.md),
        child: Row(
          children: [
            Icon(
              Icons.error_outline_rounded,
              size: StitchSpace.icon,
              color: palette[tone.foreground],
            ),
            const SizedBox(width: StitchSpace.sm),
            Expanded(
              child: Text(
                message,
                style: StitchText.bodyMd.copyWith(
                  color: palette[tone.foreground],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FailureCard extends StatelessWidget {
  const _FailureCard({required this.failure, required this.onRetry});

  final CreateRideFailure failure;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final (title, actionLabel, onAction) = switch (failure.kind) {
      CreateRideFailureKind.driverNotVerified => (
        'Driver verification required',
        'Go to Profile',
        () => context.go(AppShellRoutes.profile),
      ),
      CreateRideFailureKind.avatarRequired => (
        'Profile photo required',
        'Go to Profile',
        () => context.go(AppShellRoutes.profile),
      ),
      CreateRideFailureKind.emailVerificationRequired => (
        'Email verification required',
        'Go to Profile',
        () => context.go(AppShellRoutes.profile),
      ),
      CreateRideFailureKind.offline => ('You are offline', 'Retry', onRetry),
      CreateRideFailureKind.generic => (
        'Could not publish ride',
        'Try again',
        onRetry,
      ),
    };

    return ErrorState(
      title: title,
      message: failure.message,
      actionLabel: actionLabel,
      onRetry: onAction,
    );
  }
}

class _PriceField extends StatefulWidget {
  const _PriceField({required this.controller, required this.onChanged});

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  State<_PriceField> createState() => _PriceFieldState();
}

class _PriceFieldState extends State<_PriceField> {
  final _focusNode = FocusNode();

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    final priceStyle = StitchText.titleLg.copyWith(
      color: palette[StitchColor.primary],
    );
    return ListenableBuilder(
      listenable: _focusNode,
      builder: (context, _) => Semantics(
        label: 'Price per seat in rupees',
        textField: true,
        child: TextField(
          controller: widget.controller,
          focusNode: _focusNode,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: TextInputAction.done,
          onChanged: widget.onChanged,
          style: priceStyle,
          decoration: InputDecoration(
            prefixText: '₹',
            prefixStyle: priceStyle,
            hintText: '0',
            border: InputBorder.none,
            isDense: true,
            suffixIconConstraints: const BoxConstraints.tightFor(
              width: StitchSpace.touchTarget,
              height: StitchSpace.touchTarget,
            ),
            suffixIcon: _focusNode.hasFocus
                ? IconButton(
                    tooltip: 'Done',
                    color: palette[StitchColor.primary],
                    onPressed: _focusNode.unfocus,
                    icon: const Icon(Icons.check_rounded),
                  )
                : null,
          ),
        ),
      ),
    );
  }
}
