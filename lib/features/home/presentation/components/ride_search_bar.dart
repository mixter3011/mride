import 'package:flutter/material.dart';
import 'package:mride/core/services/location.dart';
import 'package:mride/core/services/location_cache.dart';
import 'package:mride/features/location_search/domain/place_item.dart';
import 'package:mride/shared/themes/shad_theme.dart';

/// Single pickup/destination card shown over the Home map.
///
/// Pickup can be prefilled (editable). When [onOpenLocationSearch] is provided,
/// tapping either field opens the full-screen location search page.
class RideSearchBar extends StatefulWidget {
  final Function(LocationSuggestion pickup, LocationSuggestion destination)?
  onSearch;
  final Function(String from, String to)? onTextSearch;
  final VoidCallback? onFieldsFilled;
  final String? initialPickup;
  final ValueChanged<LocationField>? onOpenLocationSearch;

  const RideSearchBar({
    super.key,
    this.onSearch,
    this.onTextSearch,
    this.onFieldsFilled,
    this.initialPickup,
    this.onOpenLocationSearch,
  });

  @override
  State<RideSearchBar> createState() => RideSearchBarState();
}

class RideSearchBarState extends State<RideSearchBar> {
  final _pickupController = TextEditingController();
  final _destinationController = TextEditingController();
  final _pickupFocus = FocusNode();
  final _destinationFocus = FocusNode();
  final _locationService = GoogleMapsLocationService();

  List<LocationSuggestion> _pickupSuggestions = [];
  List<LocationSuggestion> _destinationSuggestions = [];
  bool _showPickupSuggestions = false;
  bool _showDestinationSuggestions = false;
  bool _pickupEdited = false;

  @override
  void initState() {
    super.initState();
    _pickupFocus.addListener(_onPickupFocusChange);
    _destinationFocus.addListener(_onDestinationFocusChange);
    if (widget.initialPickup != null) {
      _pickupController.text = widget.initialPickup!;
    }
  }

  @override
  void didUpdateWidget(covariant RideSearchBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final label = widget.initialPickup;
    if (label != null &&
        label != oldWidget.initialPickup &&
        !_pickupEdited &&
        _pickupController.text.trim().isEmpty) {
      _pickupController.text = label;
    }
  }

  @override
  void dispose() {
    _pickupController.dispose();
    _destinationController.dispose();
    _pickupFocus.dispose();
    _destinationFocus.dispose();
    _locationService.dispose();
    super.dispose();
  }

  void _onPickupFocusChange() {
    if (!_pickupFocus.hasFocus) {
      Future.delayed(const Duration(milliseconds: 200), () {
        if (mounted) setState(() => _showPickupSuggestions = false);
      });
    }
  }

  void _onDestinationFocusChange() {
    if (!_destinationFocus.hasFocus) {
      Future.delayed(const Duration(milliseconds: 200), () {
        if (mounted) setState(() => _showDestinationSuggestions = false);
      });
    }
  }

  bool get hasValidLocations =>
      _pickupController.text.trim().isNotEmpty &&
      _destinationController.text.trim().isNotEmpty;

  String get pickupText => _pickupController.text.trim();
  String get destinationText => _destinationController.text.trim();

  void _onPickupChanged(String value) {
    _pickupEdited = true;
    setState(() => _showPickupSuggestions = true);
    if (value.trim().isEmpty) {
      setState(() => _pickupSuggestions = []);
      return;
    }
    _locationService.getCachedLocationSuggestions(value).then((cached) {
      if (cached != null && cached.isNotEmpty && mounted) {
        setState(() => _pickupSuggestions = cached);
      }
    });
    _locationService.searchLocationsWithDebounce(value, (suggestions) {
      if (mounted) setState(() => _pickupSuggestions = suggestions);
    });
  }

  void _onDestinationChanged(String value) {
    setState(() => _showDestinationSuggestions = true);
    if (value.trim().isEmpty) {
      setState(() => _destinationSuggestions = []);
      return;
    }
    _locationService.getCachedLocationSuggestions(value).then((cached) {
      if (cached != null && cached.isNotEmpty && mounted) {
        setState(() => _destinationSuggestions = cached);
      }
    });
    _locationService.searchLocationsWithDebounce(value, (suggestions) {
      if (mounted) setState(() => _destinationSuggestions = suggestions);
    });
  }

  void _selectPickup(LocationSuggestion suggestion) {
    setState(() {
      _pickupController.text = suggestion.description;
      _pickupSuggestions = [];
      _showPickupSuggestions = false;
    });
    _destinationFocus.requestFocus();
    widget.onFieldsFilled?.call();
  }

  void _selectDestination(LocationSuggestion suggestion) {
    setState(() {
      _destinationController.text = suggestion.description;
      _destinationSuggestions = [];
      _showDestinationSuggestions = false;
    });
    _destinationFocus.unfocus();
    widget.onFieldsFilled?.call();
  }

  void _swap() {
    final pickup = _pickupController.text;
    setState(() {
      _pickupController.text = _destinationController.text;
      _destinationController.text = pickup;
      _pickupEdited = true;
    });
    if (hasValidLocations) widget.onFieldsFilled?.call();
  }

  void _clearSuggestions() {
    if (mounted) {
      setState(() {
        _showPickupSuggestions = false;
        _showDestinationSuggestions = false;
      });
    }
  }

  void setRouteText({required String pickup, required String destination}) {
    setState(() {
      _pickupController.text = pickup;
      _destinationController.text = destination;
      _pickupEdited = true;
      _showPickupSuggestions = false;
      _showDestinationSuggestions = false;
    });
  }

  void performSearch() {
    if (!hasValidLocations) return;
    final pickupMain = pickupText.split(',').first.trim();
    final destinationMain = destinationText.split(',').first.trim();
    widget.onTextSearch?.call(pickupMain, destinationMain);
  }

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () {
        _pickupFocus.unfocus();
        _destinationFocus.unfocus();
        _clearSuggestions();
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            margin: const EdgeInsets.symmetric(horizontal: StitchSpace.lg),
            padding: const EdgeInsets.all(StitchSpace.md),
            decoration: BoxDecoration(
              color: palette.brightness == Brightness.light
                  ? palette[StitchColor.surfaceContainerLowest]
                  : palette[StitchColor.surfaceContainer],
              borderRadius: StitchRadius.lg,
              border: Border.all(
                color: palette[StitchColor.outlineVariant].withValues(
                  alpha: 0.6,
                ),
              ),
              boxShadow: [
                BoxShadow(
                  color: palette[StitchColor.onSurface].withValues(alpha: 0.08),
                  blurRadius: StitchSpace.md,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    children: [
                      _FieldRow(
                        icon: Icons.radio_button_checked_rounded,
                        iconColor: palette[StitchColor.primary],
                        label: 'Pickup',
                        hint: 'Where are you starting?',
                        controller: _pickupController,
                        focusNode: _pickupFocus,
                        readOnly: widget.onOpenLocationSearch != null,
                        onChanged: _onPickupChanged,
                        onTap: () {
                          if (widget.onOpenLocationSearch != null) {
                            widget.onOpenLocationSearch!(LocationField.pickup);
                            return;
                          }
                          setState(() {
                            _showPickupSuggestions = true;
                            _showDestinationSuggestions = false;
                          });
                        },
                      ),
                      Divider(
                        height: StitchSpace.divider,
                        color: palette[StitchColor.outlineVariant].withValues(
                          alpha: 0.5,
                        ),
                      ),
                      _FieldRow(
                        icon: Icons.location_on_rounded,
                        iconColor: palette[StitchColor.success],
                        label: 'Destination',
                        hint: 'Where to?',
                        controller: _destinationController,
                        focusNode: _destinationFocus,
                        readOnly: widget.onOpenLocationSearch != null,
                        onChanged: _onDestinationChanged,
                        onTap: () {
                          if (widget.onOpenLocationSearch != null) {
                            widget.onOpenLocationSearch!(
                              LocationField.destination,
                            );
                            return;
                          }
                          setState(() {
                            _showDestinationSuggestions = true;
                            _showPickupSuggestions = false;
                          });
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: StitchSpace.sm),
                Semantics(
                  button: true,
                  label: 'Swap pickup and destination',
                  child: Material(
                    color: palette[StitchColor.surfaceContainer],
                    shape: const CircleBorder(),
                    child: SizedBox(
                      width: StitchSpace.touchTarget,
                      height: StitchSpace.touchTarget,
                      child: IconButton(
                        tooltip: 'Swap pickup and destination',
                        onPressed: _swap,
                        icon: Icon(
                          Icons.swap_vert_rounded,
                          size: StitchSpace.icon,
                          color: palette[StitchColor.onSurfaceVariant],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_showPickupSuggestions && _pickupSuggestions.isNotEmpty)
            _SuggestionList(
              suggestions: _pickupSuggestions,
              onSelect: _selectPickup,
            ),
          if (_showDestinationSuggestions && _destinationSuggestions.isNotEmpty)
            _SuggestionList(
              suggestions: _destinationSuggestions,
              onSelect: _selectDestination,
            ),
        ],
      ),
    );
  }
}

class _FieldRow extends StatelessWidget {
  const _FieldRow({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.hint,
    required this.controller,
    required this.focusNode,
    this.readOnly = false,
    required this.onChanged,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final String hint;
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool readOnly;
  final ValueChanged<String> onChanged;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: StitchSpace.touchTarget),
      child: Row(
        children: [
          Icon(icon, size: StitchSpace.lg + 2, color: iconColor),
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
                Semantics(
                  label: label,
                  textField: true,
                  child: TextField(
                    controller: controller,
                    focusNode: focusNode,
                    readOnly: readOnly,
                    onChanged: onChanged,
                    onTap: onTap,
                    maxLines: 1,
                    style: StitchText.titleMd.copyWith(
                      color: palette[StitchColor.onSurface],
                    ),
                    decoration: InputDecoration(
                      hintText: hint,
                      hintStyle: StitchText.titleMd.copyWith(
                        color: palette[StitchColor.outline],
                      ),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SuggestionList extends StatelessWidget {
  const _SuggestionList({required this.suggestions, required this.onSelect});

  final List<LocationSuggestion> suggestions;
  final ValueChanged<LocationSuggestion> onSelect;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(
        StitchSpace.lg,
        StitchSpace.xs,
        StitchSpace.lg,
        0,
      ),
      constraints: const BoxConstraints(maxHeight: 250),
      decoration: BoxDecoration(
        color: palette.brightness == Brightness.light
            ? palette[StitchColor.surfaceContainerLowest]
            : palette[StitchColor.surfaceContainer],
        borderRadius: StitchRadius.md,
        border: Border.all(
          color: palette[StitchColor.outlineVariant].withValues(alpha: 0.6),
        ),
      ),
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(vertical: StitchSpace.xs),
        shrinkWrap: true,
        itemCount: suggestions.length,
        separatorBuilder: (_, _) => Divider(
          height: StitchSpace.divider,
          color: palette[StitchColor.outlineVariant].withValues(alpha: 0.5),
        ),
        itemBuilder: (context, index) {
          final s = suggestions[index];
          return InkWell(
            onTap: () => onSelect(s),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: StitchSpace.touchTarget,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: StitchSpace.lg,
                  vertical: StitchSpace.sm,
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.location_on_outlined,
                      size: StitchSpace.icon,
                      color: palette[StitchColor.onSurfaceVariant],
                    ),
                    const SizedBox(width: StitchSpace.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.mainText,
                            style: StitchText.labelLg.copyWith(
                              color: palette[StitchColor.onSurface],
                            ),
                          ),
                          if (s.secondaryText.isNotEmpty)
                            Text(
                              s.secondaryText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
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
          );
        },
      ),
    );
  }
}
