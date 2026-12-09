const _monthNames = [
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

/// Formats a ride or notification timestamp for the device's local time zone.
/// Recent past uses elapsed time, then yesterday's calendar date, then a date.
String formatAppTime(DateTime timestamp, {DateTime? now}) {
  final localTime = timestamp.toLocal();
  final localNow = (now ?? DateTime.now()).toLocal();
  final elapsed = localNow.difference(localTime);

  if (!elapsed.isNegative && elapsed < const Duration(days: 1)) {
    if (elapsed < const Duration(hours: 1)) return '${elapsed.inMinutes}m';
    return '${elapsed.inHours}h';
  }

  final yesterday = DateTime(localNow.year, localNow.month, localNow.day - 1);
  if (localTime.year == yesterday.year &&
      localTime.month == yesterday.month &&
      localTime.day == yesterday.day) {
    return 'Yesterday';
  }

  final date = '${_monthNames[localTime.month - 1]} ${localTime.day}';
  return localTime.year == localNow.year ? date : '$date, ${localTime.year}';
}
