import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mride/core/services/location.dart';
import 'package:mride/features/subscriptions/presentation/bloc/subscription_cubit.dart';

import '../../../../core/services/location_cache.dart';

class SubscriptionSearchSheet extends StatefulWidget {
  const SubscriptionSearchSheet({super.key});

  @override
  State<SubscriptionSearchSheet> createState() =>
      _SubscriptionSearchSheetState();
}

class _SubscriptionSearchSheetState extends State<SubscriptionSearchSheet> {
  final _fromController = TextEditingController();
  final _toController = TextEditingController();
  final GoogleMapsLocationService _locationService =
      GoogleMapsLocationService();

  List<LocationSuggestion> _fromSuggestions = [];
  List<LocationSuggestion> _toSuggestions = [];

  TimeOfDay? _selectedTime;
  String? _selectedDay;

  final List<String> _weekDays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  @override
  void dispose() {
    _fromController.dispose();
    _toController.dispose();
    _locationService.dispose();
    super.dispose();
  }

  void _onFromChanged(String value) {
    if (value.trim().isEmpty) {
      setState(() => _fromSuggestions = []);
      return;
    }

    _locationService.getCachedLocationSuggestions(value).then((cached) {
      if (cached != null && cached.isNotEmpty) {
        setState(() => _fromSuggestions = cached);
      }
    });

    _locationService.searchLocationsWithDebounce(value, (suggestions) {
      setState(() => _fromSuggestions = suggestions);
    });
  }

  void _onToChanged(String value) {
    if (value.trim().isEmpty) {
      setState(() => _toSuggestions = []);
      return;
    }

    _locationService.getCachedLocationSuggestions(value).then((cached) {
      if (cached != null && cached.isNotEmpty) {
        setState(() => _toSuggestions = cached);
      }
    });

    _locationService.searchLocationsWithDebounce(value, (suggestions) {
      setState(() => _toSuggestions = suggestions);
    });
  }

  void _selectTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (time != null) {
      setState(() => _selectedTime = time);
    }
  }

  void _search() {
    final fromText = _fromController.text.trim();
    final toText = _toController.text.trim();

    if (fromText.isEmpty &&
        toText.isEmpty &&
        _selectedTime == null &&
        _selectedDay == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter at least one search criteria'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    String? departureTime;
    if (_selectedTime != null) {
      departureTime =
          '${_selectedTime!.hour.toString().padLeft(2, '0')}:${_selectedTime!.minute.toString().padLeft(2, '0')}';
    }

    // Extract main location names for search
    final fromMain = fromText.isNotEmpty
        ? fromText.split(',').first.trim()
        : null;
    final toMain = toText.isNotEmpty ? toText.split(',').first.trim() : null;

    context.read<SubscriptionCubit>().searchSubscriptions(
      from: fromMain,
      to: toMain,
      departureTime: departureTime,
      weekDay: _selectedDay,
    );

    Navigator.pop(context);

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Search applied'),
        backgroundColor: Colors.green,
        duration: Duration(seconds: 1),
      ),
    );
  }

  void _clearFilters() {
    setState(() {
      _fromController.clear();
      _toController.clear();
      _selectedTime = null;
      _selectedDay = null;
      _fromSuggestions = [];
      _toSuggestions = [];
    });

    context.read<SubscriptionCubit>().loadAllSubscriptions();
    Navigator.pop(context);

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Filters cleared'),
        backgroundColor: Colors.blue,
        duration: Duration(seconds: 1),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(20),
          topRight: Radius.circular(20),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 4,
            margin: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Search Subscriptions',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close),
                        iconSize: 20,
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  _buildLocationField(
                    controller: _fromController,
                    label: 'From (e.g., Delhi, Gurugram)',
                    suggestions: _fromSuggestions,
                    onChanged: _onFromChanged,
                    onSelect: (suggestion) {
                      setState(() {
                        _fromController.text = suggestion.description;
                        _fromSuggestions = [];
                      });
                    },
                  ),
                  const SizedBox(height: 16),
                  _buildLocationField(
                    controller: _toController,
                    label: 'To (e.g., Noida, Faridabad)',
                    suggestions: _toSuggestions,
                    onChanged: _onToChanged,
                    onSelect: (suggestion) {
                      setState(() {
                        _toController.text = suggestion.description;
                        _toSuggestions = [];
                      });
                    },
                  ),
                  const SizedBox(height: 16),
                  InkWell(
                    onTap: _selectTime,
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey.shade300),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _selectedTime != null
                                ? '${_selectedTime!.hour.toString().padLeft(2, '0')}:${_selectedTime!.minute.toString().padLeft(2, '0')}'
                                : 'Departure Time (Optional)',
                            style: TextStyle(
                              fontSize: 16,
                              color: _selectedTime != null
                                  ? Colors.black
                                  : Colors.grey.shade600,
                            ),
                          ),
                          Icon(Icons.schedule, color: Colors.grey.shade600),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Select Day (Optional)',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _weekDays.map((day) {
                      final isSelected = _selectedDay == day;
                      return FilterChip(
                        label: Text(day),
                        selected: isSelected,
                        onSelected: (selected) {
                          setState(() {
                            _selectedDay = selected ? day : null;
                          });
                        },
                        selectedColor: const Color(0xFF2B2D42),
                        labelStyle: TextStyle(
                          color: isSelected ? Colors.white : Colors.black,
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _clearFilters,
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text('Clear All'),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: _search,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF2B2D42),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text('Search'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLocationField({
    required TextEditingController controller,
    required String label,
    required List<LocationSuggestion> suggestions,
    required Function(String) onChanged,
    required Function(LocationSuggestion) onSelect,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: controller,
          decoration: InputDecoration(
            labelText: label,
            prefixIcon: const Icon(Icons.location_on),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
          ),
          onChanged: onChanged,
        ),
        if (suggestions.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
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
                  leading: const Icon(Icons.location_on, size: 20),
                  title: Text(
                    suggestion.mainText,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  subtitle: Text(
                    suggestion.secondaryText,
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
                  onTap: () => onSelect(suggestion),
                );
              },
            ),
          ),
      ],
    );
  }
}
