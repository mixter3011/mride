import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mride/shared/themes/shad_theme.dart';
import 'package:mride/shared/widgets/stitch_components.dart';

abstract final class DeepLinkResolver {
  static final RegExp _ridePattern = RegExp(r'^/rides?/(\d+)$');
  static final RegExp _chatPattern = RegExp(r'^/chat/(\d+)$');
  static final RegExp _subscriptionChatPattern = RegExp(
    r'^/subscription-chat/(\d+)$',
  );

  static String? resolve(String? rawLink) {
    if (rawLink == null) return null;
    final trimmed = rawLink.trim();
    if (trimmed.isEmpty) return null;

    final uri = Uri.tryParse(trimmed);
    if (uri == null) return null;

    var path = uri.path;
    if (path.isEmpty && uri.host.isNotEmpty) {
      path = '/${uri.host}';
    }
    if (!path.startsWith('/')) {
      path = '/$path';
    }
    if (path.length > 1 && path.endsWith('/')) {
      path = path.substring(0, path.length - 1);
    }

    final rideMatch = _ridePattern.firstMatch(path);
    if (rideMatch != null) {
      return '/rides/${rideMatch.group(1)}';
    }

    final chatMatch = _chatPattern.firstMatch(path);
    if (chatMatch != null) {
      return '/chat/${chatMatch.group(1)}';
    }

    final subChatMatch = _subscriptionChatPattern.firstMatch(path);
    if (subChatMatch != null) {
      return '/subscription-chat/${subChatMatch.group(1)}';
    }

    return switch (path) {
      '/home' ||
      '/history' ||
      '/chat' ||
      '/profile' ||
      '/settings' ||
      '/notifications' ||
      '/subscriptions' => path,
      _ => null,
    };
  }
}

class RideDeepLinkStubScreen extends StatelessWidget {
  const RideDeepLinkStubScreen({super.key, required this.rideId});

  final String rideId;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    return Scaffold(
      backgroundColor: palette[StitchColor.background],
      appBar: AppBar(
        backgroundColor: palette[StitchColor.background],
        foregroundColor: palette[StitchColor.onSurface],
        elevation: 0,
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/history');
            }
          },
        ),
        title: Text('Ride #$rideId', style: StitchText.titleLg),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(StitchSpace.lg),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: StitchSpace.authFormWidth,
              ),
              child: EmptyState(
                title: 'Ride #$rideId',
                message:
                    'Open My Rides to view your created, joined, and past rides.',
                actionLabel: 'Go to My Rides',
                onAction: () => context.go('/history'),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
