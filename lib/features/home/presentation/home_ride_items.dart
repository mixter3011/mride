import 'package:mride/core/services/ride.dart';

enum HomeRideRole { driver, passenger }

class HomeRideItem {
  const HomeRideItem({required this.data, this.role});

  final RideData data;

  /// Non-null for rides the caller drives or has joined (pinned first).
  final HomeRideRole? role;

  bool get isOwn => role != null;
  int get id => data.ride.id;
}

/// Builds the ordered Home list: the caller's own rides first (by departure
/// time), then nearby rides in server order. Search mode shows results only.
List<HomeRideItem> buildHomeRideItems({
  required List<RideData> nearby,
  required List<RideData> mine,
  required String currentUserId,
  List<RideData> searchResults = const [],
  bool isSearchMode = false,
}) {
  HomeRideRole? roleOf(RideData data) {
    switch (data.myRole) {
      case 'driver':
        return HomeRideRole.driver;
      case 'passenger':
        return HomeRideRole.passenger;
    }
    if (mine.any((r) => r.ride.id == data.ride.id)) {
      return data.ride.userId.toString() == currentUserId
          ? HomeRideRole.driver
          : HomeRideRole.passenger;
    }
    return null;
  }

  if (isSearchMode) {
    return [
      for (final r in searchResults) HomeRideItem(data: r, role: roleOf(r)),
    ];
  }

  final own = [...mine]
    ..sort((a, b) => a.ride.departureTime.compareTo(b.ride.departureTime));
  final ownIds = own.map((r) => r.ride.id).toSet();

  return [
    for (final r in own) HomeRideItem(data: r, role: roleOf(r)),
    for (final r in nearby)
      if (!ownIds.contains(r.ride.id)) HomeRideItem(data: r, role: roleOf(r)),
  ];
}

/// "08:25 AM" today, "Tomorrow, 08:25 AM", otherwise "Oct 28, 08:25 AM".
String formatDeparture(DateTime timestamp, {DateTime? now}) {
  const months = [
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
  final local = timestamp.toLocal();
  final current = (now ?? DateTime.now()).toLocal();
  final today = DateTime(current.year, current.month, current.day);
  final day = DateTime(local.year, local.month, local.day);

  final hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final time =
      '${hour12.toString().padLeft(2, '0')}:'
      '${local.minute.toString().padLeft(2, '0')} '
      '${local.hour >= 12 ? 'PM' : 'AM'}';

  final diffDays = day.difference(today).inDays;
  if (diffDays == 0) return time;
  if (diffDays == 1) return 'Tomorrow, $time';
  final date = '${months[local.month - 1]} ${local.day}';
  return local.year == current.year
      ? '$date, $time'
      : '$date, ${local.year}, $time';
}

String formatPriceInr(double price) {
  final text = price == price.roundToDouble()
      ? price.toInt().toString()
      : price.toStringAsFixed(2);
  return '₹$text';
}
