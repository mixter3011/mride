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

  factory NotificationEntity.fromJson(Map<String, dynamic> json) {
    final rawTimestamp = json['created_at'] as String?;
    final parsedTimestamp = rawTimestamp == null
        ? null
        : DateTime.tryParse(rawTimestamp);
    final timestampUnknown =
        json['timestamp_unknown'] == true || parsedTimestamp == null;

    final rawMetadata = json['metadata'];
    final rawData = json['data'];
    Map<String, dynamic>? metadata;
    if (rawMetadata is Map<String, dynamic>) {
      metadata = rawMetadata;
    } else if (rawData is Map<String, dynamic>) {
      metadata = rawData;
    }

    final groupedIds = (json['grouped_ids'] as List<dynamic>? ?? const [])
        .map((id) => id.toString())
        .where((id) => id.isNotEmpty)
        .toList(growable: false);

    return NotificationEntity(
      id: json['id'].toString(),
      title: (json['title'] as String?) ?? '',
      message: (json['message'] as String?) ?? '',
      type: (json['type'] as String?) ?? '',
      isRead: json['read'] == true,
      createdAt:
          parsedTimestamp ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      metadata: metadata,
      deepLink: json['deep_link'] as String?,
      groupedIds: groupedIds,
      timestampUnknown: timestampUnknown,
    );
  }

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
