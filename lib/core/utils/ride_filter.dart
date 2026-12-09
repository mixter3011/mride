class RideFilterUtil {
  static Map<String, dynamic> filterNearbyRides(
    Map<String, dynamic> nearbyRidesJson,
    String currentUserId,
  ) {
    print('🔍 FILTER DEBUG: Starting filtration');
    print('🔍 Current User ID: $currentUserId (${currentUserId.runtimeType})');

    if (nearbyRidesJson['data'] == null) {
      print('🔍 No data to filter');
      return nearbyRidesJson;
    }

    final List<dynamic> originalData = nearbyRidesJson['data'];
    final List<dynamic> filteredData = [];

    print('🔍 Original rides count: ${originalData.length}');

    for (int i = 0; i < originalData.length; i++) {
      final item = originalData[i];
      final rideData = item as Map<String, dynamic>;

      final rideUserId = rideData['ride']?['user_id'];
      print('🔍 Ride $i: user_id = $rideUserId (${rideUserId.runtimeType})');

      // Convert both to strings for comparison, handling both int and string cases
      final rideUserIdStr = rideUserId?.toString();
      final currentUserIdStr = currentUserId.toString();

      print('🔍 Comparing: "$rideUserIdStr" == "$currentUserIdStr"');

      if (rideUserIdStr != null && rideUserIdStr == currentUserIdStr) {
        print('🔍 ❌ Filtering out ride $i (user\'s own ride)');
        continue;
      }

      print('🔍 ✅ Including ride $i');
      filteredData.add(rideData);
    }

    print('🔍 Filtered rides count: ${filteredData.length}');

    final result = {
      'message': nearbyRidesJson['message'],
      'data': filteredData,
    };

    // Print the complete filtered JSON
    print('🔍 FILTERED JSON OUTPUT:');
    print('🔍 ${result.toString()}');

    print('🔍 FILTER DEBUG: Filtration complete');
    return result;
  }
}
