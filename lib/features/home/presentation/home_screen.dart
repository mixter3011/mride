import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:mride/features/home/presentation/bloc/home_cubit.dart';
import 'package:mride/features/home/presentation/bloc/home_state.dart';
import 'package:mride/features/home/presentation/bloc/toggle_cubit.dart';
import 'package:mride/features/home/presentation/components/home_top_bar.dart';
import 'package:mride/features/home/presentation/components/nearby_rides_sheet.dart';
import 'package:mride/features/home/presentation/components/ride_search_bar.dart';
import 'package:mride/features/home/presentation/home_car_markers.dart';
import 'package:mride/features/home/presentation/home_ride_items.dart';
import 'package:mride/features/location_search/domain/place_item.dart';
import 'package:mride/features/rides/presentation/components/ride_offer_form.dart';
import 'package:mride/shared/navigation/app_shell.dart';
import 'package:mride/shared/router/app_router.dart';
import 'package:mride/shared/themes/shad_theme.dart';
import 'package:mride/shared/widgets/stitch_components.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _topBarHeight =
      StitchSpace.sm + StitchSpace.touchTarget + 2 * StitchSpace.xs;

  final GlobalKey<RideSearchBarState> _searchBarKey =
      GlobalKey<RideSearchBarState>();
  final HomeCarMarkerRenderer _markerRenderer = HomeCarMarkerRenderer();

  double _sheetExtent = 0.36;
  Set<Marker> _carMarkers = const {};
  List<CarMarkerSpec> _markerSpecs = const [];
  List<LatLng> _offerPreviewPoints = const [];
  bool _offerPreviewIsFallback = false;
  String _lastMarkerSignature = '';
  Timer? _pulseTimer;
  Timer? _ridesPoll;
  int _pulseStep = 0;

  @override
  void initState() {
    super.initState();
    final homeCubit = BlocProvider.of<HomeCubit>(context);
    if (homeCubit.state is HomeInitial) {
      homeCubit.loadUserProfile();
    }
    _ridesPoll = Timer.periodic(const Duration(seconds: 30), (_) {
      final lifecycle = WidgetsBinding.instance.lifecycleState;
      if (mounted &&
          (lifecycle == null || lifecycle == AppLifecycleState.resumed) &&
          ModalRoute.of(context)?.isCurrent != false &&
          AppMenuScope.visibleOf(context)) {
        unawaited(homeCubit.refreshRides());
      }
    });
  }

  @override
  void dispose() {
    _pulseTimer?.cancel();
    _ridesPoll?.cancel();
    _markerRenderer.clearCache();
    super.dispose();
  }

  void _syncPulseTimer({required bool shouldPulse}) {
    if (!shouldPulse) {
      _pulseTimer?.cancel();
      _pulseTimer = null;
      return;
    }
    _pulseTimer ??= Timer.periodic(const Duration(milliseconds: 700), (_) {
      if (!mounted) return;
      setState(() => _pulseStep = (_pulseStep + 1) % 4);
    });
  }

  void _scheduleCarMarkerSync(
    BuildContext context,
    HomeLoaded? loaded,
    List<HomeRideItem> items,
  ) {
    if (loaded == null) {
      _syncPulseTimer(shouldPulse: false);
      return;
    }
    final palette = StitchPalette.of(context);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final specs = buildCarMarkerSpecs(
      items: items,
      selectedRideId: loaded.selectedRideId,
      animationsDisabled: disableAnimations,
    );
    final signature = [
      palette.brightness.name,
      dpr,
      loaded.selectedRideId,
      disableAnimations,
      for (final s in specs)
        '${s.rideId}:${s.position}:${s.headingDeg}:${s.timeChipLabel}:${s.isOwn}:${s.isSelected}',
    ].join('|');

    _syncPulseTimer(
      shouldPulse: !disableAnimations && specs.any((s) => s.isAnimated),
    );

    if (signature == _lastMarkerSignature) return;
    _lastMarkerSignature = signature;
    _markerSpecs = specs;

    unawaited(
      _markerRenderer
          .buildMarkers(
            specs: specs,
            palette: palette,
            pixelRatio: dpr,
            onRideTap: (rideId) {
              if (!mounted) return;
              context.read<HomeCubit>().selectRide(rideId, panCamera: true);
            },
          )
          .then((markers) {
            if (mounted && _lastMarkerSignature == signature) {
              setState(() => _carMarkers = markers);
            }
          }),
    );
  }

  void _handleFieldsFilled() {
    _searchBarKey.currentState?.performSearch();
  }

  void _handleTextSearch(String from, String to) {
    context.read<HomeCubit>().searchRidesByText(from, to);
  }

  Future<void> _openLocationSearch(
    LocationField field,
    HomeLoaded? loaded,
  ) async {
    final bar = _searchBarKey.currentState;
    final pickupText = bar?.pickupText ?? loaded?.pickupLabel ?? '';
    final destText = bar?.destinationText ?? '';

    final result = await context.push<LocationSearchResult>(
      AppRouter.locationSearch,
      extra: LocationSearchArgs(
        initialField: field,
        initialPickup: pickupText.isEmpty
            ? null
            : PlaceItem(
                label: pickupText,
                address: pickupText,
                latitude: loaded?.userLocation.latitude,
                longitude: loaded?.userLocation.longitude,
                source: PlaceSource.currentLocation,
              ),
        initialDestination: destText.isEmpty
            ? null
            : PlaceItem(
                label: destText,
                address: destText,
                source: PlaceSource.recent,
              ),
        biasCenter: loaded?.userLocation,
      ),
    );
    if (!mounted || result == null) return;

    _searchBarKey.currentState?.setRouteText(
      pickup: result.pickup.displayTitle,
      destination: result.destination.displayTitle,
    );
    _handleTextSearch(
      result.pickup.searchQueryText.split(',').first.trim(),
      result.destination.searchQueryText.split(',').first.trim(),
    );
  }

  Future<void> _confirmAndJoin(HomeRideItem item) async {
    final cubit = context.read<HomeCubit>();
    final palette = StitchPalette.of(context);
    final ride = item.data.ride;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: palette[StitchColor.surfaceContainerLowest],
        title: Text(
          'Join this ride?',
          style: StitchText.titleLg.copyWith(
            color: palette[StitchColor.onSurface],
          ),
        ),
        content: Text(
          '${item.data.driver.fullName} • ${ride.fromLocation} → ${ride.toLocation}\n'
          '${formatDeparture(ride.departureTime)}'
          '${ride.price > 0 ? ' • ${formatPriceInr(ride.price)} per seat' : ''}',
          style: StitchText.bodyMd.copyWith(
            color: palette[StitchColor.onSurfaceVariant],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Join ride'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      final success = await cubit.joinRide(ride.id);
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            success ? 'Ride joined.' : 'Could not join this ride. Try again.',
          ),
        ),
      );
    } catch (_) {
      messenger?.showSnackBar(
        const SnackBar(
          content: Text('Could not join this ride. Check your connection.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: palette[StitchColor.background],
      body: MultiBlocListener(
        listeners: [
          BlocListener<HomeCubit, HomeState>(
            listener: (context, state) {
              if (state is HomeLoggedOut) context.go('/');
            },
          ),
          BlocListener<ToggleCubit, ToggleState>(
            listener: (context, toggleState) {
              final homeCubit = BlocProvider.of<HomeCubit>(context);
              if (toggleState is ToggleRequest) {
                homeCubit.toggleUserMarker(true);
                homeCubit.clearSearch();
                setState(() {
                  _sheetExtent = 0.36;
                  _offerPreviewPoints = const [];
                  _offerPreviewIsFallback = false;
                });
              } else if (toggleState is ToggleOffer) {
                homeCubit.toggleUserMarker(false);
                homeCubit.clearSearch();
              }
            },
          ),
        ],
        child: BlocBuilder<HomeCubit, HomeState>(
          builder: (context, state) {
            final loaded = state is HomeLoaded ? state : null;
            final failed = state is HomeError;
            final items = loaded == null
                ? const <HomeRideItem>[]
                : context.read<HomeCubit>().orderedItemsFor(loaded);
            _scheduleCarMarkerSync(context, loaded, items);

            return BlocBuilder<ToggleCubit, ToggleState>(
              builder: (context, toggle) => LayoutBuilder(
                builder: (context, constraints) {
                  final offering = toggle is ToggleOffer;
                  return Stack(
                    children: [
                      if (!failed)
                        Positioned.fill(child: _buildMap(context, loaded)),
                      if (!offering && !failed)
                        SafeArea(
                          child: Padding(
                            padding: const EdgeInsets.only(
                              top: _topBarHeight + StitchSpace.md,
                            ),
                            child: RideSearchBar(
                              key: _searchBarKey,
                              initialPickup: loaded?.pickupLabel,
                              onTextSearch: _handleTextSearch,
                              onFieldsFilled: _handleFieldsFilled,
                              onOpenLocationSearch: (field) =>
                                  _openLocationSearch(field, loaded),
                            ),
                          ),
                        ),
                      if (offering)
                        SafeArea(
                          bottom: false,
                          child: Padding(
                            padding: const EdgeInsets.only(top: _topBarHeight),
                            child: RideOfferForm(
                              onRoutePreviewChanged: (points, isFallback) {
                                if (!mounted) return;
                                setState(() {
                                  _offerPreviewPoints = points;
                                  _offerPreviewIsFallback = isFallback;
                                });
                              },
                            ),
                          ),
                        )
                      else if (failed)
                        _buildLoadError(context)
                      else
                        NotificationListener<DraggableScrollableNotification>(
                          onNotification: (notification) {
                            if ((notification.extent - _sheetExtent).abs() >
                                0.01) {
                              setState(
                                () => _sheetExtent = notification.extent,
                              );
                            }
                            return false;
                          },
                          child: _buildRequestOverlay(
                            context,
                            loaded,
                            items,
                            constraints.maxHeight,
                          ),
                        ),
                      const Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        child: SafeArea(
                          bottom: false,
                          child: Padding(
                            padding: EdgeInsets.only(top: StitchSpace.sm),
                            child: HomeTopBar(),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildLoadError(BuildContext context) {
    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(StitchSpace.lg),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: StitchSpace.authFormWidth,
            ),
            child: ErrorState(
              title: 'Could not load Home',
              message:
                  'Something went wrong loading your rides. Check your connection and try again.',
              actionLabel: 'Try again',
              onRetry: context.read<HomeCubit>().loadUserProfile,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMap(BuildContext context, HomeLoaded? loaded) {
    final palette = StitchPalette.of(context);
    if (loaded == null) {
      return ColoredBox(
        color: palette[StitchColor.surfaceContainer],
        child: const Center(child: CircularProgressIndicator()),
      );
    }

    final mergedMarkers = <Marker>{...loaded.markers, ..._carMarkers};
    final pulseCircles = buildIdlePulseCircles(
      specs: _markerSpecs,
      palette: palette,
      pulseStep: _pulseStep,
    );
    final mergedPolylines = <Polyline>{
      ...loaded.polylines,
      if (loaded.selectedRoutePoints.length >= 2)
        Polyline(
          polylineId: const PolylineId('selected_ride_route'),
          points: loaded.selectedRoutePoints,
          color: palette[StitchColor.primary],
          width: 4,
          startCap: Cap.roundCap,
          endCap: Cap.roundCap,
          patterns: loaded.selectedRouteIsFallback
              ? [PatternItem.dash(16), PatternItem.gap(10)]
              : const [],
        ),
      if (_offerPreviewPoints.length >= 2)
        Polyline(
          polylineId: const PolylineId('offer_preview_route'),
          points: _offerPreviewPoints,
          color: palette[StitchColor.primary],
          width: 4,
          startCap: Cap.roundCap,
          endCap: Cap.roundCap,
          patterns: _offerPreviewIsFallback
              ? [PatternItem.dash(16), PatternItem.gap(10)]
              : const [],
        ),
    };

    return GoogleMap(
      initialCameraPosition: CameraPosition(
        target: loaded.userLocation,
        zoom: 14.0,
      ),
      markers: mergedMarkers,
      circles: pulseCircles,
      polylines: mergedPolylines,
      onMapCreated: (controller) =>
          context.read<HomeCubit>().setMapController(controller),
      onCameraMove: (position) =>
          context.read<HomeCubit>().onCameraMove(position),
      myLocationEnabled: true,
      myLocationButtonEnabled: false,
      zoomControlsEnabled: false,
      mapToolbarEnabled: false,
      compassEnabled: false,
    );
  }

  Widget _buildRequestOverlay(
    BuildContext context,
    HomeLoaded? loaded,
    List<HomeRideItem> items,
    double screenHeight,
  ) {
    final palette = StitchPalette.of(context);

    return Stack(
      children: [
        Positioned(
          right: StitchSpace.lg,
          bottom: screenHeight * _sheetExtent + StitchSpace.md,
          child: Semantics(
            button: true,
            label: 'Centre map on my location',
            child: Material(
              color: palette.brightness == Brightness.light
                  ? palette[StitchColor.surfaceContainerLowest]
                  : palette[StitchColor.surfaceContainer],
              elevation: 2,
              shape: const CircleBorder(),
              child: SizedBox(
                width: StitchSpace.touchTarget,
                height: StitchSpace.touchTarget,
                child: IconButton(
                  tooltip: 'Centre map on my location',
                  onPressed: loaded == null
                      ? null
                      : () => context.read<HomeCubit>().centerOnUserLocation(),
                  icon: Icon(
                    Icons.my_location_rounded,
                    size: StitchSpace.icon,
                    color: palette[StitchColor.onSurface],
                  ),
                ),
              ),
            ),
          ),
        ),
        NearbyRidesSheet(
          items: items,
          isLoading: loaded == null,
          isSearchMode: loaded?.isSearchMode ?? false,
          refreshFailed: loaded?.ridesRefreshFailed ?? false,
          isRefreshing: loaded?.isRefreshingRides ?? false,
          selectedRideId: loaded?.selectedRideId,
          onSelect: (item) =>
              context.read<HomeCubit>().selectRide(item.id, panCamera: true),
          onJoin: _confirmAndJoin,
          onDetails: (item) async {
            await context.push('/rides/${item.id}', extra: item.data);
            if (context.mounted) {
              context.read<HomeCubit>().refreshRides();
            }
          },
          onOfferRide: () => context.read<ToggleCubit>().switchToOffer(),
          onRetry: () => context.read<HomeCubit>().refreshRides(),
          onRefresh: context.read<HomeCubit>().refreshRides,
          onClearSearch: () => context.read<HomeCubit>().clearSearch(),
        ),
      ],
    );
  }
}
