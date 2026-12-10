import 'package:flutter/material.dart';
import 'package:mride/shared/navigation/app_shell.dart';
import 'package:mride/shared/themes/shad_theme.dart';

class HeaderComponent extends StatelessWidget {
  const HeaderComponent({super.key, this.onMenuPressed, this.onNotifPressed});

  final VoidCallback? onMenuPressed;
  final VoidCallback? onNotifPressed;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: MediaQuery.of(context).padding.top + StitchSpace.lg,
      left: StitchSpace.md,
      right: StitchSpace.md,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          NotificationBellButton(elevated: true, onPressed: onNotifPressed),
        ],
      ),
    );
  }
}
