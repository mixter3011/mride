import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/auth_bloc.dart';

/// Preserves the existing optional location setup after an authenticated entry.
Future<void> offerPickupLocation(BuildContext context) async {
  try {
    if (!await Geolocator.isLocationServiceEnabled() || !context.mounted) {
      return;
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied && context.mounted) {
      final agreed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Use your current location?'),
          content: const Text(
            'MRIDE uses your location to suggest a pickup point and nearby rides.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Not now'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Continue'),
            ),
          ],
        ),
      );
      if (agreed != true) return;
      permission = await Geolocator.requestPermission();
    }
    if (permission != LocationPermission.always &&
        permission != LocationPermission.whileInUse) {
      return;
    }
    final position = await Geolocator.getCurrentPosition();
    if (!context.mounted) return;
    await context.read<AuthBloc>().repository.updateLocation(
      position.latitude,
      position.longitude,
    );
  } catch (_) {
    // Optional setup must not prevent sign-in or a completed verification.
  }
}
