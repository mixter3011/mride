import 'package:mride/shared/navigation/deep_link_resolver.dart';

class NotificationEntity {
  final String id;
  final String title;
  final String message;
  final String type;
  final bool isRead;
  final DateTime createdAt;
  final Map<String, dynamic>? metadata;
  final String? deepLink;
  final List<String> groupedIds;
  final bool timestampUnknown;

  const NotificationEntity({
    required this.id,
    required this.title,
    required this.message,
    required this.type,
    required this.isRead,
    required this.createdAt,
    this.metadata,
    this.deepLink,
    this.groupedIds = const [],
    this.timestampUnknown = false,
  });

  List<String> get readTargetIds => groupedIds.isNotEmpty ? groupedIds : [id];

  String? get resolvedDeepLink {
    final direct = DeepLinkResolver.resolve(deepLink);
    if (direct != null) return direct;

    final meta = metadata;
    if (meta == null) return null;

    final lowerType = type.toLowerCase();
    final rideId = meta['ride_id'];
    final subId = meta['subscription_id'];

    if (lowerType.contains('chat') || lowerType.contains('message')) {
      if (subId != null) return '/subscription-chat/$subId';
      if (rideId != null) return '/chat/$rideId';
    }
    if (subId != null) return '/subscriptions';
    if (rideId != null) return '/rides/$rideId';
    return null;
  }

  NotificationEntity copyWith({bool? isRead}) {
    return NotificationEntity(
      id: id,
      title: title,
      message: message,
      type: type,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt,
      metadata: metadata,
      deepLink: deepLink,
      groupedIds: groupedIds,
      timestampUnknown: timestampUnknown,
    );
  }
}
