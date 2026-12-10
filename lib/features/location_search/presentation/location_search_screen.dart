import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:mride/core/services/location.dart';
import 'package:mride/features/location_search/domain/place_item.dart';
import 'package:mride/features/location_search/presentation/bloc/location_search_cubit.dart';
import 'package:mride/shared/themes/shad_theme.dart';
import 'package:mride/shared/widgets/stitch_components.dart';

class LocationSearchScreen extends StatefulWidget {
  const LocationSearchScreen({
    super.key,
    this.initialArgs,
    this.onCompleted,
    this.onChooseOnMap,
    this.locationService,
  });

  final LocationSearchArgs? initialArgs;
  final ValueChanged<LocationSearchResult>? onCompleted;
  final Future<PlaceItem?> Function(BuildContext context, LatLng initialCenter)?
  onChooseOnMap;
  final GoogleMapsLocationService? locationService;

  @override
  State<LocationSearchScreen> createState() => _LocationSearchScreenState();
}

class _LocationSearchScreenState extends State<LocationSearchScreen> {
  late final TextEditingController _pickupController;
  late final TextEditingController _destinationController;
  final FocusNode _pickupFocus = FocusNode();
  final FocusNode _destinationFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    final state = context.read<LocationSearchCubit>().state;
    _pickupController = TextEditingController(text: state.pickupQuery);
    _destinationController = TextEditingController(
      text: state.destinationQuery,
    );

    _pickupFocus.addListener(() {
      if (_pickupFocus.hasFocus) {
        context.read<LocationSearchCubit>().setActiveField(
          LocationField.pickup,
        );
      }
    });
    _destinationFocus.addListener(() {
      if (_destinationFocus.hasFocus) {
        context.read<LocationSearchCubit>().setActiveField(
          LocationField.destination,
        );
      }
    });

    context.read<LocationSearchCubit>().loadInitialPlaces();
  }

  @override
  void dispose() {
    _pickupController.dispose();
    _destinationController.dispose();
    _pickupFocus.dispose();
    _destinationFocus.dispose();
    super.dispose();
  }

  void _syncControllers(LocationSearchState state) {
    if (_pickupController.text != state.pickupQuery) {
      _pickupController.value = TextEditingValue(
        text: state.pickupQuery,
        selection: TextSelection.collapsed(offset: state.pickupQuery.length),
      );
    }
    if (_destinationController.text != state.destinationQuery) {
      _destinationController.value = TextEditingValue(
        text: state.destinationQuery,
        selection: TextSelection.collapsed(
          offset: state.destinationQuery.length,
        ),
      );
    }
  }

  void _finish(LocationSearchResult result) {
    if (widget.onCompleted != null) {
      widget.onCompleted!(result);
    } else if (context.canPop()) {
      context.pop(result);
    }
  }

  Future<void> _handlePlaceTap(PlaceItem place) async {
    final cubit = context.read<LocationSearchCubit>();
    final result = await cubit.selectPlaceAsync(place);
    if (!mounted) return;
    if (result != null) {
      _finish(result);
      return;
    }
    if (cubit.state.activeField == LocationField.destination) {
      _destinationFocus.requestFocus();
    } else {
      _pickupFocus.requestFocus();
    }
  }

  Future<void> _handleUseCurrentLocation() async {
    final result = await context
        .read<LocationSearchCubit>()
        .useCurrentLocation();
    if (!mounted) return;
    if (result != null) {
      _finish(result);
    }
  }

  Future<void> _handleChooseOnMap() async {
    final initialCenter =
        widget.initialArgs?.biasCenter ?? const LatLng(28.4089, 77.3178);
    PlaceItem? picked;
    if (widget.onChooseOnMap != null) {
      picked = await widget.onChooseOnMap!(context, initialCenter);
    } else {
      picked = await Navigator.of(context).push<PlaceItem>(
        MaterialPageRoute(
          builder: (_) => _MapPinPickerPage(
            initialCenter: initialCenter,
            locationService: widget.locationService,
          ),
        ),
      );
    }
    if (!mounted || picked == null) return;
    _handlePlaceTap(picked);
  }

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);

    return BlocConsumer<LocationSearchCubit, LocationSearchState>(
      listener: (context, state) => _syncControllers(state),
      builder: (context, state) {
        final quickChips = <PlaceItem>[
          ...state.savedPlaces.take(3),
          if (state.campusPlace != null) state.campusPlace!,
        ];

        return Scaffold(
          backgroundColor: palette[StitchColor.background],
          resizeToAvoidBottomInset: true,
          body: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _PinnedHeader(
                  pickupController: _pickupController,
                  destinationController: _destinationController,
                  pickupFocus: _pickupFocus,
                  destinationFocus: _destinationFocus,
                  activeField: state.activeField,
                  quickChips: quickChips,
                  onBack: () {
                    if (context.canPop()) context.pop();
                  },
                  onPickupChanged: (v) => context
                      .read<LocationSearchCubit>()
                      .onQueryChanged(LocationField.pickup, v),
                  onDestinationChanged: (v) => context
                      .read<LocationSearchCubit>()
                      .onQueryChanged(LocationField.destination, v),
                  onClearPickup: () => context
                      .read<LocationSearchCubit>()
                      .clearField(LocationField.pickup),
                  onClearDestination: () => context
                      .read<LocationSearchCubit>()
                      .clearField(LocationField.destination),
                  onChipTap: _handlePlaceTap,
                ),
                if (state.isResolvingDetails)
                  const LinearProgressIndicator(minHeight: 2),
                Expanded(child: _buildResultsList(context, state)),
                _ChooseOnMapFooter(onTap: _handleChooseOnMap),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildResultsList(BuildContext context, LocationSearchState state) {
    final palette = StitchPalette.of(context);
    final query = state.activeQuery.trim();

    if (state.isLoadingInitial) {
      return ListView(
        padding: const EdgeInsets.all(StitchSpace.lg),
        children: const [
          SkeletonBox(height: 56, semanticLabel: 'Loading saved places'),
          SizedBox(height: StitchSpace.sm),
          SkeletonBox(height: 56),
          SizedBox(height: StitchSpace.sm),
          SkeletonBox(height: 56),
        ],
      );
    }

    if (state.initialError != null &&
        state.savedPlaces.isEmpty &&
        state.recentPlaces.isEmpty &&
        state.campusPlace == null &&
        query.isEmpty) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(StitchSpace.lg),
        child: ErrorState(
          title: 'Could not load places',
          message: state.initialError!,
          actionLabel: 'Try again',
          onRetry: () =>
              context.read<LocationSearchCubit>().loadInitialPlaces(),
        ),
      );
    }

    final localMatches = state.filteredLocalMatches(query);
    final networkMatches = state.deduplicatedPredictions(localMatches);
    final showSections = query.isEmpty;

    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.symmetric(
        horizontal: StitchSpace.lg,
        vertical: StitchSpace.md,
      ),
      children: [
        _UseCurrentLocationRow(
          isLoading: state.isLocatingCurrent,
          onTap: _handleUseCurrentLocation,
        ),
        if (state.locationNotice != null) ...[
          const SizedBox(height: StitchSpace.sm),
          DecoratedBox(
            decoration: BoxDecoration(
              color: palette[StitchColor.warningContainer],
              borderRadius: StitchRadius.md,
            ),
            child: Padding(
              padding: const EdgeInsets.all(StitchSpace.md),
              child: Text(
                state.locationNotice!,
                style: StitchText.bodyMd.copyWith(
                  color: palette[StitchColor.onWarningContainer],
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: StitchSpace.md),
        if (showSections) ...[
          if (state.campusPlace != null) ...[
            const _SectionHeading(label: 'Campus pickup point'),
            const SizedBox(height: StitchSpace.xs),
            _PlaceRow(
              place: state.campusPlace!,
              onTap: () => _handlePlaceTap(state.campusPlace!),
            ),
            const SizedBox(height: StitchSpace.md),
          ],
          if (state.savedPlaces.isNotEmpty) ...[
            const _SectionHeading(label: 'Saved places'),
            const SizedBox(height: StitchSpace.xs),
            for (final place in state.savedPlaces)
              _PlaceRow(place: place, onTap: () => _handlePlaceTap(place)),
            const SizedBox(height: StitchSpace.md),
          ],
          if (state.recentPlaces.isNotEmpty) ...[
            const _SectionHeading(label: 'Recent'),
            const SizedBox(height: StitchSpace.xs),
            for (final place in state.recentPlaces)
              _PlaceRow(place: place, onTap: () => _handlePlaceTap(place)),
          ],
          if (state.campusPlace == null &&
              state.savedPlaces.isEmpty &&
              state.recentPlaces.isEmpty)
            EmptyState(
              title: 'No saved or recent places yet',
              message:
                  'Use your current location or choose a point on the map.',
              actionLabel: 'Choose on map',
              onAction: _handleChooseOnMap,
            ),
        ] else ...[
          if (localMatches.isNotEmpty) ...[
            const _SectionHeading(label: 'Saved & recent matches'),
            const SizedBox(height: StitchSpace.xs),
            for (final place in localMatches)
              _PlaceRow(place: place, onTap: () => _handlePlaceTap(place)),
            const SizedBox(height: StitchSpace.md),
          ],
          if (state.isSearchingNetwork) ...[
            const _SectionHeading(label: 'Search suggestions'),
            const SizedBox(height: StitchSpace.xs),
            const SkeletonBox(height: 48, semanticLabel: 'Searching places'),
            const SizedBox(height: StitchSpace.sm),
            const SkeletonBox(height: 48),
          ] else if (state.networkError != null) ...[
            ErrorState(
              title: 'Search unavailable',
              message: state.networkError!,
              actionLabel: 'Retry',
              onRetry: () => context.read<LocationSearchCubit>().retrySearch(),
            ),
          ] else if (networkMatches.isNotEmpty) ...[
            const _SectionHeading(label: 'Search suggestions'),
            const SizedBox(height: StitchSpace.xs),
            for (final place in networkMatches)
              _PlaceRow(place: place, onTap: () => _handlePlaceTap(place)),
            if (state.showGoogleAttribution) ...[
              const SizedBox(height: StitchSpace.md),
              Align(
                alignment: Alignment.centerRight,
                child: Semantics(
                  label: 'Powered by Google',
                  child: Text(
                    'Powered by Google',
                    style: StitchText.caption.copyWith(
                      color: palette[StitchColor.onSurfaceVariant],
                    ),
                  ),
                ),
              ),
            ],
          ] else if (localMatches.isEmpty)
            EmptyState(
              title: 'No matching places',
              message: 'Try a different address or pick a spot on the map.',
              actionLabel: 'Choose on map',
              onAction: _handleChooseOnMap,
            ),
        ],
      ],
    );
  }
}

class _PinnedHeader extends StatelessWidget {
  const _PinnedHeader({
    required this.pickupController,
    required this.destinationController,
    required this.pickupFocus,
    required this.destinationFocus,
    required this.activeField,
    required this.quickChips,
    required this.onBack,
    required this.onPickupChanged,
    required this.onDestinationChanged,
    required this.onClearPickup,
    required this.onClearDestination,
    required this.onChipTap,
  });

  final TextEditingController pickupController;
  final TextEditingController destinationController;
  final FocusNode pickupFocus;
  final FocusNode destinationFocus;
  final LocationField activeField;
  final List<PlaceItem> quickChips;
  final VoidCallback onBack;
  final ValueChanged<String> onPickupChanged;
  final ValueChanged<String> onDestinationChanged;
  final VoidCallback onClearPickup;
  final VoidCallback onClearDestination;
  final ValueChanged<PlaceItem> onChipTap;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(
        StitchSpace.lg,
        StitchSpace.md,
        StitchSpace.lg,
        StitchSpace.md,
      ),
      decoration: BoxDecoration(
        color: palette.brightness == Brightness.light
            ? palette[StitchColor.surfaceContainerLowest]
            : palette[StitchColor.surfaceContainer],
        border: Border(
          bottom: BorderSide(
            color: palette[StitchColor.outlineVariant].withValues(alpha: 0.6),
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Material(
                color: palette.brightness == Brightness.light
                    ? palette[StitchColor.surfaceContainerLowest]
                    : palette[StitchColor.surfaceContainer],
                shape: CircleBorder(
                  side: BorderSide(color: palette[StitchColor.outlineVariant]),
                ),
                child: SizedBox(
                  width: StitchSpace.touchTarget,
                  height: StitchSpace.touchTarget,
                  child: IconButton(
                    tooltip: 'Close search',
                    onPressed: onBack,
                    icon: Icon(
                      Icons.arrow_back_rounded,
                      size: StitchSpace.navIcon,
                      color: palette[StitchColor.onSurface],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: StitchSpace.sm),
              Expanded(
                child: Text(
                  'Plan your route',
                  style: StitchText.titleLg.copyWith(
                    color: palette[StitchColor.onSurface],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: StitchSpace.md),
          _RouteInputField(
            controller: pickupController,
            focusNode: pickupFocus,
            isActive: activeField == LocationField.pickup,
            icon: Icons.radio_button_checked_rounded,
            iconColor: palette[StitchColor.primary],
            hint: 'Pickup location',
            semanticsLabel: 'Pickup location',
            onChanged: onPickupChanged,
            onClear: onClearPickup,
          ),
          const SizedBox(height: StitchSpace.sm),
          _RouteInputField(
            controller: destinationController,
            focusNode: destinationFocus,
            isActive: activeField == LocationField.destination,
            icon: Icons.location_on_rounded,
            iconColor: palette[StitchColor.success],
            hint: 'Where to?',
            semanticsLabel: 'Destination location',
            onChanged: onDestinationChanged,
            onClear: onClearDestination,
          ),
          if (quickChips.isNotEmpty) ...[
            const SizedBox(height: StitchSpace.md),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final place in quickChips) ...[
                    ActionChip(
                      avatar: Icon(
                        place.source == PlaceSource.campus
                            ? Icons.school_rounded
                            : Icons.home_rounded,
                        size: StitchSpace.lg,
                        color: palette[StitchColor.onSecondaryContainer],
                      ),
                      label: Text(place.displayTitle),
                      backgroundColor: palette[StitchColor.secondaryContainer],
                      labelStyle: StitchText.labelMd.copyWith(
                        color: palette[StitchColor.onSecondaryContainer],
                      ),
                      side: BorderSide.none,
                      shape: const StadiumBorder(),
                      onPressed: () => onChipTap(place),
                    ),
                    const SizedBox(width: StitchSpace.sm),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RouteInputField extends StatelessWidget {
  const _RouteInputField({
    required this.controller,
    required this.focusNode,
    required this.isActive,
    required this.icon,
    required this.iconColor,
    required this.hint,
    required this.semanticsLabel,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool isActive;
  final IconData icon;
  final Color iconColor;
  final String hint;
  final String semanticsLabel;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    final fillColor = isActive
        ? (palette.brightness == Brightness.light
              ? palette[StitchColor.surfaceContainerLowest]
              : palette[StitchColor.surfaceContainer])
        : (palette.brightness == Brightness.light
              ? palette[StitchColor.surfaceContainerLow]
              : palette[StitchColor.surfaceContainerHigh]);

    return Container(
      constraints: const BoxConstraints(minHeight: StitchSpace.touchTarget),
      padding: const EdgeInsets.symmetric(horizontal: StitchSpace.md),
      decoration: BoxDecoration(
        color: fillColor,
        borderRadius: StitchRadius.md,
        border: Border.all(
          color: isActive
              ? palette[StitchColor.primary]
              : palette[StitchColor.outlineVariant].withValues(alpha: 0.6),
          width: isActive ? 2 : 1,
        ),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: iconColor),
          const SizedBox(width: StitchSpace.md),
          Expanded(
            child: Semantics(
              label: semanticsLabel,
              textField: true,
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                onChanged: onChanged,
                textInputAction: TextInputAction.search,
                style: StitchText.bodyLg.copyWith(
                  color: palette[StitchColor.onSurface],
                ),
                decoration: InputDecoration(
                  hintText: hint,
                  hintStyle: StitchText.bodyLg.copyWith(
                    color: palette[StitchColor.outline],
                  ),
                  border: InputBorder.none,
                  isDense: true,
                ),
              ),
            ),
          ),
          if (controller.text.isNotEmpty)
            IconButton(
              tooltip: 'Clear $semanticsLabel',
              onPressed: onClear,
              icon: Icon(
                Icons.close_rounded,
                size: 18,
                color: palette[StitchColor.outline],
              ),
            ),
        ],
      ),
    );
  }
}

class _UseCurrentLocationRow extends StatelessWidget {
  const _UseCurrentLocationRow({required this.isLoading, required this.onTap});

  final bool isLoading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    return Material(
      color: palette.brightness == Brightness.light
          ? palette[StitchColor.surfaceContainerLow]
          : palette[StitchColor.surfaceContainer],
      borderRadius: StitchRadius.md,
      child: InkWell(
        borderRadius: StitchRadius.md,
        onTap: isLoading ? null : onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: StitchSpace.md,
              vertical: StitchSpace.sm,
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: palette[StitchColor.primaryContainer].withValues(
                      alpha: 0.15,
                    ),
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: isLoading
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: palette[StitchColor.primary],
                          ),
                        )
                      : Icon(
                          Icons.my_location_rounded,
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
                        'Use current location',
                        style: StitchText.titleMd.copyWith(
                          color: palette[StitchColor.primary],
                        ),
                      ),
                      Text(
                        'Uses GPS to fill this field automatically',
                        style: StitchText.caption.copyWith(
                          color: palette[StitchColor.onSurfaceVariant],
                        ),
                      ),
                    ],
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

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: StitchSpace.xs),
      child: Text(
        label,
        style: StitchText.labelMd.copyWith(
          color: palette[StitchColor.onSurfaceVariant],
        ),
      ),
    );
  }
}

class _PlaceRow extends StatelessWidget {
  const _PlaceRow({required this.place, required this.onTap});

  final PlaceItem place;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    final (icon, bg, fg) = switch (place.source) {
      PlaceSource.campus => (
        Icons.school_rounded,
        palette[StitchColor.primaryContainer].withValues(alpha: 0.15),
        palette[StitchColor.primary],
      ),
      PlaceSource.saved => (
        Icons.bookmark_rounded,
        palette[StitchColor.secondaryContainer],
        palette[StitchColor.onSecondaryContainer],
      ),
      PlaceSource.recent => (
        Icons.history_rounded,
        palette[StitchColor.surfaceContainerHigh],
        palette[StitchColor.onSurfaceVariant],
      ),
      _ => (
        Icons.location_on_outlined,
        palette[StitchColor.surfaceContainerHigh],
        palette[StitchColor.onSurfaceVariant],
      ),
    };

    return InkWell(
      borderRadius: StitchRadius.md,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: StitchSpace.sm,
            vertical: StitchSpace.sm,
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
                alignment: Alignment.center,
                child: Icon(icon, size: StitchSpace.icon, color: fg),
              ),
              const SizedBox(width: StitchSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      place.displayTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: StitchText.titleMd.copyWith(
                        color: palette[StitchColor.onSurface],
                      ),
                    ),
                    if (place.displaySubtitle.isNotEmpty)
                      Text(
                        place.displaySubtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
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
      ),
    );
  }
}

class _ChooseOnMapFooter extends StatelessWidget {
  const _ChooseOnMapFooter({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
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
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: StitchSpace.touchTarget),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: StitchSpace.lg,
              vertical: StitchSpace.md,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.map_outlined,
                  size: StitchSpace.icon,
                  color: palette[StitchColor.primary],
                ),
                const SizedBox(width: StitchSpace.sm),
                Text(
                  'Choose on map',
                  style: StitchText.labelLg.copyWith(
                    color: palette[StitchColor.primary],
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

class _MapPinPickerPage extends StatefulWidget {
  const _MapPinPickerPage({required this.initialCenter, this.locationService});

  final LatLng initialCenter;
  final GoogleMapsLocationService? locationService;

  @override
  State<_MapPinPickerPage> createState() => _MapPinPickerPageState();
}

class _MapPinPickerPageState extends State<_MapPinPickerPage> {
  late LatLng _target;
  bool _confirming = false;

  @override
  void initState() {
    super.initState();
    _target = widget.initialCenter;
  }

  Future<void> _confirm() async {
    setState(() => _confirming = true);
    final resolved = await widget.locationService?.reverseGeocode(_target);
    if (!mounted) return;
    final address = (resolved != null && resolved.trim().isNotEmpty)
        ? resolved.trim()
        : 'Pinned location';
    Navigator.of(context).pop(
      PlaceItem(
        label: address.split(',').first.trim(),
        address: address,
        latitude: _target.latitude,
        longitude: _target.longitude,
        source: PlaceSource.mapPin,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: palette[StitchColor.background],
        foregroundColor: palette[StitchColor.onSurface],
        title: Text('Choose on map', style: StitchText.titleLg),
      ),
      body: Stack(
        children: [
          GoogleMap(
            initialCameraPosition: CameraPosition(target: _target, zoom: 15),
            onCameraMove: (pos) => _target = pos.target,
            myLocationButtonEnabled: false,
            zoomControlsEnabled: false,
          ),
          Center(
            child: IgnorePointer(
              child: Icon(
                Icons.location_on_rounded,
                size: 40,
                color: palette[StitchColor.primary],
              ),
            ),
          ),
          Positioned(
            left: StitchSpace.lg,
            right: StitchSpace.lg,
            bottom: StitchSpace.xl,
            child: SafeArea(
              top: false,
              child: AppButton(
                label: _confirming ? 'Locating...' : 'Confirm location',
                onPressed: _confirming ? null : _confirm,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
