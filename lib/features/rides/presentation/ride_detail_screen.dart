import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:mride/features/rides/presentation/bloc/ride_detail_cubit.dart';
import 'package:mride/shared/navigation/app_shell.dart';
import 'package:mride/shared/themes/shad_theme.dart';
import 'package:mride/shared/widgets/stitch_components.dart';

typedef RideDetailMapBuilder =
    Widget Function(BuildContext context, RideDetailLoaded state);

class RideDetailScreen extends StatefulWidget {
  const RideDetailScreen({super.key, required this.rideId, this.mapBuilder});

  final int rideId;
  final RideDetailMapBuilder? mapBuilder;

  @override
  State<RideDetailScreen> createState() => _RideDetailScreenState();
}

class _RideDetailScreenState extends State<RideDetailScreen> {
  GoogleMapController? _mapController;

  @override
  void dispose() {
    _mapController?.dispose();
    super.dispose();
  }

  void _fitCameraToRoute(RideDetailLoaded state) {
    final controller = _mapController;
    if (controller == null) return;
    final ride = state.rideData.ride;
    final points = state.routePoints.length >= 2
        ? state.routePoints
        : <LatLng>[
            LatLng(ride.fromLatitude, ride.fromLongitude),
            LatLng(ride.toLatitude, ride.toLongitude),
          ];
    if (points.isEmpty) return;

    var minLat = points.first.latitude;
    var maxLat = points.first.latitude;
    var minLng = points.first.longitude;
    var maxLng = points.first.longitude;
    for (final p in points) {
      minLat = math.min(minLat, p.latitude);
      maxLat = math.max(maxLat, p.latitude);
      minLng = math.min(minLng, p.longitude);
      maxLng = math.max(maxLng, p.longitude);
    }

    if ((maxLat - minLat).abs() < 0.0005 && (maxLng - minLng).abs() < 0.0005) {
      controller.animateCamera(CameraUpdate.newLatLngZoom(points.first, 14));
      return;
    }

    final bounds = LatLngBounds(
      southwest: LatLng(minLat, minLng),
      northeast: LatLng(maxLat, maxLng),
    );
    controller.animateCamera(CameraUpdate.newLatLngBounds(bounds, 48));
  }

  void _handleBack(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppShellRoutes.rides);
    }
  }

  void _openChat(BuildContext context, int rideId) {
    context.push('/chat/$rideId');
  }

  Future<void> _confirmJoin(
    BuildContext context,
    RideDetailLoaded loaded,
  ) async {
    final ride = loaded.rideData.ride;
    final confirmed = await _showConfirmDialog(
      context: context,
      title: 'Join this ride?',
      message: ride.price > 0
          ? 'Reserve 1 seat on ${ride.fromLocation} → ${ride.toLocation} for ${_formatInr(ride.price)} per seat.'
          : 'Reserve 1 seat on ${ride.fromLocation} → ${ride.toLocation}.',
      cancelLabel: 'Not now',
      confirmLabel: 'Join ride',
      destructive: false,
    );
    if (confirmed == true && context.mounted) {
      await context.read<RideDetailCubit>().joinRide();
    }
  }

  Future<void> _confirmLeave(
    BuildContext context,
    RideDetailLoaded loaded,
  ) async {
    final ride = loaded.rideData.ride;
    final driverName = loaded.rideData.driver.fullName.trim();
    final who = driverName.isEmpty ? 'The driver' : driverName;
    final confirmed = await _showConfirmDialog(
      context: context,
      title: 'Leave this ride?',
      message:
          '$who will be notified that your seat on ${ride.fromLocation} → ${ride.toLocation} is available again.',
      cancelLabel: 'Keep seat',
      confirmLabel: 'Leave ride',
      destructive: true,
    );
    if (confirmed == true && context.mounted) {
      await context.read<RideDetailCubit>().leaveRide();
    }
  }

  Future<void> _confirmCancel(
    BuildContext context,
    RideDetailLoaded loaded,
  ) async {
    final ride = loaded.rideData.ride;
    final confirmed = await _showConfirmDialog(
      context: context,
      title: 'Cancel this ride?',
      message:
          'Cancelling ${ride.fromLocation} → ${ride.toLocation} will notify any joined passengers.',
      cancelLabel: 'Keep ride',
      confirmLabel: 'Cancel ride',
      destructive: true,
    );
    if (confirmed == true && context.mounted) {
      await context.read<RideDetailCubit>().cancelRide();
    }
  }

  Future<bool?> _showConfirmDialog({
    required BuildContext context,
    required String title,
    required String message,
    required String cancelLabel,
    required String confirmLabel,
    required bool destructive,
  }) {
    final palette = StitchPalette.of(context);
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: palette.brightness == Brightness.light
            ? palette[StitchColor.surfaceContainerLowest]
            : palette[StitchColor.surfaceContainer],
        shape: RoundedRectangleBorder(
          borderRadius: StitchRadius.lg,
          side: BorderSide(color: palette[StitchColor.outlineVariant]),
        ),
        title: Text(
          title,
          style: StitchText.titleLg.copyWith(
            color: palette[StitchColor.onSurface],
          ),
        ),
        content: Text(
          message,
          style: StitchText.bodyMd.copyWith(
            color: palette[StitchColor.onSurfaceVariant],
          ),
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(
              minimumSize: const Size(
                StitchSpace.touchTarget,
                StitchSpace.touchTarget,
              ),
              foregroundColor: palette[StitchColor.primary],
              textStyle: StitchText.labelLg,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(cancelLabel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size(
                StitchSpace.touchTarget,
                StitchSpace.touchTarget,
              ),
              backgroundColor: destructive
                  ? palette[StitchColor.error]
                  : palette[StitchColor.primary],
              foregroundColor: destructive
                  ? palette[StitchColor.onError]
                  : palette[StitchColor.onPrimary],
              shape: const RoundedRectangleBorder(
                borderRadius: StitchRadius.md,
              ),
              textStyle: StitchText.labelLg,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);

    return BlocConsumer<RideDetailCubit, RideDetailState>(
      listenWhen: (previous, current) {
        if (current is! RideDetailLoaded) return false;
        final prevMsg = previous is RideDetailLoaded
            ? previous.actionMessage
            : null;
        final prevRouteLen = previous is RideDetailLoaded
            ? previous.routePoints.length
            : 0;
        return (current.actionMessage != null &&
                current.actionMessage != prevMsg) ||
            (current.routePoints.length >= 2 && prevRouteLen < 2);
      },
      listener: (context, state) {
        if (state is! RideDetailLoaded) return;
        if (state.routePoints.length >= 2) {
          _fitCameraToRoute(state);
        }
        if (state.actionMessage != null) {
          ScaffoldMessenger.maybeOf(
            context,
          )?.showSnackBar(SnackBar(content: Text(state.actionMessage!)));
        }
      },
      builder: (context, state) {
        if (state is RideDetailLoading) {
          return Scaffold(
            backgroundColor: palette[StitchColor.surface],
            body: _RideDetailSkeleton(onBack: () => _handleBack(context)),
          );
        }

        if (state is RideDetailNotFound) {
          return Scaffold(
            backgroundColor: palette[StitchColor.surface],
            appBar: AppBar(
              backgroundColor: palette[StitchColor.surface],
              elevation: 0,
              leading: IconButton(
                tooltip: 'Go back',
                onPressed: () => _handleBack(context),
                icon: Icon(
                  Icons.arrow_back_rounded,
                  color: palette[StitchColor.onSurface],
                ),
              ),
              title: Text(
                'Ride #${state.rideId}',
                style: StitchText.titleLg.copyWith(
                  color: palette[StitchColor.onSurface],
                ),
              ),
            ),
            body: SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(StitchSpace.lg),
                  child: EmptyState(
                    title: 'Ride not found',
                    message:
                        'Ride #${state.rideId} is no longer available or you do not have access to view it.',
                    actionLabel: 'Go to My Rides',
                    onAction: () => context.go(AppShellRoutes.rides),
                    illustration: Icon(
                      Icons.directions_car_rounded,
                      size: StitchSpace.xxl,
                      color: palette[StitchColor.primary],
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        if (state is RideDetailError) {
          return Scaffold(
            backgroundColor: palette[StitchColor.surface],
            appBar: AppBar(
              backgroundColor: palette[StitchColor.surface],
              elevation: 0,
              leading: IconButton(
                tooltip: 'Go back',
                onPressed: () => _handleBack(context),
                icon: Icon(
                  Icons.arrow_back_rounded,
                  color: palette[StitchColor.onSurface],
                ),
              ),
              title: Text(
                'Ride #${widget.rideId}',
                style: StitchText.titleLg.copyWith(
                  color: palette[StitchColor.onSurface],
                ),
              ),
            ),
            body: SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(StitchSpace.lg),
                  child: ErrorState(
                    title: 'Could not load ride',
                    message: state.message,
                    actionLabel: 'Retry',
                    onRetry: () => context.read<RideDetailCubit>().load(
                      preferNetwork: true,
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        final loaded = state as RideDetailLoaded;
        return Scaffold(
          backgroundColor: palette[StitchColor.surface],
          body: Column(
            children: [
              _buildMapHeader(context, loaded),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () =>
                      context.read<RideDetailCubit>().load(preferNetwork: true),
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(StitchSpace.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _RouteSummarySection(loaded: loaded),
                        const SizedBox(height: StitchSpace.lg),
                        _VehicleCard(loaded: loaded),
                        const SizedBox(height: StitchSpace.lg),
                        _ParticipantsSection(
                          loaded: loaded,
                          onOpenChat: () =>
                              _openChat(context, loaded.rideData.ride.id),
                        ),
                        if (loaded.isTerminal) ...[
                          const SizedBox(height: StitchSpace.lg),
                          _TerminalStatusNotice(variant: loaded.variant),
                        ],
                        if (loaded.actionError != null) ...[
                          const SizedBox(height: StitchSpace.lg),
                          _ActionErrorBanner(message: loaded.actionError!),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              _BottomActionBar(
                loaded: loaded,
                onJoin: () => _confirmJoin(context, loaded),
                onLeave: () => _confirmLeave(context, loaded),
                onStart: () => context.read<RideDetailCubit>().startRide(),
                onComplete: () =>
                    context.read<RideDetailCubit>().completeRide(),
                onCancel: () => _confirmCancel(context, loaded),
                onOpenChat: () => _openChat(context, loaded.rideData.ride.id),
                onBackToRides: () => context.go(AppShellRoutes.rides),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMapHeader(BuildContext context, RideDetailLoaded loaded) {
    final palette = StitchPalette.of(context);
    final ride = loaded.rideData.ride;
    final topInset = MediaQuery.paddingOf(context).top;

    return SizedBox(
      height: 192 + topInset,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(
            color: palette.brightness == Brightness.light
                ? palette[StitchColor.surfaceContainer]
                : palette[StitchColor.surfaceContainerLow],
            child: widget.mapBuilder != null
                ? widget.mapBuilder!(context, loaded)
                : _buildGoogleMap(context, loaded),
          ),
          Positioned(
            top: topInset + StitchSpace.md,
            left: StitchSpace.lg,
            right: StitchSpace.lg,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Semantics(
                  button: true,
                  label: 'Go back',
                  child: Material(
                    color: palette.brightness == Brightness.light
                        ? palette[StitchColor.surfaceContainerLowest]
                        : palette[StitchColor.surfaceContainer],
                    elevation: 2,
                    shape: CircleBorder(
                      side: BorderSide(
                        color: palette[StitchColor.outlineVariant],
                      ),
                    ),
                    child: SizedBox(
                      width: StitchSpace.touchTarget,
                      height: StitchSpace.touchTarget,
                      child: IconButton(
                        tooltip: 'Go back',
                        onPressed: () => _handleBack(context),
                        icon: Icon(
                          Icons.arrow_back_rounded,
                          size: StitchSpace.icon,
                          color: palette[StitchColor.onSurface],
                        ),
                      ),
                    ),
                  ),
                ),
                _rideStatusChip(ride.status, loaded.variant),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGoogleMap(BuildContext context, RideDetailLoaded loaded) {
    final palette = StitchPalette.of(context);
    final ride = loaded.rideData.ride;
    final origin = LatLng(ride.fromLatitude, ride.fromLongitude);
    final dest = LatLng(ride.toLatitude, ride.toLongitude);

    final markers = <Marker>{
      Marker(
        markerId: const MarkerId('ride_origin'),
        position: origin,
        infoWindow: InfoWindow(title: ride.fromLocation),
      ),
      Marker(
        markerId: const MarkerId('ride_destination'),
        position: dest,
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
        infoWindow: InfoWindow(title: ride.toLocation),
      ),
    };

    final polylines = <Polyline>{
      if (loaded.routePoints.length >= 2)
        Polyline(
          polylineId: const PolylineId('ride_detail_route'),
          points: loaded.routePoints,
          color: palette[StitchColor.primary],
          width: 4,
          startCap: Cap.roundCap,
          endCap: Cap.roundCap,
          patterns: loaded.routeIsFallback
              ? [PatternItem.dash(16), PatternItem.gap(10)]
              : const [],
        ),
    };

    return GoogleMap(
      initialCameraPosition: CameraPosition(target: origin, zoom: 12),
      markers: markers,
      polylines: polylines,
      myLocationButtonEnabled: false,
      zoomControlsEnabled: false,
      mapToolbarEnabled: false,
      compassEnabled: false,
      onMapCreated: (controller) {
        _mapController = controller;
        _fitCameraToRoute(loaded);
      },
    );
  }
}

class _RouteSummarySection extends StatelessWidget {
  const _RouteSummarySection({required this.loaded});

  final RideDetailLoaded loaded;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    final ride = loaded.rideData.ride;
    final available = loaded.rideData.availableSeats;
    final parts = <String>[
      _formatRideDeparture(ride.departureTime),
      if (loaded.rideData.distanceM != null && loaded.rideData.distanceM! > 0)
        '${(loaded.rideData.distanceM! / 1000).toStringAsFixed(1)} km',
      if (!loaded.isTerminal)
        available <= 0
            ? 'Ride full'
            : '$available ${available == 1 ? 'seat' : 'seats'} left',
    ];

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${ride.fromLocation} → ${ride.toLocation}',
                style: StitchText.headlineMd.copyWith(
                  color: palette[StitchColor.onSurface],
                ),
              ),
              const SizedBox(height: StitchSpace.xs),
              Text(
                parts.join(' • '),
                style: StitchText.bodyMd.copyWith(
                  color: palette[StitchColor.onSurfaceVariant],
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
        if (ride.price > 0) ...[
          const SizedBox(width: StitchSpace.md),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                _formatInr(ride.price),
                style: StitchText.headlineMd.copyWith(
                  color: palette[StitchColor.primary],
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              Text(
                'per seat',
                style: StitchText.caption.copyWith(
                  color: palette[StitchColor.onSurfaceVariant],
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _VehicleCard extends StatelessWidget {
  const _VehicleCard({required this.loaded});

  final RideDetailLoaded loaded;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    final vehicleModel = loaded.displayVehicleModel.trim();
    final plate = loaded.displayPlate;

    return Container(
      padding: const EdgeInsets.all(StitchSpace.md),
      decoration: BoxDecoration(
        color: palette.brightness == Brightness.light
            ? palette[StitchColor.surfaceContainerLowest]
            : palette[StitchColor.surfaceContainer],
        borderRadius: StitchRadius.md,
        border: Border.all(
          color: palette[StitchColor.outlineVariant].withValues(alpha: 0.6),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: palette.brightness == Brightness.light
                  ? palette[StitchColor.surfaceContainerLow]
                  : palette[StitchColor.surfaceContainerHigh],
              borderRadius: StitchRadius.md,
            ),
            child: Icon(
              Icons.directions_car_rounded,
              size: StitchSpace.icon,
              color: palette[StitchColor.primary],
            ),
          ),
          const SizedBox(width: StitchSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  vehicleModel.isEmpty ? 'Campus vehicle' : vehicleModel,
                  style: StitchText.titleMd.copyWith(
                    color: palette[StitchColor.onSurface],
                  ),
                ),
                if (plate != null) ...[
                  const SizedBox(height: StitchSpace.xs / 2),
                  Text(
                    plate,
                    style: StitchText.monoMd.copyWith(
                      color: palette[StitchColor.onSurfaceVariant],
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (loaded.showVerifiedDriver) ...[
            const SizedBox(width: StitchSpace.sm),
            const StatusChip(
              label: 'Verified driver',
              tone: StatusTone.success,
              icon: Icons.verified_rounded,
            ),
          ],
        ],
      ),
    );
  }
}

class _ParticipantsSection extends StatelessWidget {
  const _ParticipantsSection({required this.loaded, required this.onOpenChat});

  final RideDetailLoaded loaded;
  final VoidCallback onOpenChat;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    final driver = loaded.rideData.driver;
    final passengers = loaded.rideData.joinedUsers;
    final openSeats = loaded.rideData.availableSeats;
    final canMessageDriver =
        loaded.isParticipant && !loaded.wasCancelledByDriver;
    final dividerColor = palette[StitchColor.outlineVariant].withValues(
      alpha: 0.5,
    );

    final rows = <Widget>[
      Padding(
        padding: const EdgeInsets.all(StitchSpace.md),
        child: Row(
          children: [
            AppAvatar(
              name: driver.fullName,
              avatarUrl: driver.avatarUrl,
              size: StitchSpace.touchTarget,
            ),
            const SizedBox(width: StitchSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          driver.fullName.trim().isEmpty
                              ? 'Campus driver'
                              : driver.fullName,
                          style: StitchText.titleMd.copyWith(
                            color: palette[StitchColor.onSurface],
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (loaded.showVerifiedDriver) ...[
                        const SizedBox(width: StitchSpace.xs),
                        Semantics(
                          label: 'Verified driver',
                          child: Icon(
                            Icons.verified_rounded,
                            size: StitchSpace.lg,
                            color: palette[StitchColor.success],
                          ),
                        ),
                      ],
                    ],
                  ),
                  Text(
                    loaded.variant == RideDetailVariant.driver
                        ? 'You • Driver'
                        : 'Driver',
                    style: StitchText.bodyMd.copyWith(
                      color: palette[StitchColor.onSurfaceVariant],
                    ),
                  ),
                ],
              ),
            ),
            if (canMessageDriver)
              Semantics(
                button: true,
                label: 'Message driver in ride chat',
                child: Material(
                  color: palette.brightness == Brightness.light
                      ? palette[StitchColor.surfaceContainerLow]
                      : palette[StitchColor.surfaceContainerHigh],
                  shape: const CircleBorder(),
                  child: SizedBox(
                    width: StitchSpace.touchTarget,
                    height: StitchSpace.touchTarget,
                    child: IconButton(
                      tooltip: 'Open ride chat',
                      onPressed: onOpenChat,
                      icon: Icon(
                        Icons.chat_bubble_rounded,
                        size: StitchSpace.icon,
                        color: palette[StitchColor.primary],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      for (final passenger in passengers)
        Padding(
          padding: const EdgeInsets.all(StitchSpace.md),
          child: Row(
            children: [
              AppAvatar(
                name: passenger.fullName,
                avatarUrl: passenger.avatarUrl,
                size: 40,
              ),
              const SizedBox(width: StitchSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      passenger.fullName.trim().isEmpty
                          ? 'Co-traveller'
                          : passenger.fullName,
                      style: StitchText.titleMd.copyWith(
                        color: palette[StitchColor.onSurface],
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      passenger.id.toString() == loaded.currentUserId
                          ? 'You • Joined'
                          : 'Joined',
                      style: StitchText.bodyMd.copyWith(
                        color: palette[StitchColor.onSurfaceVariant],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      if (!loaded.isTerminal && openSeats > 0)
        Padding(
          padding: const EdgeInsets.all(StitchSpace.md),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: palette[StitchColor.outline],
                    style: BorderStyle.solid,
                  ),
                ),
                child: Icon(
                  Icons.person_add_rounded,
                  size: StitchSpace.icon,
                  color: palette[StitchColor.outline],
                ),
              ),
              const SizedBox(width: StitchSpace.md),
              Expanded(
                child: Text(
                  '$openSeats ${openSeats == 1 ? 'seat' : 'seats'} available',
                  style: StitchText.bodyMd.copyWith(
                    color: palette[StitchColor.onSurfaceVariant],
                  ),
                ),
              ),
            ],
          ),
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Driver & co-travellers',
          style: StitchText.labelMd.copyWith(
            color: palette[StitchColor.onSurfaceVariant],
          ),
        ),
        const SizedBox(height: StitchSpace.sm),
        Container(
          decoration: BoxDecoration(
            color: palette.brightness == Brightness.light
                ? palette[StitchColor.surfaceContainerLowest]
                : palette[StitchColor.surfaceContainer],
            borderRadius: StitchRadius.md,
            border: Border.all(
              color: palette[StitchColor.outlineVariant].withValues(alpha: 0.6),
            ),
          ),
          child: Column(
            children: [
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0)
                  Divider(height: 1, thickness: 1, color: dividerColor),
                rows[i],
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _TerminalStatusNotice extends StatelessWidget {
  const _TerminalStatusNotice({required this.variant});

  final RideDetailVariant variant;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    final (icon, message) = switch (variant) {
      RideDetailVariant.completed => (
        Icons.check_circle_outline_rounded,
        'This ride has been completed. Seat bookings are closed.',
      ),
      RideDetailVariant.cancelled => (
        Icons.cancel_outlined,
        'This ride was cancelled. Seat bookings are closed.',
      ),
      RideDetailVariant.expired => (
        Icons.history_rounded,
        'This ride has expired. Seat bookings are closed.',
      ),
      _ => (Icons.info_outline_rounded, 'This ride is read-only.'),
    };

    return Container(
      padding: const EdgeInsets.all(StitchSpace.md),
      decoration: BoxDecoration(
        color: palette[StitchColor.surfaceContainerLow],
        borderRadius: StitchRadius.md,
        border: Border.all(
          color: palette[StitchColor.outlineVariant].withValues(alpha: 0.6),
        ),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            size: StitchSpace.icon,
            color: palette[StitchColor.onSurfaceVariant],
          ),
          const SizedBox(width: StitchSpace.sm),
          Expanded(
            child: Text(
              message,
              style: StitchText.bodyMd.copyWith(
                color: palette[StitchColor.onSurfaceVariant],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionErrorBanner extends StatelessWidget {
  const _ActionErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(StitchSpace.md),
        decoration: BoxDecoration(
          color: palette[StitchColor.errorContainer],
          borderRadius: StitchRadius.md,
        ),
        child: Row(
          children: [
            Icon(
              Icons.error_outline_rounded,
              size: StitchSpace.icon,
              color: palette[StitchColor.onErrorContainer],
            ),
            const SizedBox(width: StitchSpace.sm),
            Expanded(
              child: Text(
                message,
                style: StitchText.bodyMd.copyWith(
                  color: palette[StitchColor.onErrorContainer],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BottomActionBar extends StatelessWidget {
  const _BottomActionBar({
    required this.loaded,
    required this.onJoin,
    required this.onLeave,
    required this.onStart,
    required this.onComplete,
    required this.onCancel,
    required this.onOpenChat,
    required this.onBackToRides,
  });

  final RideDetailLoaded loaded;
  final VoidCallback onJoin;
  final VoidCallback onLeave;
  final VoidCallback onStart;
  final VoidCallback onComplete;
  final VoidCallback onCancel;
  final VoidCallback onOpenChat;
  final VoidCallback onBackToRides;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    final busy = loaded.isBusy;
    final rideStatus = loaded.rideData.ride.status.toLowerCase();

    Widget content;
    switch (loaded.variant) {
      case RideDetailVariant.notJoined:
        content = SizedBox(
          width: double.infinity,
          child: AppButton(
            label: busy ? 'Joining...' : 'Join ride',
            onPressed: busy ? null : onJoin,
          ),
        );
      case RideDetailVariant.joined:
        content = Row(
          children: [
            FilledButton(
              onPressed: busy ? null : onLeave,
              style: FilledButton.styleFrom(
                backgroundColor: palette[StitchColor.errorContainer],
                foregroundColor: palette[StitchColor.onErrorContainer],
                minimumSize: const Size(
                  StitchSpace.touchTarget,
                  StitchSpace.touchTarget,
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: StitchSpace.lg,
                  vertical: StitchSpace.md,
                ),
                shape: const RoundedRectangleBorder(
                  borderRadius: StitchRadius.md,
                ),
                textStyle: StitchText.labelLg,
              ),
              child: Text(busy ? 'Leaving...' : 'Leave ride'),
            ),
            const SizedBox(width: StitchSpace.sm),
            Expanded(
              child: AppButton(
                label: 'Open ride chat',
                onPressed: busy ? null : onOpenChat,
              ),
            ),
          ],
        );
      case RideDetailVariant.driver:
        final isStarted = rideStatus == 'started';
        content = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                FilledButton(
                  onPressed: busy ? null : onCancel,
                  style: FilledButton.styleFrom(
                    backgroundColor: palette[StitchColor.errorContainer],
                    foregroundColor: palette[StitchColor.onErrorContainer],
                    minimumSize: const Size(
                      StitchSpace.touchTarget,
                      StitchSpace.touchTarget,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: StitchSpace.lg,
                      vertical: StitchSpace.md,
                    ),
                    shape: const RoundedRectangleBorder(
                      borderRadius: StitchRadius.md,
                    ),
                    textStyle: StitchText.labelLg,
                  ),
                  child: const Text('Cancel ride'),
                ),
                const SizedBox(width: StitchSpace.sm),
                Expanded(
                  child: AppButton(
                    label: isStarted
                        ? (busy ? 'Completing...' : 'Complete ride')
                        : (busy ? 'Starting...' : 'Start ride'),
                    onPressed: busy ? null : (isStarted ? onComplete : onStart),
                  ),
                ),
              ],
            ),
            const SizedBox(height: StitchSpace.sm),
            AppButton(
              label: 'Open ride chat',
              secondary: true,
              onPressed: busy ? null : onOpenChat,
            ),
          ],
        );
      case RideDetailVariant.full:
        content = const SizedBox(
          width: double.infinity,
          child: AppButton(label: 'Ride full', onPressed: null),
        );
      case RideDetailVariant.completed:
      case RideDetailVariant.cancelled:
      case RideDetailVariant.expired:
        content = SizedBox(
          width: double.infinity,
          child: loaded.isParticipant && !loaded.wasCancelledByDriver
              ? AppButton(
                  label: 'Open ride chat',
                  secondary: true,
                  onPressed: onOpenChat,
                )
              : AppButton(
                  label: 'Go to My Rides',
                  secondary: true,
                  onPressed: onBackToRides,
                ),
        );
    }

    return Container(
      decoration: BoxDecoration(
        color: palette.brightness == Brightness.light
            ? palette[StitchColor.surfaceContainerLowest]
            : palette[StitchColor.surfaceContainer],
        border: Border(
          top: BorderSide(
            color: palette[StitchColor.outlineVariant].withValues(alpha: 0.6),
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: StitchSpace.lg,
            vertical: StitchSpace.md,
          ),
          child: content,
        ),
      ),
    );
  }
}

class _RideDetailSkeleton extends StatelessWidget {
  const _RideDetailSkeleton({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    final topInset = MediaQuery.paddingOf(context).top;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Stack(
          children: [
            SkeletonBox(width: double.infinity, height: 192 + topInset),
            Positioned(
              top: topInset + StitchSpace.md,
              left: StitchSpace.lg,
              child: Material(
                color: palette.brightness == Brightness.light
                    ? palette[StitchColor.surfaceContainerLowest]
                    : palette[StitchColor.surfaceContainer],
                shape: const CircleBorder(),
                child: SizedBox(
                  width: StitchSpace.touchTarget,
                  height: StitchSpace.touchTarget,
                  child: IconButton(
                    tooltip: 'Go back',
                    onPressed: onBack,
                    icon: Icon(
                      Icons.arrow_back_rounded,
                      color: palette[StitchColor.onSurface],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.all(StitchSpace.lg),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SkeletonBox(width: 240, height: 24),
              SizedBox(height: StitchSpace.sm),
              SkeletonBox(width: 180, height: 16),
              SizedBox(height: StitchSpace.lg),
              SkeletonBox(width: double.infinity, height: 72),
              SizedBox(height: StitchSpace.lg),
              SkeletonBox(width: double.infinity, height: 132),
            ],
          ),
        ),
      ],
    );
  }
}

StatusChip _rideStatusChip(String rawStatus, RideDetailVariant variant) {
  final status = rawStatus.toLowerCase();
  if (variant == RideDetailVariant.completed || status == 'completed') {
    return const StatusChip(
      label: 'Completed',
      tone: StatusTone.success,
      icon: Icons.check_circle_outline_rounded,
    );
  }
  if (variant == RideDetailVariant.cancelled ||
      status == 'cancelled' ||
      status == 'canceled' ||
      status == 'deleted') {
    return const StatusChip(
      label: 'Cancelled',
      tone: StatusTone.error,
      icon: Icons.cancel_outlined,
    );
  }
  if (variant == RideDetailVariant.expired || status == 'expired') {
    return const StatusChip(
      label: 'Expired',
      tone: StatusTone.neutral,
      icon: Icons.history_rounded,
    );
  }
  if (status == 'started') {
    return const StatusChip(
      label: 'In progress',
      tone: StatusTone.success,
      icon: Icons.directions_car_rounded,
    );
  }
  return const StatusChip(
    label: 'Upcoming',
    tone: StatusTone.primary,
    icon: Icons.schedule_rounded,
  );
}

const _shortMonths = [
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

String _formatInr(double price) {
  final isWhole = price == price.truncateToDouble();
  return isWhole ? '₹${price.toInt()}' : '₹${price.toStringAsFixed(2)}';
}

String _formatRideDeparture(DateTime timestamp) {
  final local = timestamp.toLocal();
  final now = DateTime.now().toLocal();
  final today = DateTime(now.year, now.month, now.day);
  final target = DateTime(local.year, local.month, local.day);
  final dayDiff = target.difference(today).inDays;

  final hour24 = local.hour;
  final period = hour24 >= 12 ? 'PM' : 'AM';
  final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
  final minute = local.minute.toString().padLeft(2, '0');
  final timePart = '${hour12.toString().padLeft(2, '0')}:$minute $period';

  if (dayDiff == 0) return 'Today, $timePart';
  if (dayDiff == 1) return 'Tomorrow, $timePart';
  if (dayDiff == -1) return 'Yesterday, $timePart';
  return '${_shortMonths[local.month - 1]} ${local.day}, $timePart';
}
