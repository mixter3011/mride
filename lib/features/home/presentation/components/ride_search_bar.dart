import 'package:flutter/material.dart';
import 'package:mride/core/services/location.dart';

import '../../../../core/services/location_cache.dart';
import '../../../../shared/themes/app_colors.dart';

class RideSearchBar extends StatefulWidget {
  final Function(LocationSuggestion pickup, LocationSuggestion destination)?
  onSearch;
  final Function(String from, String to)? onTextSearch;
  final VoidCallback? onFieldsFilled;

  const RideSearchBar({
    super.key,
    this.onSearch,
    this.onTextSearch,
    this.onFieldsFilled,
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

  @override
  void initState() {
    super.initState();
    _pickupFocus.addListener(_onPickupFocusChange);
    _destinationFocus.addListener(_onDestinationFocusChange);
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
        if (mounted) {
          setState(() => _showPickupSuggestions = false);
        }
      });
    }
  }

  void _onDestinationFocusChange() {
    if (!_destinationFocus.hasFocus) {
      Future.delayed(const Duration(milliseconds: 200), () {
        if (mounted) {
          setState(() => _showDestinationSuggestions = false);
        }
      });
    }
  }

  bool get hasValidLocations =>
      _pickupController.text.trim().isNotEmpty &&
      _destinationController.text.trim().isNotEmpty;

  String get pickupText => _pickupController.text.trim();
  String get destinationText => _destinationController.text.trim();

  void _onPickupChanged(String value) {
    setState(() => _showPickupSuggestions = true);

    if (value.trim().isEmpty) {
      setState(() {
        _pickupSuggestions = [];
      });
      return;
    }

    _locationService.getCachedLocationSuggestions(value).then((cached) {
      if (cached != null && cached.isNotEmpty && mounted) {
        setState(() => _pickupSuggestions = cached);
      }
    });

    _locationService.searchLocationsWithDebounce(value, (suggestions) {
      if (mounted) {
        setState(() => _pickupSuggestions = suggestions);
      }
    });
  }

  void _onDestinationChanged(String value) {
    setState(() => _showDestinationSuggestions = true);

    if (value.trim().isEmpty) {
      setState(() {
        _destinationSuggestions = [];
      });
      return;
    }

    _locationService.getCachedLocationSuggestions(value).then((cached) {
      if (cached != null && cached.isNotEmpty && mounted) {
        setState(() => _destinationSuggestions = cached);
      }
    });

    _locationService.searchLocationsWithDebounce(value, (suggestions) {
      if (mounted) {
        setState(() => _destinationSuggestions = suggestions);
      }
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

  void _clearSuggestions() {
    if (mounted) {
      setState(() {
        _showPickupSuggestions = false;
        _showDestinationSuggestions = false;
      });
    }
  }

  void performSearch() {
    if (!hasValidLocations) return;

    final pickupMain = pickupText.split(',').first.trim();
    final destinationMain = destinationText.split(',').first.trim();

    widget.onTextSearch?.call(pickupMain, destinationMain);
  }

  Widget _buildSuggestionsList(
    List<LocationSuggestion> suggestions,
    Function(LocationSuggestion) onSelect,
  ) {
    if (suggestions.isEmpty) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.only(top: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      constraints: const BoxConstraints(maxHeight: 250),
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(vertical: 4),
        shrinkWrap: true,
        itemCount: suggestions.length,
        separatorBuilder: (context, index) => Divider(
          height: 1,
          color: Colors.grey[200],
          indent: 16,
          endIndent: 16,
        ),
        itemBuilder: (context, index) {
          final suggestion = suggestions[index];
          return InkWell(
            onTap: () => onSelect(suggestion),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Icon(Icons.location_on, color: Colors.grey[600], size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          suggestion.mainText,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: Colors.black87,
                          ),
                        ),
                        if (suggestion.secondaryText.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            suggestion.secondaryText,
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.grey[600],
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        _pickupFocus.unfocus();
        _destinationFocus.unfocus();
        _clearSuggestions();
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            onTap: () {},
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.08),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Stack(
                children: [
                  Positioned(
                    left: 32,
                    top: 24,
                    bottom: 24,
                    child: Container(
                      width: 0.75,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(1),
                      ),
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: AppColors.white,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.15),
                                    blurRadius: 6,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Center(
                                child: Container(
                                  width: 22,
                                  height: 22,
                                  decoration: const BoxDecoration(
                                    color: Colors.cyan,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.arrow_downward_rounded,
                                    size: 14,
                                    color: AppColors.white,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Pickup point',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: Colors.grey[600],
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  TextField(
                                    controller: _pickupController,
                                    focusNode: _pickupFocus,
                                    onChanged: _onPickupChanged,
                                    onTap: () {
                                      setState(() {
                                        _showPickupSuggestions = true;
                                        _showDestinationSuggestions = false;
                                      });
                                    },
                                    decoration: InputDecoration(
                                      hintText: 'Sector 31, Faridabad, Haryana',
                                      hintStyle: TextStyle(
                                        color: Colors.grey.withOpacity(0.5),
                                      ),
                                      border: InputBorder.none,
                                      isDense: true,
                                      contentPadding: EdgeInsets.zero,
                                    ),
                                    style: const TextStyle(
                                      fontSize: 15,
                                      color: Colors.black87,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 55),
                        child: Divider(height: 1, color: Colors.grey[200]),
                      ),

                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.15),
                                    blurRadius: 6,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.location_on,
                                color: Colors.grey,
                                size: 18,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Where to go?',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: Colors.grey[600],
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  TextField(
                                    controller: _destinationController,
                                    focusNode: _destinationFocus,
                                    onChanged: _onDestinationChanged,
                                    onTap: () {
                                      setState(() {
                                        _showDestinationSuggestions = true;
                                        _showPickupSuggestions = false;
                                      });
                                    },
                                    decoration: InputDecoration(
                                      hintText: 'Manav Rachna International',
                                      hintStyle: TextStyle(
                                        color: Colors.grey.withOpacity(0.5),
                                      ),
                                      border: InputBorder.none,
                                      isDense: true,
                                      contentPadding: EdgeInsets.zero,
                                    ),
                                    style: const TextStyle(
                                      fontSize: 15,
                                      color: Colors.black87,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          if (_showPickupSuggestions && _pickupSuggestions.isNotEmpty)
            GestureDetector(
              onTap: () {},
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _buildSuggestionsList(_pickupSuggestions, _selectPickup),
              ),
            ),

          if (_showDestinationSuggestions && _destinationSuggestions.isNotEmpty)
            GestureDetector(
              onTap: () {},
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _buildSuggestionsList(
                  _destinationSuggestions,
                  _selectDestination,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
