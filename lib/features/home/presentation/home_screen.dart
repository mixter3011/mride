import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:mride/features/home/presentation/bloc/home_cubit.dart';
import 'package:mride/features/home/presentation/bloc/home_state.dart';
import 'package:mride/features/home/presentation/bloc/toggle_cubit.dart';
import 'package:mride/features/home/presentation/components/greeting.dart';
import 'package:mride/features/home/presentation/components/home_top_bar.dart';
import 'package:mride/features/home/presentation/components/nearby_rides_sheet.dart';
import 'package:mride/features/home/presentation/components/ride_search_bar.dart';
import 'package:mride/features/home/presentation/home_ride_items.dart';
import 'package:mride/features/rides/presentation/components/ride_offer_form.dart';
import 'package:mride/shared/themes/shad_theme.dart';
import 'package:mride/shared/widgets/stitch_components.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final GlobalKey<RideSearchBarState> _searchBarKey =
      GlobalKey<RideSearchBarState>();
  double _sheetExtent = 0.36;

  @override
  void initState() {
    super.initState();
    final homeCubit = BlocProvider.of<HomeCubit>(context);
    if (homeCubit.state is! HomeLoaded) {
      homeCubit.loadUserProfile();
    }
    BlocProvider.of<ToggleCubit>(context).switchToRequest();
  }

  void _handleFieldsFilled() {
    _searchBarKey.currentState?.performSearch();
  }

  void _handleTextSearch(String from, String to) {
    context.read<HomeCubit>().searchRidesByText(from, to);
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
              } else if (toggleState is ToggleOffer) {
                homeCubit.toggleUserMarker(false);
                homeCubit.clearSearch();
              }
            },
          ),
        ],
        child: BlocBuilder<HomeCubit, HomeState>(
          builder: (context, state) {
            if (state is HomeError) {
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
                        onRetry: () =>
                            context.read<HomeCubit>().loadUserProfile(),
                      ),
                    ),
                  ),
                ),
              );
            }

            final loaded = state is HomeLoaded ? state : null;
            return NotificationListener<DraggableScrollableNotification>(
              onNotification: (n) {
                if ((n.extent - _sheetExtent).abs() > 0.01) {
                  setState(() => _sheetExtent = n.extent);
                }
                return false;
              },
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return Stack(
                    children: [
                      Positioned.fill(child: _buildMap(context, loaded)),
                      SafeArea(
                        child: Column(
                          children: [
                            const SizedBox(height: StitchSpace.sm),
                            const HomeTopBar(),
                            BlocBuilder<ToggleCubit, ToggleState>(
                              builder: (context, toggle) {
                                if (toggle is ToggleOffer ||
                                    toggle is ToggleOfferClosing) {
                                  return const SizedBox.shrink();
                                }
                                return Padding(
                                  padding: const EdgeInsets.only(
                                    top: StitchSpace.md,
                                  ),
                                  child: RideSearchBar(
                                    key: _searchBarKey,
                                    initialPickup: loaded?.pickupLabel,
                                    onTextSearch: _handleTextSearch,
                                    onFieldsFilled: _handleFieldsFilled,
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      BlocBuilder<ToggleCubit, ToggleState>(
                        builder: (context, toggle) {
                          if (toggle is ToggleOffer) {
                            return const RideOfferForm(shouldClose: false);
                          }
                          if (toggle is ToggleOfferClosing) {
                            return const RideOfferForm(shouldClose: true);
                          }
                          return _buildRequestOverlay(
                            context,
                            loaded,
                            constraints.maxHeight,
                          );
                        },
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

  Widget _buildMap(BuildContext context, HomeLoaded? loaded) {
    final palette = StitchPalette.of(context);
    if (loaded == null) {
      return ColoredBox(
        color: palette[StitchColor.surfaceContainer],
        child: const Center(child: CircularProgressIndicator()),
      );
    }
    return GoogleMap(
      initialCameraPosition: CameraPosition(
        target: loaded.userLocation,
        zoom: 14.0,
      ),
      markers: loaded.markers,
      polylines: loaded.polylines,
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
    double screenHeight,
  ) {
    final palette = StitchPalette.of(context);
    final items = loaded == null
        ? const <HomeRideItem>[]
        : buildHomeRideItems(
            nearby: loaded.nearbyRides,
            mine: loaded.joinedRides,
            currentUserId: loaded.currentUserId,
            searchResults: loaded.searchResults,
            isSearchMode: loaded.isSearchMode,
          );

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
          selectedRideId: loaded?.selectedRideId,
          onSelect: (item) => context.read<HomeCubit>().selectRide(item.id),
          onJoin: _confirmAndJoin,
          onDetails: (item) =>
              showHomeRideDetails(context, item.data, isJoined: item.isOwn),
          onOfferRide: () => context.read<ToggleCubit>().switchToOffer(),
          onRetry: () => context.read<HomeCubit>().refreshRides(),
          onClearSearch: () => context.read<HomeCubit>().clearSearch(),
        ),
      ],
    );
  }
}
