import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:mride/core/services/location.dart';
import 'package:mride/core/services/location_cache.dart';
import 'package:mride/core/services/ride.dart';
import 'package:mride/shared/themes/app_colors.dart';
import 'package:mride/features/home/presentation/bloc/home_cubit.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';

class RideOfferForm extends StatefulWidget {
  final bool shouldClose;

  const RideOfferForm({super.key, this.shouldClose = false});

  @override
  State<RideOfferForm> createState() => _RideOfferFormState();
}

class _RideOfferFormState extends State<RideOfferForm>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _fadeAnimation;

  final _formKey = GlobalKey<FormState>();
  final _departureController = TextEditingController();
  final _destinationController = TextEditingController();
  final _seatsController = TextEditingController();
  final _priceController = TextEditingController();
  final _carNameController = TextEditingController();
  final _carNumberController = TextEditingController();

  final GoogleMapsLocationService _locationService =
      GoogleMapsLocationService();
  final RideService _rideService = RideService();

  DateTime? _selectedDateTime;
  final bool _isExpanded = true;
  bool _isCreatingRide = false;

  List<LocationSuggestion> _departureSuggestions = [];
  List<LocationSuggestion> _destinationSuggestions = [];
  LocationSuggestion? _selectedDeparture;
  LocationSuggestion? _selectedDestination;

  DistanceInfo? _distanceInfo;
  bool _isCalculatingDistance = false;

  final FocusNode _departureFocus = FocusNode();
  final FocusNode _destinationFocus = FocusNode();

  BitmapDescriptor? _departureMarkerIcon;
  BitmapDescriptor? _destinationMarkerIcon;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _slideAnimation = Tween<Offset>(begin: const Offset(0, 1), end: Offset.zero)
        .animate(
          CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
        );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
    );

    _animationController.forward();
    _initializeMarkerIcons();
  }

  Future<void> _initializeMarkerIcons() async {
    _departureMarkerIcon = await _createCustomMarker(
      color: Colors.green,
      text: 'A',
    );
    _destinationMarkerIcon = await _createCustomMarker(
      color: Colors.red,
      text: 'B',
    );
  }

  Future<BitmapDescriptor> _createCustomMarker({
    required Color color,
    required String text,
  }) async {
    if (color == Colors.green) {
      return BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen);
    } else {
      return BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed);
    }
  }

  @override
  void didUpdateWidget(RideOfferForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.shouldClose && widget.shouldClose) {
      _animationController.reverse();
    } else if (oldWidget.shouldClose && !widget.shouldClose) {
      _animationController.forward();
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    _departureController.dispose();
    _destinationController.dispose();
    _seatsController.dispose();
    _priceController.dispose();
    _carNameController.dispose();
    _carNumberController.dispose();
    _departureFocus.dispose();
    _destinationFocus.dispose();
    _locationService.dispose();
    super.dispose();
  }

  void _onDepartureChanged(String value) {
    if (value.trim().isEmpty) {
      setState(() {
        _departureSuggestions = [];
        _selectedDeparture = null;
        _distanceInfo = null;
      });
      _clearRoute();
      return;
    }

    _locationService.getCachedLocationSuggestions(value).then((
      cachedSuggestions,
    ) {
      if (cachedSuggestions != null && cachedSuggestions.isNotEmpty) {
        setState(() {
          _departureSuggestions = cachedSuggestions;
        });
      }
    });

    _locationService.searchLocationsWithDebounce(value, (suggestions) {
      setState(() {
        _departureSuggestions = suggestions;
      });
    });
  }

  void _onDestinationChanged(String value) {
    if (value.trim().isEmpty) {
      setState(() {
        _destinationSuggestions = [];
        _selectedDestination = null;
        _distanceInfo = null;
      });
      _clearRoute();
      return;
    }

    _locationService.getCachedLocationSuggestions(value).then((
      cachedSuggestions,
    ) {
      if (cachedSuggestions != null && cachedSuggestions.isNotEmpty) {
        setState(() {
          _destinationSuggestions = cachedSuggestions;
        });
      }
    });

    _locationService.searchLocationsWithDebounce(value, (suggestions) {
      setState(() {
        _destinationSuggestions = suggestions;
      });
    });
  }

  void _selectDeparture(LocationSuggestion suggestion) {
    String cleanDescription = _getCleanLocationDescription(suggestion);

    setState(() {
      _departureController.text = suggestion.description;
      _selectedDeparture = LocationSuggestion(
        placeId: suggestion.placeId,
        description: cleanDescription,
        mainText: suggestion.mainText,
        secondaryText: suggestion.secondaryText,
        latitude: suggestion.latitude,
        longitude: suggestion.longitude,
      );
      _departureSuggestions = [];
    });
    _departureFocus.unfocus();

    if (suggestion.latitude != null && suggestion.longitude != null) {
      _addDepartureMarker(suggestion);
      _zoomToLocation(suggestion.latitude!, suggestion.longitude!);
    }

    _calculateDistance();
  }

  void _selectDestination(LocationSuggestion suggestion) {
    String cleanDescription = _getCleanLocationDescription(suggestion);

    setState(() {
      _destinationController.text = suggestion.description;
      _selectedDestination = LocationSuggestion(
        placeId: suggestion.placeId,
        description: cleanDescription,
        mainText: suggestion.mainText,
        secondaryText: suggestion.secondaryText,
        latitude: suggestion.latitude,
        longitude: suggestion.longitude,
      );
      _destinationSuggestions = [];
    });
    _destinationFocus.unfocus();

    if (suggestion.latitude != null && suggestion.longitude != null) {
      _addDestinationMarker(suggestion);
      _zoomToLocation(suggestion.latitude!, suggestion.longitude!);
    }

    _calculateDistance();
  }

  Future<void> _zoomToLocation(double latitude, double longitude) async {
    final homeCubit = BlocProvider.of<HomeCubit>(context);
    final mapController = homeCubit.mapController;

    if (mapController != null) {
      final cameraPosition = CameraPosition(
        target: LatLng(latitude, longitude),
        zoom: 16.0,
      );

      await mapController.animateCamera(
        CameraUpdate.newCameraPosition(cameraPosition),
      );
    }
  }

  String _getCleanLocationDescription(LocationSuggestion suggestion) {
    String original = suggestion.description;
    String description = original;

    description = description
        .replaceAll(RegExp(r'Plot\s+[^,]+,?\s*', caseSensitive: false), '')
        .replaceAll(RegExp(r'Building\s+[^,]+,?\s*', caseSensitive: false), '')
        .replaceAll(RegExp(r'Block\s+[^,]+,?\s*', caseSensitive: false), '')
        .replaceAll(RegExp(r'Site\s+\d+,?\s*', caseSensitive: false), '')
        .replaceAll(
          RegExp(r'Industrial\s+Area[^,]*,?\s*', caseSensitive: false),
          '',
        )
        .replaceAll(RegExp(r'\d{6}'), '')
        .replaceAll(RegExp(r',\s*,'), ',')
        .replaceAll(RegExp(r'^,\s*|,\s*$'), '')
        .trim();

    List<String> parts = description.split(',').map((e) => e.trim()).toList();
    if (parts.length > 3) {
      parts = parts.take(3).toList();
    }

    String cleaned = parts.join(', ');

    debugPrint('🔍 Original: $original');
    debugPrint('🔍 Cleaned: $cleaned');

    return cleaned;
  }

  void _addDepartureMarker(LocationSuggestion suggestion) {
    final homeCubit = BlocProvider.of<HomeCubit>(context);
    final marker = Marker(
      markerId: const MarkerId('departure_location'),
      position: LatLng(suggestion.latitude!, suggestion.longitude!),
      infoWindow: InfoWindow(
        title: 'Starting Point',
        snippet: suggestion.mainText,
      ),
      icon:
          _departureMarkerIcon ??
          BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
    );
    homeCubit.addMarker(marker);
  }

  void _addDestinationMarker(LocationSuggestion suggestion) {
    final homeCubit = BlocProvider.of<HomeCubit>(context);
    final marker = Marker(
      markerId: const MarkerId('destination_location'),
      position: LatLng(suggestion.latitude!, suggestion.longitude!),
      infoWindow: InfoWindow(
        title: 'Destination',
        snippet: suggestion.mainText,
      ),
      icon:
          _destinationMarkerIcon ??
          BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
    );
    homeCubit.addMarker(marker);
  }

  Future<void> _calculateDistance() async {
    if (_selectedDeparture == null || _selectedDestination == null) return;

    setState(() {
      _isCalculatingDistance = true;
    });

    try {
      final distanceInfo = await _locationService.getDistanceMatrix(
        _selectedDeparture!.description,
        _selectedDestination!.description,
      );

      setState(() {
        _distanceInfo = distanceInfo;
        _isCalculatingDistance = false;
      });

      if (_selectedDeparture!.latitude != null &&
          _selectedDeparture!.longitude != null &&
          _selectedDestination!.latitude != null &&
          _selectedDestination!.longitude != null) {
        await _drawRoute();

        final homeCubit = BlocProvider.of<HomeCubit>(context);
        await homeCubit.fitMarkersInView({
          'departure_location',
          'destination_location',
        });
      }
    } catch (e) {
      setState(() {
        _isCalculatingDistance = false;
      });
      debugPrint('Distance calculation error: $e');
    }
  }

  Future<void> _drawRoute() async {
    if (_selectedDeparture == null || _selectedDestination == null) return;

    try {
      final route = await _locationService.getDirectionsRoute(
        _selectedDeparture!,
        _selectedDestination!,
      );

      if (route != null) {
        final homeCubit = BlocProvider.of<HomeCubit>(context);
        await homeCubit.addPolyline(route);
      }
    } catch (e) {
      debugPrint('Route drawing error: $e');
    }
  }

  void _clearRoute() {
    final homeCubit = BlocProvider.of<HomeCubit>(context);
    homeCubit.clearRouteMarkers();
    homeCubit.clearPolylines();
  }

  Future<void> _selectDateTime() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: now.add(const Duration(hours: 1)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 30)),
    );

    if (date != null) {
      final time = await showTimePicker(
        context: context,
        initialTime: TimeOfDay(
          hour: now.hour + 1 > 23 ? 0 : now.hour + 1,
          minute: now.minute,
        ),
      );

      if (time != null) {
        setState(() {
          _selectedDateTime = DateTime(
            date.year,
            date.month,
            date.day,
            time.hour,
            time.minute,
          );
        });
      }
    }
  }

  void _showAwesomeSnackbar({
    required String title,
    required String message,
    required ContentType contentType,
  }) {
    final snackBar = SnackBar(
      elevation: 0,
      behavior: SnackBarBehavior.floating,
      backgroundColor: Colors.transparent,
      content: AwesomeSnackbarContent(
        title: title,
        message: message,
        contentType: contentType,
      ),
    );

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(snackBar);
  }

  Future<void> _submitForm() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedDateTime == null) {
      _showAwesomeSnackbar(
        title: 'Missing Information',
        message: 'Please select departure date and time',
        contentType: ContentType.warning,
      );
      return;
    }
    if (_selectedDeparture == null || _selectedDestination == null) {
      _showAwesomeSnackbar(
        title: 'Invalid Locations',
        message: 'Please select valid departure and destination locations',
        contentType: ContentType.warning,
      );
      return;
    }

    String cleanFromLocation = _getCleanLocationDescription(
      _selectedDeparture!,
    );
    String cleanToLocation = _getCleanLocationDescription(
      _selectedDestination!,
    );

    setState(() {
      _isCreatingRide = true;
    });

    try {
      final success = await _rideService.createRide(
        carNumber: _carNumberController.text.trim(),
        carModel: _carNameController.text.trim(),
        passengerCount: int.parse(_seatsController.text.trim()),
        price: double.parse(_priceController.text.trim()),
        fromLocation: cleanFromLocation,
        toLocation: cleanToLocation,
        departureTime: _selectedDateTime!,
      );

      if (success) {
        _showAwesomeSnackbar(
          title: 'Success!',
          message: 'Your ride offer has been created successfully',
          contentType: ContentType.success,
        );
        _clearForm();
      } else {
        throw Exception('Failed to create ride offer');
      }
    } catch (e) {
      _showAwesomeSnackbar(
        title: 'Error',
        message: 'Failed to create ride: ${e.toString()}',
        contentType: ContentType.failure,
      );
    } finally {
      setState(() {
        _isCreatingRide = false;
      });
    }
  }

  void _clearForm() {
    _departureController.clear();
    _destinationController.clear();
    _seatsController.clear();
    _priceController.clear();
    _carNameController.clear();
    _carNumberController.clear();
    setState(() {
      _selectedDateTime = null;
      _selectedDeparture = null;
      _selectedDestination = null;
      _distanceInfo = null;
      _departureSuggestions = [];
      _destinationSuggestions = [];
    });
    _clearRoute();
  }

  Widget _buildLocationField({
    required TextEditingController controller,
    required FocusNode focusNode,
    required String label,
    required IconData icon,
    required Function(String) onChanged,
    required List<LocationSuggestion> suggestions,
    required Function(LocationSuggestion) onSuggestionTap,
    String? Function(String?)? validator,
  }) {
    final shad = ShadTheme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextFormField(
          controller: controller,
          focusNode: focusNode,
          onChanged: onChanged,
          decoration: InputDecoration(
            labelText: label,
            labelStyle: shad.textTheme.muted,
            prefixIcon: Icon(icon, color: const Color(0xFF2A2A4E)),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFF2A2A4E)),
            ),
          ),
          validator: validator,
        ),
        if (suggestions.isNotEmpty && focusNode.hasFocus)
          Container(
            margin: const EdgeInsets.only(top: 4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            constraints: const BoxConstraints(maxHeight: 200),
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: suggestions.length,
              itemBuilder: (context, index) {
                final suggestion = suggestions[index];
                return ListTile(
                  dense: true,
                  leading: const Icon(Icons.location_on, size: 16),
                  title: Text(suggestion.mainText),
                  subtitle: Text(
                    suggestion.secondaryText,
                    style: shad.textTheme.small,
                  ),
                  onTap: () => onSuggestionTap(suggestion),
                );
              },
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final shad = ShadTheme.of(context);

    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: SlideTransition(
        position: _slideAnimation,
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 10,
                  offset: Offset(0, -2),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  margin: const EdgeInsets.only(top: 8),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),

                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('CREATE RIDE', style: shad.textTheme.h3),
                      if (_distanceInfo != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.blue600.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '${_distanceInfo!.distance} • ${_distanceInfo!.duration}',
                            style: shad.textTheme.small.copyWith(
                              color: AppColors.blue600,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      if (_isCalculatingDistance)
                        const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                    ],
                  ),
                ),

                if (_isExpanded)
                  Container(
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.of(context).size.height * 0.6,
                    ),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: _carNameController,
                                    decoration: InputDecoration(
                                      labelText: 'Car Name',
                                      labelStyle: shad.textTheme.muted,
                                      prefixIcon: const Icon(
                                        Icons.directions_car_outlined,
                                        color: Color(0xFF2A2A4E),
                                      ),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      focusedBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(10),
                                        borderSide: const BorderSide(
                                          color: Color(0xFF2A2A4E),
                                        ),
                                      ),
                                    ),
                                    validator: (value) {
                                      if (value == null || value.isEmpty) {
                                        return 'Please enter Car Name';
                                      }
                                      return null;
                                    },
                                  ),
                                ),

                                const SizedBox(width: 16),

                                Expanded(
                                  child: TextFormField(
                                    controller: _carNumberController,
                                    decoration: InputDecoration(
                                      labelText: 'Car Number',
                                      labelStyle: shad.textTheme.muted,
                                      prefixIcon: const Icon(
                                        Icons.confirmation_number_outlined,
                                        color: Color(0xFF2A2A4E),
                                      ),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      focusedBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(10),
                                        borderSide: const BorderSide(
                                          color: Color(0xFF2A2A4E),
                                        ),
                                      ),
                                    ),
                                    validator: (value) {
                                      if (value == null || value.isEmpty) {
                                        return 'Please enter Car Number';
                                      }
                                      return null;
                                    },
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 16),

                            _buildLocationField(
                              controller: _departureController,
                              focusNode: _departureFocus,
                              label: 'Starting Point',
                              icon: Icons.my_location,
                              onChanged: _onDepartureChanged,
                              suggestions: _departureSuggestions,
                              onSuggestionTap: _selectDeparture,
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Please enter departure location';
                                }
                                if (_selectedDeparture == null) {
                                  return 'Please select a location from suggestions';
                                }
                                return null;
                              },
                            ),

                            const SizedBox(height: 16),

                            _buildLocationField(
                              controller: _destinationController,
                              focusNode: _destinationFocus,
                              label: 'Destination',
                              icon: Icons.location_on,
                              onChanged: _onDestinationChanged,
                              suggestions: _destinationSuggestions,
                              onSuggestionTap: _selectDestination,
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Please enter destination';
                                }
                                if (_selectedDestination == null) {
                                  return 'Please select a location from suggestions';
                                }
                                return null;
                              },
                            ),

                            const SizedBox(height: 16),

                            GestureDetector(
                              onTap: _selectDateTime,
                              child: Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  border: Border.all(color: Colors.black),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.schedule,
                                      color: Colors.black,
                                      weight: 5,
                                      size: 20,
                                    ),
                                    const SizedBox(width: 12),
                                    Text(
                                      _selectedDateTime != null
                                          ? '${_selectedDateTime!.day}/${_selectedDateTime!.month}/${_selectedDateTime!.year} at ${_selectedDateTime!.hour.toString().padLeft(2, '0')}:${_selectedDateTime!.minute.toString().padLeft(2, '0')}'
                                          : 'Select Date & Time',
                                      style: _selectedDateTime != null
                                          ? shad.textTheme.small
                                          : shad.textTheme.muted,
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            const SizedBox(height: 16),

                            Row(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: _seatsController,
                                    keyboardType: TextInputType.number,
                                    decoration: InputDecoration(
                                      labelText: 'Seats',
                                      labelStyle: shad.textTheme.muted,
                                      prefixIcon: const Icon(
                                        Icons
                                            .airline_seat_recline_extra_outlined,
                                        color: Color(0xFF2A2A4E),
                                      ),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      focusedBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(10),
                                        borderSide: const BorderSide(
                                          color: Color(0xFF2A2A4E),
                                        ),
                                      ),
                                    ),
                                    validator: (value) {
                                      if (value == null || value.isEmpty) {
                                        return 'Required';
                                      }
                                      final seats = int.tryParse(value);
                                      if (seats == null ||
                                          seats < 1 ||
                                          seats > 8) {
                                        return 'Enter 1-8 seats';
                                      }
                                      return null;
                                    },
                                  ),
                                ),

                                const SizedBox(width: 16),

                                Expanded(
                                  child: TextFormField(
                                    controller: _priceController,
                                    keyboardType: TextInputType.number,
                                    decoration: InputDecoration(
                                      labelText: 'Price',
                                      labelStyle: shad.textTheme.muted,
                                      prefixIcon: const Icon(
                                        Icons.currency_rupee,
                                        color: Color(0xFF2A2A4E),
                                      ),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      focusedBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(10),
                                        borderSide: const BorderSide(
                                          color: Color(0xFF2A2A4E),
                                        ),
                                      ),
                                    ),
                                    validator: (value) {
                                      if (value == null || value.isEmpty) {
                                        return 'Required';
                                      }
                                      final price = double.tryParse(value);
                                      if (price == null || price <= 0) {
                                        return 'Enter valid price';
                                      }
                                      return null;
                                    },
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 20),

                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                onPressed: _isCreatingRide ? null : _submitForm,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.blue600,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 16,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  disabledBackgroundColor: Colors.grey[300],
                                ),
                                child: _isCreatingRide
                                    ? const SizedBox(
                                        height: 20,
                                        width: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          valueColor:
                                              AlwaysStoppedAnimation<Color>(
                                                Colors.white,
                                              ),
                                        ),
                                      )
                                    : Text(
                                        'CREATE',
                                        style: shad.textTheme.h4.copyWith(
                                          color: Colors.white,
                                        ),
                                      ),
                              ),
                            ),
                            const SizedBox(height: 45),
                          ],
                        ),
                      ),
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
