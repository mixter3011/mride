import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mride/core/services/location.dart';
import 'package:mride/features/subscriptions/presentation/bloc/subscription_cubit.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:intl/intl.dart';
import '../../../../core/services/location_cache.dart';
import 'package:mride/shared/themes/app_colors.dart';

class CreateSubscriptionForm extends StatefulWidget {
  final VoidCallback? onClose;

  const CreateSubscriptionForm({super.key, this.onClose});

  @override
  State<CreateSubscriptionForm> createState() => _CreateSubscriptionFormState();
}

class _CreateSubscriptionFormState extends State<CreateSubscriptionForm>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _fadeAnimation;

  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _carNameController = TextEditingController();
  final _carNumberController = TextEditingController();
  final _seatsController = TextEditingController();
  final _priceController = TextEditingController();
  final _departureController = TextEditingController();
  final _destinationController = TextEditingController();
  final _notificationTimeController = TextEditingController(text: '30');

  final GoogleMapsLocationService _locationService =
      GoogleMapsLocationService();

  List<LocationSuggestion> _departureSuggestions = [];
  List<LocationSuggestion> _destinationSuggestions = [];
  LocationSuggestion? _selectedDeparture;
  LocationSuggestion? _selectedDestination;

  final FocusNode _departureFocus = FocusNode();
  final FocusNode _destinationFocus = FocusNode();
  final FocusNode _seatsFocus = FocusNode();
  final FocusNode _priceFocus = FocusNode();
  final FocusNode _notificationFocus = FocusNode();

  DateTime? _startDate;
  DateTime? _endDate;
  TimeOfDay? _departureTime;

  final List<String> _weekDays = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];
  final Set<String> _selectedDays = {};
  final Map<String, String> _dayMap = {
    'Mon': 'Monday',
    'Tue': 'Tuesday',
    'Wed': 'Wednesday',
    'Thu': 'Thursday',
    'Fri': 'Friday',
    'Sat': 'Saturday',
    'Sun': 'Sunday',
  };

  bool _isCreating = false;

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
  }

  @override
  void dispose() {
    _animationController.dispose();
    _titleController.dispose();
    _carNameController.dispose();
    _carNumberController.dispose();
    _seatsController.dispose();
    _priceController.dispose();
    _departureController.dispose();
    _destinationController.dispose();
    _notificationTimeController.dispose();
    _departureFocus.dispose();
    _destinationFocus.dispose();
    _seatsFocus.dispose();
    _priceFocus.dispose();
    _notificationFocus.dispose();
    _locationService.dispose();
    super.dispose();
  }

  void _onDepartureChanged(String value) {
    if (value.trim().isEmpty) {
      setState(() {
        _departureSuggestions = [];
        _selectedDeparture = null;
      });
      return;
    }

    _locationService.getCachedLocationSuggestions(value).then((cached) {
      if (cached != null && cached.isNotEmpty) {
        setState(() => _departureSuggestions = cached);
      }
    });

    _locationService.searchLocationsWithDebounce(value, (suggestions) {
      setState(() => _departureSuggestions = suggestions);
    });
  }

  void _onDestinationChanged(String value) {
    if (value.trim().isEmpty) {
      setState(() {
        _destinationSuggestions = [];
        _selectedDestination = null;
      });
      return;
    }

    _locationService.getCachedLocationSuggestions(value).then((cached) {
      if (cached != null && cached.isNotEmpty) {
        setState(() => _destinationSuggestions = cached);
      }
    });

    _locationService.searchLocationsWithDebounce(value, (suggestions) {
      setState(() => _destinationSuggestions = suggestions);
    });
  }

  void _selectDeparture(LocationSuggestion suggestion) {
    setState(() {
      _departureController.text = suggestion.description;
      _selectedDeparture = suggestion;
      _departureSuggestions = [];
    });
    _departureFocus.unfocus();
  }

  void _selectDestination(LocationSuggestion suggestion) {
    setState(() {
      _destinationController.text = suggestion.description;
      _selectedDestination = suggestion;
      _destinationSuggestions = [];
    });
    _destinationFocus.unfocus();
  }

  Future<void> _selectStartDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (date != null) {
      setState(() => _startDate = date);
    }
  }

  Future<void> _selectEndDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _startDate ?? DateTime.now(),
      firstDate: _startDate ?? DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 730)),
    );
    if (date != null) {
      setState(() => _endDate = date);
    }
  }

  Future<void> _selectDepartureTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (time != null) {
      setState(() => _departureTime = time);
    }
  }

  Future<void> _submitForm() async {
    if (!_formKey.currentState!.validate()) return;

    if (_startDate == null) {
      _showSnackbar('Please select start date', Colors.orange);
      return;
    }
    if (_departureTime == null) {
      _showSnackbar('Please select departure time', Colors.orange);
      return;
    }
    if (_selectedDays.isEmpty) {
      _showSnackbar('Please select at least one day', Colors.orange);
      return;
    }
    if (_selectedDeparture == null || _selectedDestination == null) {
      _showSnackbar('Please select valid locations', Colors.orange);
      return;
    }

    setState(() => _isCreating = true);

    try {
      final departureTimeStr =
          '${_departureTime!.hour.toString().padLeft(2, '0')}:${_departureTime!.minute.toString().padLeft(2, '0')}';

      final fullDayNames = _selectedDays.map((day) => _dayMap[day]!).toList();

      await context.read<SubscriptionCubit>().createSubscription(
        title: _titleController.text.trim(),
        description: '',
        carNumber: _carNumberController.text.trim(),
        carModel: _carNameController.text.trim(),
        passengerCount: int.parse(_seatsController.text.trim()),
        price: double.parse(_priceController.text.trim()),
        fromLocation: _selectedDeparture!.description,
        toLocation: _selectedDestination!.description,
        departureTime: departureTimeStr,
        recurringDays: fullDayNames,
        startDate: _startDate!,
        endDate: _endDate,
        maxSubscribers: int.parse(_seatsController.text.trim()),
        notificationTime: int.parse(_notificationTimeController.text.trim()),
      );

      // Close form after successful creation
      if (mounted && widget.onClose != null) {
        widget.onClose!();
      }
    } catch (e) {
      if (mounted) {
        _showSnackbar('Failed to create subscription: $e', Colors.red);
      }
    } finally {
      if (mounted) {
        setState(() => _isCreating = false);
      }
    }
  }

  void _showSnackbar(String message, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Widget _buildLocationField({
    required TextEditingController controller,
    required FocusNode focusNode,
    required String label,
    required IconData icon,
    required Function(String) onChanged,
    required List<LocationSuggestion> suggestions,
    required Function(LocationSuggestion) onSelect,
  }) {
    final shad = ShadTheme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextFormField(
          controller: controller,
          focusNode: focusNode,
          onChanged: onChanged,
          textInputAction: TextInputAction.done,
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
          validator: (v) => v?.isEmpty ?? true ? 'Required' : null,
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
                  onTap: () => onSelect(suggestion),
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
                  child: Text('CREATE SUBSCRIPTION', style: shad.textTheme.h3),
                ),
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
                          TextFormField(
                            controller: _titleController,
                            textInputAction: TextInputAction.next,
                            decoration: InputDecoration(
                              labelText: 'Subscription title',
                              labelStyle: shad.textTheme.muted,
                              prefixIcon: const Icon(
                                Icons.title,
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
                            validator: (v) =>
                                v?.isEmpty ?? true ? 'Required' : null,
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: _carNameController,
                                  textInputAction: TextInputAction.next,
                                  decoration: InputDecoration(
                                    labelText: 'Car Model',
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
                                  validator: (v) =>
                                      v?.isEmpty ?? true ? 'Required' : null,
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: TextFormField(
                                  controller: _carNumberController,
                                  textInputAction: TextInputAction.next,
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
                                  validator: (v) =>
                                      v?.isEmpty ?? true ? 'Required' : null,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          _buildLocationField(
                            controller: _departureController,
                            focusNode: _departureFocus,
                            label: 'Departure Location',
                            icon: Icons.my_location,
                            onChanged: _onDepartureChanged,
                            suggestions: _departureSuggestions,
                            onSelect: _selectDeparture,
                          ),
                          const SizedBox(height: 16),
                          _buildLocationField(
                            controller: _destinationController,
                            focusNode: _destinationFocus,
                            label: 'Destination',
                            icon: Icons.location_on,
                            onChanged: _onDestinationChanged,
                            suggestions: _destinationSuggestions,
                            onSelect: _selectDestination,
                          ),
                          const SizedBox(height: 16),
                          GestureDetector(
                            onTap: _selectStartDate,
                            child: Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                border: Border.all(color: Colors.grey.shade400),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.calendar_today,
                                    color: Color(0xFF2A2A4E),
                                    size: 20,
                                  ),
                                  const SizedBox(width: 12),
                                  Text(
                                    _startDate != null
                                        ? 'Start: ${DateFormat('MMM dd, yyyy').format(_startDate!)}'
                                        : 'Select Start Date',
                                    style: _startDate != null
                                        ? shad.textTheme.small
                                        : shad.textTheme.muted,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          GestureDetector(
                            onTap: _selectEndDate,
                            child: Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                border: Border.all(color: Colors.grey.shade400),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.calendar_today,
                                    color: Color(0xFF2A2A4E),
                                    size: 20,
                                  ),
                                  const SizedBox(width: 12),
                                  Text(
                                    _endDate != null
                                        ? 'End: ${DateFormat('MMM dd, yyyy').format(_endDate!)}'
                                        : 'Select End Date (Optional)',
                                    style: _endDate != null
                                        ? shad.textTheme.small
                                        : shad.textTheme.muted,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          GestureDetector(
                            onTap: _selectDepartureTime,
                            child: Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                border: Border.all(color: Colors.grey.shade400),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.schedule,
                                    color: Color(0xFF2A2A4E),
                                    size: 20,
                                  ),
                                  const SizedBox(width: 12),
                                  Text(
                                    _departureTime != null
                                        ? '${_departureTime!.hour.toString().padLeft(2, '0')}:${_departureTime!.minute.toString().padLeft(2, '0')}'
                                        : 'Select Departure Time',
                                    style: _departureTime != null
                                        ? shad.textTheme.small
                                        : shad.textTheme.muted,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'Recurring Days',
                              style: shad.textTheme.small.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: _weekDays.map((day) {
                              final isSelected = _selectedDays.contains(day);
                              return FilterChip(
                                label: Text(day),
                                selected: isSelected,
                                onSelected: (selected) {
                                  setState(() {
                                    if (selected) {
                                      _selectedDays.add(day);
                                    } else {
                                      _selectedDays.remove(day);
                                    }
                                  });
                                },
                                selectedColor: const Color(0xFF2A2A4E),
                                labelStyle: TextStyle(
                                  color: isSelected
                                      ? Colors.white
                                      : Colors.black,
                                  fontSize: 12,
                                ),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: _seatsController,
                                  focusNode: _seatsFocus,
                                  keyboardType: TextInputType.number,
                                  textInputAction: TextInputAction.done,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                  onFieldSubmitted: (_) =>
                                      _seatsFocus.unfocus(),
                                  decoration: InputDecoration(
                                    labelText: 'Seats',
                                    labelStyle: shad.textTheme.muted,
                                    prefixIcon: const Icon(
                                      Icons.airline_seat_recline_extra_outlined,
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
                                  validator: (v) {
                                    if (v?.isEmpty ?? true) return 'Required';
                                    if (int.tryParse(v!) == null)
                                      return 'Invalid';
                                    return null;
                                  },
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: TextFormField(
                                  controller: _priceController,
                                  focusNode: _priceFocus,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  textInputAction: TextInputAction.done,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.allow(
                                      RegExp(r'^\d+\.?\d{0,2}'),
                                    ),
                                  ],
                                  onFieldSubmitted: (_) =>
                                      _priceFocus.unfocus(),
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
                                  validator: (v) {
                                    if (v?.isEmpty ?? true) return 'Required';
                                    if (double.tryParse(v!) == null)
                                      return 'Invalid';
                                    return null;
                                  },
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _notificationTimeController,
                            focusNode: _notificationFocus,
                            keyboardType: TextInputType.number,
                            textInputAction: TextInputAction.done,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            onFieldSubmitted: (_) =>
                                _notificationFocus.unfocus(),
                            decoration: InputDecoration(
                              labelText: 'Notify (min before)',
                              labelStyle: shad.textTheme.muted,
                              prefixIcon: const Icon(
                                Icons.notifications_outlined,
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
                            validator: (v) {
                              if (v?.isEmpty ?? true) return 'Required';
                              if (int.tryParse(v!) == null) return 'Invalid';
                              return null;
                            },
                          ),
                          const SizedBox(height: 20),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              onPressed: _isCreating ? null : _submitForm,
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
                              child: _isCreating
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
                                      'CREATE SUBSCRIPTION',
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
