import 'package:flutter/material.dart';
import 'package:mride/features/home/presentation/home_ride_items.dart';
import 'package:mride/shared/themes/shad_theme.dart';
import 'package:mride/shared/widgets/stitch_components.dart';

/// Draggable bottom sheet listing nearby rides (own rides pinned first).
class NearbyRidesSheet extends StatefulWidget {
  const NearbyRidesSheet({
    super.key,
    required this.items,
    required this.isLoading,
    required this.isSearchMode,
    required this.refreshFailed,
    this.isRefreshing = false,
    required this.selectedRideId,
    required this.onSelect,
    required this.onJoin,
    required this.onDetails,
    required this.onOfferRide,
    required this.onRetry,
    this.onRefresh,
    required this.onClearSearch,
  });

  final List<HomeRideItem> items;
  final bool isLoading;
  final bool isSearchMode;
  final bool refreshFailed;
  final bool isRefreshing;
  final int? selectedRideId;
  final ValueChanged<HomeRideItem> onSelect;
  final ValueChanged<HomeRideItem> onJoin;
  final ValueChanged<HomeRideItem> onDetails;
  final VoidCallback onOfferRide;
  final VoidCallback onRetry;
  final RefreshCallback? onRefresh;
  final VoidCallback onClearSearch;

  @override
  State<NearbyRidesSheet> createState() => _NearbyRidesSheetState();
}

class _NearbyRidesSheetState extends State<NearbyRidesSheet> {
  final Map<int, GlobalKey> _cardKeys = {};

  @override
  void didUpdateWidget(covariant NearbyRidesSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    final selectedId = widget.selectedRideId;
    if (selectedId != null && selectedId != oldWidget.selectedRideId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final cardContext = _cardKeys[selectedId]?.currentContext;
        if (cardContext != null) {
          Scrollable.ensureVisible(
            cardContext,
            duration: StitchMotion.duration(context, StitchMotion.sheetSnap),
            curve: StitchMotion.slideCurve,
            alignment: 0.15,
          );
        }
      });
    }
  }

  GlobalKey _keyFor(int rideId) =>
      _cardKeys.putIfAbsent(rideId, () => GlobalKey());

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    final isLoading = widget.isLoading;
    final isSearchMode = widget.isSearchMode;
    final items = widget.items;
    final refreshFailed = widget.refreshFailed;
    final selectedRideId = widget.selectedRideId;
    final onSelect = widget.onSelect;
    final onJoin = widget.onJoin;
    final onDetails = widget.onDetails;
    final onOfferRide = widget.onOfferRide;
    final onRetry = widget.onRetry;
    final onClearSearch = widget.onClearSearch;
    final title = isLoading
        ? 'Finding rides'
        : isSearchMode
        ? (items.isEmpty
              ? 'No rides match your search'
              : '${items.length} ride${items.length == 1 ? '' : 's'} found')
        : items.isEmpty
        ? 'No rides nearby right now'
        : '${items.length} faculty ride${items.length == 1 ? '' : 's'} nearby';

    return DraggableScrollableSheet(
      initialChildSize: 0.36,
      minChildSize: 0.16,
      maxChildSize: 0.88,
      snap: true,
      builder: (context, scrollController) {
        return DecoratedBox(
          decoration: BoxDecoration(
            color: palette.brightness == Brightness.light
                ? palette[StitchColor.surfaceContainerLowest]
                : palette[StitchColor.surfaceContainer],
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            boxShadow: [
              BoxShadow(
                color: palette[StitchColor.onSurface].withValues(alpha: 0.12),
                blurRadius: StitchSpace.lg,
              ),
            ],
          ),
          child: RefreshIndicator(
            onRefresh: widget.onRefresh ?? () async => onRetry(),
            child: ListView(
              controller: scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                StitchSpace.lg,
                StitchSpace.sm,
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
                Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(
                          title,
                          style: StitchText.titleLg.copyWith(
                            color: palette[StitchColor.onSurface],
                          ),
                        ),
                      ),
                    ),
                    if (isSearchMode)
                      TextButton(
                        style: TextButton.styleFrom(
                          minimumSize: const Size(
                            StitchSpace.touchTarget,
                            StitchSpace.touchTarget,
                          ),
                        ),
                        onPressed: onClearSearch,
                        child: const Text('Clear search'),
                      )
                    else if (!isLoading)
                      IconButton(
                        tooltip: 'Refresh rides',
                        constraints: const BoxConstraints.tightFor(
                          width: StitchSpace.touchTarget,
                          height: StitchSpace.touchTarget,
                        ),
                        onPressed: widget.isRefreshing ? null : onRetry,
                        icon: const Icon(Icons.refresh_rounded),
                      ),
                  ],
                ),
                if (refreshFailed && !isLoading) ...[
                  const SizedBox(height: StitchSpace.sm),
                  _RefreshFailedBanner(
                    onRetry: widget.isRefreshing ? null : onRetry,
                  ),
                ],
                const SizedBox(height: StitchSpace.md),
                if (isLoading)
                  for (var i = 0; i < 2; i++) ...[
                    SkeletonBox(
                      height: 124,
                      semanticLabel: i == 0 ? 'Loading nearby rides' : null,
                    ),
                    const SizedBox(height: StitchSpace.md),
                  ]
                else if (items.isEmpty)
                  EmptyState(
                    title: isSearchMode
                        ? 'No rides match your search'
                        : 'No rides nearby right now',
                    message: isSearchMode
                        ? 'Try a different pickup or destination, or offer your own ride.'
                        : 'Offer a ride to share your commute with colleagues.',
                    actionLabel: 'Offer a ride',
                    onAction: onOfferRide,
                  )
                else
                  for (final item in items) ...[
                    HomeRideCard(
                      key: _keyFor(item.id),
                      item: item,
                      selected: item.id == selectedRideId,
                      onTap: () => onSelect(item),
                      onJoin: () => onJoin(item),
                      onDetails: () => onDetails(item),
                    ),
                    const SizedBox(height: StitchSpace.md),
                  ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _RefreshFailedBanner extends StatelessWidget {
  const _RefreshFailedBanner({required this.onRetry});

  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette[StitchColor.warningContainer],
        borderRadius: StitchRadius.md,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: StitchSpace.md,
          vertical: StitchSpace.xs,
        ),
        child: Row(
          children: [
            Icon(
              Icons.wifi_off_rounded,
              size: StitchSpace.icon,
              color: palette[StitchColor.onWarningContainer],
            ),
            const SizedBox(width: StitchSpace.sm),
            Expanded(
              child: Text(
                'Could not refresh rides. You may be offline.',
                style: StitchText.bodyMd.copyWith(
                  color: palette[StitchColor.onWarningContainer],
                ),
              ),
            ),
            TextButton(
              style: TextButton.styleFrom(
                minimumSize: const Size(
                  StitchSpace.touchTarget,
                  StitchSpace.touchTarget,
                ),
                foregroundColor: palette[StitchColor.onWarningContainer],
              ),
              onPressed: onRetry,
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}

class HomeRideCard extends StatelessWidget {
  const HomeRideCard({
    super.key,
    required this.item,
    required this.selected,
    required this.onTap,
    required this.onJoin,
    required this.onDetails,
  });

  final HomeRideItem item;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onJoin;
  final VoidCallback onDetails;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    final ride = item.data.ride;
    final driver = item.data.driver;
    final seats = item.data.availableSeats;
    final seatsText = seats <= 0
        ? 'Full'
        : '$seats seat${seats == 1 ? '' : 's'} left';
    final role = item.role;

    return Semantics(
      container: true,
      selected: selected,
      child: Material(
        color: palette.brightness == Brightness.light
            ? palette[StitchColor.surfaceContainerLowest]
            : palette[StitchColor.surfaceContainer],
        shape: RoundedRectangleBorder(
          borderRadius: StitchRadius.md,
          side: BorderSide(
            color: selected
                ? palette[StitchColor.primary]
                : palette[StitchColor.outlineVariant],
            width: selected ? 2 : 1,
          ),
        ),
        child: InkWell(
          borderRadius: StitchRadius.md,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(StitchSpace.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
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
                          Text(
                            driver.fullName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: StitchText.titleMd.copyWith(
                              color: palette[StitchColor.onSurface],
                            ),
                          ),
                          Text(
                            ride.carModel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: StitchText.bodyMd.copyWith(
                              color: palette[StitchColor.onSurfaceVariant],
                            ),
                          ),
                          if (role != null) ...[
                            const SizedBox(height: StitchSpace.xs),
                            StatusChip(
                              label: role == HomeRideRole.driver
                                  ? 'Driver'
                                  : 'Passenger',
                              tone: StatusTone.primary,
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (ride.price > 0)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            formatPriceInr(ride.price),
                            style: StitchText.titleMd.copyWith(
                              color: palette[StitchColor.primary],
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
                ),
                const SizedBox(height: StitchSpace.sm),
                Text(
                  '${ride.fromLocation} → ${ride.toLocation}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: StitchText.bodyMd.copyWith(
                    color: palette[StitchColor.onSurface],
                  ),
                ),
                const SizedBox(height: StitchSpace.sm),
                Divider(
                  height: StitchSpace.divider,
                  color: palette[StitchColor.outlineVariant].withValues(
                    alpha: 0.5,
                  ),
                ),
                const SizedBox(height: StitchSpace.sm),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${formatDeparture(ride.departureTime)} • $seatsText',
                        style: StitchText.labelMd.copyWith(
                          color: palette[StitchColor.onSurface],
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Ride details',
                      onPressed: onDetails,
                      constraints: const BoxConstraints(
                        minWidth: StitchSpace.touchTarget,
                        minHeight: StitchSpace.touchTarget,
                      ),
                      icon: Icon(
                        Icons.info_outline_rounded,
                        size: StitchSpace.icon,
                        color: palette[StitchColor.onSurfaceVariant],
                      ),
                    ),
                    if (!item.isOwn)
                      AppButton(
                        label: 'Join ride',
                        onPressed: seats <= 0 ? null : onJoin,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
