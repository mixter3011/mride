import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:mride/core/services/ride.dart';
import 'package:mride/features/home/presentation/bloc/home_cubit.dart';
import 'package:mride/features/rides/presentation/components/ride_card.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens the legacy ride details sheet (restyled by F09).
void showHomeRideDetails(
  BuildContext context,
  RideData ride, {
  required bool isJoined,
}) {
  const GreetingComponent(
    userName: '',
    nearbyRides: [],
  )._showRideDetails(context, ride, isJoined);
}

class GreetingComponent extends StatelessWidget {
  final String userName;
  final List<RideData> nearbyRides;
  final List<RideData> joinedRides;
  final String? currentUserId;
  final List<RideData> searchResults;
  final bool isSearchMode;

  const GreetingComponent({
    super.key,
    required this.userName,
    required this.nearbyRides,
    this.joinedRides = const [],
    this.currentUserId,
    this.searchResults = const [],
    this.isSearchMode = false,
  });

  String getFormattedFirstName() {
    if (userName.trim().isEmpty) return '';
    String firstName = userName.trim().split(' ').first;
    return firstName[0].toUpperCase() + firstName.substring(1).toLowerCase();
  }

  String getDriverFirstName(String fullName) {
    if (fullName.trim().isEmpty) return '';
    String firstName = fullName.trim().split(' ').first;
    return firstName[0].toUpperCase() + firstName.substring(1).toLowerCase();
  }

  List<RideData> get filteredAndSortedRides {
    if (isSearchMode) {
      return searchResults;
    }

    final List<RideData> combined = [];

    final passengerRides = joinedRides.where((joinedRide) {
      if (currentUserId != null) {
        final rideUserId = joinedRide.ride.userId;
        final currentUserIntId = int.tryParse(currentUserId!);

        if (currentUserIntId != null && rideUserId == currentUserIntId) {
          return false;
        }

        return true;
      }
      return true;
    }).toList();

    combined.addAll(passengerRides);

    final filteredNearbyRides = nearbyRides.where((nearbyRide) {
      final isAlreadyJoined = joinedRides.any(
        (joinedRide) => joinedRide.ride.id == nearbyRide.ride.id,
      );

      if (isAlreadyJoined) {
        return false;
      }

      return true;
    }).toList();

    combined.addAll(filteredNearbyRides);

    return combined;
  }

  @override
  Widget build(BuildContext context) {
    final displayRides = filteredAndSortedRides;

    return Positioned(
      bottom: 20,
      left: 16,
      right: 16,
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.6,
        ),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          isSearchMode
                              ? 'Search Results'
                              : 'Hey ${getFormattedFirstName()},',
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.black,
                          ),
                        ),
                      ),
                      if (isSearchMode)
                        IconButton(
                          onPressed: () {
                            context.read<HomeCubit>().clearSearch();
                          },
                          icon: const Icon(Icons.close),
                          iconSize: 20,
                          tooltip: 'Clear search',
                        ),
                    ],
                  ),
                  Text(
                    isSearchMode
                        ? displayRides.isEmpty
                              ? 'No rides found according to your search'
                              : '${displayRides.length} ride${displayRides.length == 1 ? '' : 's'} found'
                        : displayRides.isEmpty
                        ? 'Ready for your next ride?'
                        : joinedRides.isNotEmpty
                        ? 'Your rides and nearby options:'
                        : 'Here are some rides near you:',
                    style: TextStyle(
                      fontSize: 16,
                      color: isSearchMode && displayRides.isEmpty
                          ? Colors.orange.shade700
                          : Colors.grey,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
            if (displayRides.isNotEmpty) ...[
              SizedBox(
                height: 280,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  itemCount: displayRides.length,
                  itemBuilder: (context, index) {
                    final ride = displayRides[index];
                    final bool isJoined = joinedRides.any(
                      (joinedRide) => joinedRide.ride.id == ride.ride.id,
                    );

                    final bool isLastJoinedRide =
                        isJoined &&
                        index == joinedRides.length - 1 &&
                        joinedRides.isNotEmpty &&
                        displayRides.length > joinedRides.length;

                    return Container(
                      width: 330,
                      margin: EdgeInsets.only(
                        right: isLastJoinedRide ? 34 : 14,
                      ),
                      child: RideCardComponent(
                        rideData: ride,
                        onTap: () => _onRideCardTapped(context, ride),
                        onEyePressed: () =>
                            _showRideDetails(context, ride, isJoined),
                        onJoinPressed: isJoined
                            ? null
                            : () => _joinRide(context, ride),
                        isJoined: isJoined,
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),
            ] else if (!isSearchMode) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        color: Colors.grey.shade600,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'No rides available nearby at the moment.',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey.shade700,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ] else ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.orange.shade200),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.search_off,
                        color: Colors.orange.shade700,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Try adjusting your search or check back later.',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.orange.shade900,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ],
        ),
      ),
    );
  }

  void _onRideCardTapped(BuildContext context, RideData ride) {
    final bool isJoined = joinedRides.any(
      (joinedRide) => joinedRide.ride.id == ride.ride.id,
    );
    _showRideDetails(context, ride, isJoined);
  }

  void _showRideDetails(BuildContext context, RideData ride, bool isJoined) {
    final homeCubit = context.read<HomeCubit>();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _RideDetailsBottomSheet(
        rideData: ride,
        isJoined: isJoined,
        homeCubit: homeCubit,
      ),
    );
  }

  void _joinRide(BuildContext context, RideData ride) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Join Ride'),
        content: Text(
          'Do you want to join ${getDriverFirstName(ride.driver.fullName)}\'s ride from ${ride.ride.fromLocation} to ${ride.ride.toLocation}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2B2D42),
            ),
            child: const Text('Join', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(child: CircularProgressIndicator()),
      );

      final rideService = RideService();
      final success = await rideService.joinRide(ride.ride.id);

      Navigator.of(context).pop();

      if (success) {
        context.read<HomeCubit>().refreshRides();

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Ride joined successfully!'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to join ride'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (Navigator.canPop(context)) {
        Navigator.of(context).pop();
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  }
}

class _RideDetailsBottomSheet extends StatelessWidget {
  final RideData rideData;
  final bool isJoined;
  final HomeCubit homeCubit;

  const _RideDetailsBottomSheet({
    required this.rideData,
    required this.isJoined,
    required this.homeCubit,
  });

  String getDriverFirstName(String fullName) {
    if (fullName.trim().isEmpty) return '';
    String firstName = fullName.trim().split(' ').first;
    return firstName[0].toUpperCase() + firstName.substring(1).toLowerCase();
  }

  @override
  Widget build(BuildContext context) {
    final phone = rideData.driver.phone;
    return DraggableScrollableSheet(
      initialChildSize: 0.7,
      minChildSize: 0.5,
      maxChildSize: 0.9,
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            children: [
              Container(
                margin: const EdgeInsets.symmetric(vertical: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  controller: scrollController,
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 30,
                            backgroundColor: Colors.grey.shade200,
                            child: Text(
                              rideData.driver.fullName[0].toUpperCase(),
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: Colors.black87,
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  getDriverFirstName(rideData.driver.fullName),
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'is driving a ${rideData.ride.carModel}',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade50,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          children: [
                            _buildRoutePoint(
                              Icons.radio_button_checked,
                              rideData.ride.fromLocation,
                              Colors.blue,
                            ),
                            Container(
                              margin: const EdgeInsets.symmetric(vertical: 8),
                              height: 20,
                              width: 2,
                              color: Colors.grey.shade300,
                            ),
                            _buildRoutePoint(
                              Icons.location_on,
                              rideData.ride.toLocation,
                              Colors.red,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: _buildDetailCard(
                              'Price',
                              '₹${rideData.ride.price.toStringAsFixed(0)}',
                              Icons.currency_rupee,
                              Colors.green,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _buildDetailCard(
                              'Available Seats',
                              '${rideData.availableSeats}',
                              Icons.event_seat,
                              Colors.blue,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _buildDetailCard(
                              'Departure',
                              _formatDateTime(rideData.ride.departureTime),
                              Icons.schedule,
                              Colors.orange,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _buildDetailCard(
                              'Car',
                              rideData.ride.carNumber,
                              Icons.directions_car,
                              Colors.purple,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey.shade200),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Contact Info',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            if (phone != null && phone.isNotEmpty) ...[
                              Row(
                                children: [
                                  Icon(
                                    Icons.phone,
                                    color: Colors.grey.shade600,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(phone),
                                  if (rideData.driver.phoneVerified) ...[
                                    const SizedBox(width: 8),
                                    const Icon(
                                      Icons.verified,
                                      size: 16,
                                      color: Colors.green,
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 4),
                            ],
                            Row(
                              children: [
                                Icon(Icons.email, color: Colors.grey.shade600),
                                const SizedBox(width: 8),
                                Text(rideData.driver.email),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: ElevatedButton(
                                  onPressed: isJoined
                                      ? (phone != null && phone.isNotEmpty
                                            ? () => _callDriver(context, phone)
                                            : null)
                                      : () {
                                          Navigator.pop(context);
                                          _joinRide(context, rideData);
                                        },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF2B2D42),
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 16,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        isJoined ? Icons.phone : Icons.add,
                                        size: 18,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        isJoined ? 'CALL' : 'JOIN',
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              ElevatedButton(
                                onPressed: () {
                                  Navigator.pop(context);
                                  _showOnMap(context, rideData);
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.grey.shade100,
                                  padding: const EdgeInsets.all(16),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                child: Icon(
                                  Icons.visibility,
                                  color: Colors.grey.shade700,
                                ),
                              ),
                            ],
                          ),
                          if (isJoined) ...[
                            const SizedBox(height: 12),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                onPressed: () => _leaveRide(context, rideData),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.red.shade50,
                                  foregroundColor: Colors.red,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 16,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    side: BorderSide(
                                      color: Colors.red.shade200,
                                    ),
                                  ),
                                ),
                                child: const Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.exit_to_app, size: 18),
                                    SizedBox(width: 8),
                                    Text(
                                      'LEAVE RIDE',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRoutePoint(IconData icon, String location, Color color) {
    return Row(
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            location,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
          ),
        ),
      ],
    );
  }

  Widget _buildDetailCard(
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade200),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 4),
          Text(
            title,
            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  void _callDriver(BuildContext context, String phoneNumber) async {
    final Uri phoneUri = Uri(scheme: 'tel', path: phoneNumber);

    try {
      if (await canLaunchUrl(phoneUri)) {
        await launchUrl(phoneUri);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not launch phone dialer'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  }

  void _joinRide(BuildContext context, RideData rideData) async {
    try {
      final rideService = RideService();
      final success = await rideService.joinRide(rideData.ride.id);

      if (success) {
        homeCubit.refreshRides();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Ride joined successfully!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  }

  void _leaveRide(BuildContext context, RideData rideData) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        insetPadding: const EdgeInsets.all(10),
        title: const Text('Leave Ride'),
        content: Text(
          'Are you sure you want to leave ${getDriverFirstName(rideData.driver.fullName)}\'s ride?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text('Leave', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(child: CircularProgressIndicator()),
      );

      final rideService = RideService();
      final success = await rideService.leaveRide(rideData.ride.id);

      Navigator.of(context).pop();
      Navigator.of(context).pop();

      if (success) {
        homeCubit.refreshRides();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Left ride successfully!'),
            backgroundColor: Colors.orange,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to leave ride'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (Navigator.canPop(context)) {
        Navigator.of(context).pop();
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  }

  void _showOnMap(BuildContext context, RideData rideData) {
    homeCubit.showRoute(
      LatLng(rideData.ride.fromLatitude, rideData.ride.fromLongitude),
      LatLng(rideData.ride.toLatitude, rideData.ride.toLongitude),
    );

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Showing route for ${getDriverFirstName(rideData.driver.fullName)}\'s ride',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  String _formatDateTime(DateTime dateTime) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final rideDate = DateTime(dateTime.year, dateTime.month, dateTime.day);

    String dateStr;
    if (rideDate.isAtSameMomentAs(today)) {
      dateStr = 'Today';
    } else if (rideDate.isAtSameMomentAs(today.add(const Duration(days: 1)))) {
      dateStr = 'Tomorrow';
    } else {
      dateStr = '${dateTime.day}/${dateTime.month}';
    }

    final timeStr =
        '${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
    return '$dateStr\n$timeStr';
  }
}
